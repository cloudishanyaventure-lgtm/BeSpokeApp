import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/native.dart';
import '../widgets/widgets.dart';
import 'design_detail_screen.dart';

const purposeLabel = {
  'INSPECTION': 'Inspection',
  'MEASUREMENT': 'Measurements',
  'BOTH': 'Inspection & measurements',
  'DESIGN_QC': 'Design QC',
};

const resultLabel = {
  'PASSED': 'Passed',
  'PASSED_WITH_REMARKS': 'Passed with remarks',
  'FAILED': 'Failed',
};

/// COMPLETED / non-cancelled; null when nothing is countable.
int? visitCompletionPct(List<SiteVisit> visits) {
  final live = visits.where((v) => v.status != 'CANCELLED');
  if (live.isEmpty) return null;
  return (live.where((v) => v.status == 'COMPLETED').length * 100 / live.length)
      .round();
}

bool _matches(SiteVisit v, String? f) => switch (f) {
  null => true,
  'INSPECTION' => v.purpose == 'INSPECTION' || v.purpose == 'BOTH',
  'MEASUREMENT' => v.purpose == 'MEASUREMENT' || v.purpose == 'BOTH',
  _ => v.purpose == f,
};

DateTime? visitWhen(SiteVisit v) => v.scheduledAt ?? v.preferredAt;

class SiteVisitsScreen extends StatefulWidget {
  final int leadId;

  /// True inside the tab shell (no own app bar).
  final bool embedded;
  const SiteVisitsScreen({super.key, required this.leadId, this.embedded = false});

  @override
  State<SiteVisitsScreen> createState() => _SiteVisitsScreenState();
}

class _SiteVisitsScreenState extends State<SiteVisitsScreen> {
  late Future<SiteVisitFeed> _future = _load();
  String? _filter;

  Future<SiteVisitFeed> _load() => Api.siteVisits(leadId: widget.leadId);

  Future<void> _refresh() async {
    final f = _load();
    setState(() { _future = f; });
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _request(SiteVisitFeed feed) async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _RequestSheet(feed: feed, leadId: widget.leadId),
    );
    if (sent == true && mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final body = FutureBuilder<SiteVisitFeed>(
      future: _future,
      builder: (context, snap) {
        // Keep showing the current list while a refresh is in flight.
        if (snap.connectionState != ConnectionState.done && !snap.hasData) {
          return const LoadingView(message: 'Loading site visits');
        }
        if (snap.hasError) return ErrorView(userMessage(snap.error), onRetry: _refresh);
        final feed = snap.data!;
        final visits = feed.visits.where((v) => _matches(v, _filter)).toList();
        final pct = visitCompletionPct(feed.visits);
        final photos = feed.visits.fold<int>(0, (s, v) => s + v.photos.length);
        final canRequest = feed.preDesignOpen || feed.postDesignOpen;
        return RefreshIndicator(
          onRefresh: _refresh,
          color: terra,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Row(
                children: [
                  _Stat('Visits', '${feed.visits.length}'),
                  const SizedBox(width: 10),
                  _Stat('Photos', '$photos'),
                  const SizedBox(width: 10),
                  _Stat('Complete', pct == null ? '—' : '$pct%'),
                ],
              ),
              const SizedBox(height: 16),
              if (canRequest)
                PrimaryButton(
                  label: 'Request a site visit',
                  icon: Icons.add_rounded,
                  onPressed: () => _request(feed),
                ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (key, label) in [
                      (null, 'All'),
                      ('INSPECTION', 'Inspection'),
                      ('MEASUREMENT', 'Measurements'),
                      ('DESIGN_QC', 'QC'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: _filter == key,
                          onSelected: (_) => setState(() { _filter = key; }),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              if (visits.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 32),
                  child: EmptyState(
                    icon: Icons.location_on_outlined,
                    title: 'No site visits yet',
                    message: 'Scheduled and completed visits appear here.',
                  ),
                )
              else
                for (final v in visits)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: _VisitCard(
                      visit: v,
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => SiteVisitDetailScreen(visit: v, leadId: widget.leadId),
                        ));
                        if (mounted) await _refresh();
                      },
                    ),
                  ),
            ],
          ),
        );
      },
    );
    if (widget.embedded) return body;
    return Scaffold(appBar: AppBar(title: const Text('Site visits & audits')), body: body);
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat(this.label, this.value);
  @override
  Widget build(BuildContext context) => Expanded(
    child: SectionCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MicroLabel(label),
          const SizedBox(height: 4),
          Text(value, style: display(20)),
        ],
      ),
    ),
  );
}

class _VisitCard extends StatelessWidget {
  final SiteVisit visit;
  final VoidCallback onTap;
  const _VisitCard({required this.visit, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final when = visitWhen(visit);
    return SectionCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(purposeLabel[visit.purpose] ?? statusLabel(visit.purpose),
                    style: display(16)),
              ),
              StatusPill(visit.status),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            [
              visit.phase == 'PRE_DESIGN' ? 'Pre-design' : 'Validation',
              if (when != null) '${formatDate(when)} · ${formatTime(when)}',
            ].join(' · '),
            style: bodyText(12.5),
          ),
          if (visit.findings?.isNotEmpty ?? false) ...[
            const SizedBox(height: 8),
            Text(visit.findings!, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: bodyText(13, color: ink)),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              if (visit.result != null)
                _Meta(Icons.verified_outlined, resultLabel[visit.result] ?? visit.result!,
                    color: visit.result == 'FAILED' ? bad : good),
              if (visit.photos.isNotEmpty)
                _Meta(Icons.photo_library_outlined, '${visit.photos.length} photos'),
              if (visit.punchTotal > 0)
                _Meta(Icons.checklist_rounded,
                    '${visit.punchOpen} open of ${visit.punchTotal} punch items'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _Meta(this.icon, this.text, {this.color = inkMuted});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ExcludeSemantics(child: Icon(icon, size: 15, color: color)),
      const SizedBox(width: 4),
      Flexible(
        child: Text(text, overflow: TextOverflow.ellipsis,
            style: bodyText(12, color: color, weight: FontWeight.w500)),
      ),
    ],
  );
}

// ---- detail ----------------------------------------------------------------

class SiteVisitDetailScreen extends StatefulWidget {
  final SiteVisit visit;
  final int leadId;
  const SiteVisitDetailScreen({super.key, required this.visit, required this.leadId});

  @override
  State<SiteVisitDetailScreen> createState() => _SiteVisitDetailScreenState();
}

class _SiteVisitDetailScreenState extends State<SiteVisitDetailScreen> {
  late Future<List<Map<String, dynamic>>> _punch = _loadPunch();
  bool _busy = false;
  bool _opening = false;

  SiteVisit get v => widget.visit;

  Future<List<Map<String, dynamic>>> _loadPunch() async {
    if (v.punchTotal == 0) return const [];
    final data = await Api.punchItems(v.id, leadId: widget.leadId);
    return (data['items'] as List? ?? const []).cast<Map<String, dynamic>>();
  }

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _run(Future<void> Function() action, String done, {bool pop = false}) async {
    setState(() { _busy = true; });
    try {
      await action();
      if (!mounted) return;
      _toast(done);
      if (pop) Navigator.pop(context);
    } catch (e) {
      if (mounted) _toast(userMessage(e));
    } finally {
      if (mounted) setState(() { _busy = false; });
    }
  }

  Future<String?> _ask(String title, String prompt, String cta) async {
    final note = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => NoteSheet(heading: title, prompt: prompt, hint: "Add a short note", cta: cta),
    );
    return (note == null || note.isEmpty) ? null : note;
  }

  Future<void> _cancel() async {
    final reason = await _ask('Cancel this visit?', 'Reason for cancelling', 'Cancel visit');
    if (reason == null) return;
    await _run(() => Api.cancelSiteVisit(v.id, reason, leadId: widget.leadId),
        'Visit cancelled', pop: true);
  }

  Future<void> _confirm(bool happened) async {
    String? note;
    if (!happened) {
      note = await _ask("Visit didn't happen", 'What happened?', 'Send');
      if (note == null) return;
    }
    await _run(() => Api.confirmSiteVisit(v.id, happened, note: note, leadId: widget.leadId),
        'Thanks for confirming', pop: true);
  }

  Future<void> _punchUpdate(Map<String, dynamic> item, String status) async {
    await _run(
      () => Api.updatePunchItem(item['id'] as int, status, item['version'] as int,
          leadId: widget.leadId),
      status == 'COMPLETED' ? 'Marked complete' : 'Reopened',
    );
    // Reload on success and on 409 (someone else changed it).
    if (mounted) setState(() { _punch = _loadPunch(); });
  }

  Future<void> _openDrawing() async {
    if (_opening) return;
    _opening = true;
    try {
      final drawing = (await Api.drawings(leadId: widget.leadId))
          .where((d) => d.id == v.drawingId)
          .firstOrNull;
      if (!mounted) return;
      if (drawing == null) return _toast('That drawing is no longer shared.');
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => DesignDetailScreen(drawing)));
    } on ApiException catch (e) {
      if (mounted) _toast(e.message);
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final when = visitWhen(v);
    final open = v.status == 'REQUESTED' || v.status == 'SCHEDULED';
    final askConfirm = v.status == 'COMPLETED' && v.raw['customerConfirmed'] == null;
    return Scaffold(
      appBar: AppBar(title: Text(purposeLabel[v.purpose] ?? 'Site visit')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            StatusPill(v.status),
            if (v.result != null)
              StatusPill(v.result == 'FAILED' ? 'FAILED' : 'PAID',
                  label: resultLabel[v.result] ?? v.result),
          ]),
          const SizedBox(height: 14),
          if (when != null)
            Text('${formatDate(when)} · ${formatTime(when)}', style: display(20)),
          if (v.raw['minutesOnSite'] is num)
            Text('${v.raw['minutesOnSite']} minutes on site', style: bodyText(13)),
          if (v.assigneeName != null) ...[
            const SizedBox(height: 16),
            SectionCard(
              child: Row(
                children: [
                  InitialsAvatar(v.assigneeName!),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(v.assigneeName!, style: bodyText(14, color: ink, weight: FontWeight.w600)),
                        if (v.assigneeTitle != null) Text(v.assigneeTitle!, style: bodyText(12)),
                      ],
                    ),
                  ),
                  if (v.assigneePhone != null) ...[
                    IconButton(
                      tooltip: 'Call',
                      icon: const Icon(Icons.call_outlined, color: terra),
                      onPressed: () => openExternal(context, telUrl(v.assigneePhone!)),
                    ),
                    IconButton(
                      tooltip: 'WhatsApp',
                      icon: const Icon(Icons.chat_outlined, color: terra),
                      onPressed: () => openExternal(context, whatsAppUrl(v.assigneePhone!)),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (v.findings?.isNotEmpty ?? false) ...[
            const SizedBox(height: 16),
            SectionCard(title: 'Findings', child: Text(v.findings!, style: bodyText(14, color: ink))),
          ],
          if (v.drawingId != null) ...[
            const SizedBox(height: 16),
            SectionCard(
              onTap: _openDrawing,
              child: Row(children: [
                const Icon(Icons.architecture_outlined, color: terra),
                const SizedBox(width: 12),
                Expanded(child: Text('Checked against ${v.drawingTitle ?? 'drawing'}',
                    style: bodyText(14, color: ink, weight: FontWeight.w500))),
                const Icon(Icons.chevron_right_rounded, color: inkFaint),
              ]),
            ),
          ],
          if (v.photos.isNotEmpty) ...[
            const SizedBox(height: 20),
            const MicroLabel('Site photos'),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                for (final p in v.photos)
                  Semantics(
                    label: p.caption ?? 'Site photo',
                    button: true,
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => Scaffold(
                          appBar: AppBar(title: Text(p.caption ?? 'Site photo')),
                          body: InteractiveViewer(
                            maxScale: 5,
                            child: PrivateDrawingImage('/api/site-visits/photos/${p.id}',
                                fit: BoxFit.contain),
                          ),
                        ),
                      )),
                      child: ClipRRect(
                        borderRadius: cardRadius,
                        child: PrivateDrawingImage('/api/site-visits/photos/${p.id}'),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (v.punchTotal > 0) ...[
            const SizedBox(height: 20),
            const MicroLabel('Punch items'),
            const SizedBox(height: 8),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _punch,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator());
                }
                if (snap.hasError) {
                  return ErrorView(userMessage(snap.error), onRetry: () => setState(() { _punch = _loadPunch(); }));
                }
                return Column(children: [
                  for (final item in snap.data!) _punchRow(item),
                ]);
              },
            ),
          ],
          if (askConfirm) ...[
            const SizedBox(height: 24),
            Text('Did this visit happen?', style: display(16)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: PrimaryButton(label: 'Yes', busy: _busy, onPressed: () => _confirm(true))),
              const SizedBox(width: 10),
              Expanded(child: OutlineButton(label: 'No', onPressed: _busy ? null : () => _confirm(false))),
            ]),
          ],
          if (open) ...[
            const SizedBox(height: 24),
            OutlineButton(label: 'Cancel visit', color: bad, onPressed: _busy ? null : _cancel),
          ],
        ],
      ),
    );
  }

  Widget _punchRow(Map<String, dynamic> item) {
    final next = (item['nextStatuses'] as List? ?? const []).cast<String>();
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(border: Border(bottom: hairline)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text('${item['title'] ?? ''}',
                style: bodyText(14, color: ink, weight: FontWeight.w500))),
            StatusPill('${item['status'] ?? ''}'),
          ]),
          if (item['details'] is String) Text(item['details'] as String, style: bodyText(12.5)),
          if (item['resolution'] is String)
            Text('Resolution: ${item['resolution']}', style: bodyText(12.5, color: good)),
          if (next.contains('COMPLETED') || next.contains('OPEN'))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(spacing: 8, children: [
                if (next.contains('COMPLETED'))
                  FilledButton.tonal(
                    onPressed: _busy ? null : () => _punchUpdate(item, 'COMPLETED'),
                    child: const Text('Confirm fixed'),
                  ),
                if (next.contains('OPEN'))
                  TextButton(
                    onPressed: _busy ? null : () => _punchUpdate(item, 'OPEN'),
                    child: const Text('Reopen'),
                  ),
              ]),
            ),
        ],
      ),
    );
  }
}

// ---- request ---------------------------------------------------------------

class _RequestSheet extends StatefulWidget {
  final SiteVisitFeed feed;
  final int leadId;
  const _RequestSheet({required this.feed, required this.leadId});
  @override
  State<_RequestSheet> createState() => _RequestSheetState();
}

class _RequestSheetState extends State<_RequestSheet> {
  late String _phase = widget.feed.postDesignOpen ? 'POST_DESIGN' : 'PRE_DESIGN';
  String _purpose = 'INSPECTION';
  DateTime? _when;
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: now.add(const Duration(days: 90)),
      initialDate: _when ?? now.add(const Duration(days: 1)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 10, minute: 0));
    if (time == null || !mounted) return;
    setState(() { _when = DateTime(day.year, day.month, day.day, time.hour, time.minute); });
  }

  Future<void> _submit() async {
    if (_when == null) return setState(() { _error = 'Pick a preferred date and time.'; });
    if (!_when!.isAfter(DateTime.now())) {
      return setState(() { _error = 'Pick a time in the future.'; });
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Api.requestSiteVisit({
        'phase': _phase,
        'purpose': _purpose,
        'preferredAt': _when!.toUtc().toIso8601String(),
        if (_note.text.trim().isNotEmpty) 'note': _note.text.trim(),
      }, leadId: widget.leadId);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; });
    } finally {
      if (mounted) setState(() { _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Request a site visit', style: display(22)),
        const SizedBox(height: 16),
        if (widget.feed.preDesignOpen && widget.feed.postDesignOpen) ...[
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'PRE_DESIGN', label: Text('Pre-design')),
              ButtonSegment(value: 'POST_DESIGN', label: Text('Validation')),
            ],
            selected: {_phase},
            onSelectionChanged: (s) => setState(() { _phase = s.first; }),
          ),
          const SizedBox(height: 12),
        ],
        Wrap(spacing: 8, children: [
          for (final p in const ['INSPECTION', 'MEASUREMENT', 'BOTH'])
            ChoiceChip(
              label: Text(purposeLabel[p]!),
              selected: _purpose == p,
              onSelected: (_) => setState(() { _purpose = p; }),
            ),
        ]),
        const SizedBox(height: 12),
        OutlineButton(
          label: _when == null ? 'Preferred date & time' : '${formatDate(_when)} · ${formatTime(_when)}',
          icon: Icons.event_outlined,
          onPressed: _pick,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _note,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Anything the team should know? (optional)'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: bodyText(13, color: bad)),
        ],
        const SizedBox(height: 16),
        PrimaryButton(label: 'Send request', busy: _busy, onPressed: _submit),
      ],
    ),
  );
}
