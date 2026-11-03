import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'brief_wizard_screen.dart';
import 'design_detail_screen.dart';

/// Read-only mirror of the web wizard (MOBILE_APP.md §3i). Keys are read off
/// `RequirementForm.raw`, so fields the typed model skips still show up.
const _sections = <({String title, List<({String label, String key})> fields})>[
  (
    title: 'Property & project',
    fields: [
      (label: 'Segment', key: 'projectSegment'),
      (label: 'Space type', key: 'spaceType'),
      (label: 'Project type', key: 'projectType'),
      (label: 'Scope of work', key: 'scopeOfWork'),
      (label: 'Approximate area', key: 'totalAreaSqft'),
      (label: 'Floors', key: 'numberOfFloors'),
      (label: 'Occupancy', key: 'occupancyStatus'),
      (label: "What's prompting this", key: 'renovationReason'),
    ],
  ),
  (
    title: 'Household & lifestyle',
    fields: [
      (label: 'Total adults', key: 'totalAdults'),
      (label: 'Senior citizens', key: 'seniorCitizens'),
      (label: 'Kids', key: 'kidsDetails'),
      (label: 'Working from home', key: 'wfhMembers'),
      (label: 'Guests over', key: 'guestFrequency'),
      (label: 'Pets & young children', key: 'petsKids'),
      (label: 'Accessibility needs', key: 'accessibilityNeeds'),
      (label: 'Allergies', key: 'allergies'),
    ],
  ),
  (
    title: 'Style & finishes',
    fields: [
      (label: 'Preferred style', key: 'preferredStyle'),
      (label: 'Secondary style', key: 'secondaryStyle'),
      (label: 'Styles to avoid', key: 'stylesToAvoid'),
      (label: 'Colour palette', key: 'colourPalette'),
      (label: 'Wood tone', key: 'woodTone'),
      (label: 'Metal finish', key: 'metalFinish'),
      (label: 'Flooring', key: 'flooringPreference'),
      (label: 'Sustainability', key: 'sustainabilityPreference'),
      (label: 'Materials to avoid', key: 'materialsToAvoid'),
      (label: 'Inspiration', key: 'inspirationLinks'),
    ],
  ),
  (
    title: 'Budget & timeline',
    fields: [
      (label: 'Budget range', key: 'budgetRange'),
      (label: 'Flexibility', key: 'budgetFlexibility'),
      (label: 'Payment preference', key: 'paymentMilestonePreference'),
      (label: 'Top priorities', key: 'priorityAreas'),
      (label: 'Sourcing yourself', key: 'clientSourcedItems'),
      (label: 'Preferred start', key: 'desiredStartDate'),
      (label: 'Target completion', key: 'desiredCompletionDate'),
      (label: 'Target move-in', key: 'targetMoveInDate'),
      (label: 'Hard deadlines', key: 'fixedDeadlines'),
      (label: 'Site access', key: 'siteAccess'),
      (label: 'Society approvals', key: 'societyApproval'),
      (label: 'Structural changes', key: 'structuralChanges'),
      (label: 'Lift & movement', key: 'elevatorRestrictions'),
    ],
  ),
];

/// Enum-ish values (LIVING_ROOM, HIGH) read as sentences; the wizard's own
/// free text is already human and passes through untouched.
String prettyValue(String value) => RegExp(r'^[A-Z0-9_]+$').hasMatch(value)
    ? value[0] + value.substring(1).toLowerCase().replaceAll('_', ' ')
    : value;

String? _fieldValue(Map<String, dynamic> raw, String key) {
  final value = raw[key];
  if (value is num) {
    return switch (key) {
      'totalAreaSqft' => '${groupIndian(value.toInt())} sq ft',
      'wfhMembers' => switch (value.toInt()) {
        0 => 'No one',
        1 => '1 person',
        final n => '$n people',
      },
      _ => value.toString(),
    };
  }
  if (value is! String) return null;
  final text = value.trim();
  if (text.isEmpty) return null;
  if (key.endsWith('Date')) {
    final date = DateTime.tryParse(text);
    if (date != null) return formatDate(date.toLocal());
  }
  return prettyValue(text);
}

class BriefScreen extends StatefulWidget {
  const BriefScreen({super.key});

  @override
  State<BriefScreen> createState() => _BriefScreenState();
}

class _BriefScreenState extends State<BriefScreen> {
  final int? _leadId = Api.selectedLeadId.value;
  late Future<RequirementForm?> _future = Api.requirementForm(leadId: _leadId);

  Future<void> _reload() async {
    final future = Api.requirementForm(leadId: _leadId);
    setState(() {
      _future = future;
    });
    try {
      await future;
    } catch (_) {
      // the FutureBuilder renders the error
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text('Design brief', style: display(18)),
      ),
      body: FutureBuilder<RequirementForm?>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const LoadingView(message: 'Loading your brief');
          }
          if (snap.hasError) {
            return ErrorView(
              userMessage(snap.error),
              onRetry: () => setState(() {
                _future = Api.requirementForm(leadId: _leadId);
              }),
            );
          }
          final form = snap.data;
          if (form == null) {
            return EmptyState(
              icon: Icons.edit_note_rounded,
              title: "Your brief hasn't been started",
              message:
                  'A few minutes about your space, your household and your rooms is the '
                  'most useful thing you can give your designer.',
              action: PrimaryButton(
                label: 'Start my brief',
                expand: false,
                onPressed: () => openBriefWizard(context, onSaved: _reload),
              ),
            );
          }
          return _Brief(form: form, reload: _reload);
        },
      ),
    );
  }
}

class _Brief extends StatefulWidget {
  final RequirementForm form;
  final Future<void> Function() reload;
  const _Brief({required this.form, required this.reload});

  @override
  State<_Brief> createState() => _BriefState();
}

class _BriefState extends State<_Brief> {
  final int? _leadId = Api.selectedLeadId.value;
  final int _session = Api.sessionVersion;
  final int _generation = Api.projectGeneration;
  late Future<List<Drawing>> _drawings = Api.drawings(leadId: _leadId);
  late Future<List<BriefActivity>> _activities = Api.requirementFormActivities(
    leadId: _leadId,
  );

  void _ensureScope() {
    if (_session != Api.sessionVersion ||
        _generation != Api.projectGeneration) {
      throw ApiException(
        'The selected project changed. Reopen its brief to continue.',
        0,
      );
    }
  }

  bool _busy = false;

  /// reload() hands this State a fresh form but keeps it alive — refetch the
  /// side lists too, or they stay frozen at first load.
  @override
  void didUpdateWidget(covariant _Brief old) {
    super.didUpdateWidget(old);
    if (!identical(old.form, widget.form)) {
      _drawings = Api.drawings(leadId: _leadId);
      _activities = Api.requirementFormActivities(leadId: _leadId);
    }
  }

  RequirementForm get form => widget.form;

  Future<void> _approveScope() async {
    if (_busy) return;
    setState(() { _busy = true; });
    final messenger = ScaffoldMessenger.of(context);
    try {
      _ensureScope();
      await Api.approveRequirementForm(leadId: _leadId);
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Project scope approved and locked.')),
      );
      await widget.reload();
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(userMessage(e))));
    } finally {
      if (mounted) setState(() { _busy = false; });
    }
  }

  Future<void> _raiseRequest() async {
    final note = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const NoteSheet(
        heading: 'Raise a request',
        prompt:
            "Tell us what you'd like changed or clarified in your project scope.",
        hint: 'The kitchen scope should include the utility balcony.',
      ),
    );
    if (note == null || note.isEmpty || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      _ensureScope();
      await Api.sendMessage(
        'Request on my project scope: $note',
        leadId: _leadId,
      );
      messenger.showSnackBar(
        const SnackBar(content: Text('Sent to your designer.')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            e is ApiException && e.isLocked
                ? "Your studio hasn't accepted your project yet — you can raise "
                      'requests as soon as they do.'
                : userMessage(e),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[];
    for (final section in _sections) {
      final rows = <({String label, String value})>[];
      for (final field in section.fields) {
        final value = _fieldValue(form.raw, field.key);
        if (value != null) rows.add((label: field.label, value: value));
      }
      if (rows.isNotEmpty) {
        cards.add(
          SectionCard(
            title: section.title,
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) const Divider(height: 22),
                  _Row(label: rows[i].label, value: rows[i].value),
                ],
              ],
            ),
          ),
        );
        cards.add(const SizedBox(height: 14));
      }
      // Rooms sit between lifestyle and style, matching the wizard's order.
      if (section.title == 'Household & lifestyle' && form.rooms.isNotEmpty) {
        cards.add(
          SectionCard(
            title: 'Rooms',
            child: _Rooms(rooms: form.rooms),
          ),
        );
        cards.add(const SizedBox(height: 14));
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: [
        _StatusBadge(form: form),
        const SizedBox(height: 14),
        _ScopeCard(form: form),
        // Approval bar — SUBMITTED awaits the customer's sign-off; APPROVED or
        // LOCKED is frozen, leaving only requests through the message thread.
        if (form.approved || form.locked) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: const BoxDecoration(
                  color: goodSoft,
                  borderRadius: pillRadius,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.lock_outline_rounded,
                      size: 14,
                      color: good,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      form.locked
                          ? 'Locked by the studio'
                          : 'Approved — locked',
                      style: bodyText(
                        12.5,
                        color: good,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              OutlineButton(
                label: 'Raise a request',
                expand: false,
                onPressed: _raiseRequest,
              ),
            ],
          ),
        ] else if (form.status == 'SUBMITTED') ...[
          const SizedBox(height: 14),
          PrimaryButton(
            label: 'Approve project scope',
            busy: _busy,
            onPressed: _approveScope,
          ),
          const SizedBox(height: 10),
          OutlineButton(
            label: 'Raise a request',
            onPressed: _busy ? null : _raiseRequest,
          ),
        ],
        const SizedBox(height: 14),
        _HistoryCard(future: _activities),
        const SizedBox(height: 18),
        if (cards.isEmpty)
          EmptyState(
            icon: Icons.edit_note_rounded,
            title: 'Nothing filled in yet',
            message:
                'Your brief exists but is still empty — fill it in to give your '
                'designer something to work with.',
            action: PrimaryButton(
              label: 'Fill in my brief',
              expand: false,
              onPressed: () => openBriefWizard(context, onSaved: widget.reload),
            ),
          )
        else
          ...cards,
        _DrawingsCard(
          future: _drawings,
          onReturn: () {
            if (mounted) {
              setState(() {
                _drawings = Api.drawings(leadId: _leadId);
              });
            }
          },
        ),
        // Once approved or studio-locked the scope is frozen — no point offering the editor.
        if (!form.approved && !form.locked) ...[
          const SizedBox(height: 14),
          OutlineButton(
            label: 'Edit my brief',
            icon: Icons.edit_outlined,
            onPressed: () => openBriefWizard(context, onSaved: widget.reload),
          ),
        ],
      ],
    );
  }
}

/// Collapsible "Submitted my requirement" card — collapsed it is a one-line
/// checklist row; expanded it explains that the brief IS the scope document.
class _ScopeCard extends StatefulWidget {
  final RequirementForm form;
  const _ScopeCard({required this.form});

  @override
  State<_ScopeCard> createState() => _ScopeCardState();
}

class _ScopeCardState extends State<_ScopeCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final form = widget.form;
    return SectionCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() { _open = !_open; }),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Row(
                children: [
                  Icon(
                    form.submitted
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 18,
                    color: form.submitted ? good : inkFaint,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Submitted my requirement',
                      style: bodyText(
                        13.5,
                        color: ink,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    _open
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 20,
                    color: inkMuted,
                  ),
                ],
              ),
            ),
          ),
          if (_open)
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 0, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('This is my project scope document', style: display(15)),
                  const SizedBox(height: 6),
                  Text(
                    '${form.submittedAt == null ? 'Not submitted yet — ' : 'Submitted ${formatDate(form.submittedAt)}. '}'
                    'The sections below make up the scope document your project '
                    'is built against.',
                    style: bodyText(13),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Every drawing on the project, one tappable row each.
class _DrawingsCard extends StatelessWidget {
  final Future<List<Drawing>> future;
  final VoidCallback onReturn;
  const _DrawingsCard({required this.future, required this.onReturn});

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'My drawings',
      child: FutureBuilder<List<Drawing>>(
        future: future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: LoadingView(),
            );
          }
          if (snap.hasError) {
            return Text("Couldn't load your drawings.", style: bodyText(13.5));
          }
          final drawings = snap.data ?? const <Drawing>[];
          if (drawings.isEmpty) {
            return Text('No drawings yet.', style: bodyText(13.5));
          }
          return Column(
            children: [
              for (var i = 0; i < drawings.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                InkWell(
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => DesignDetailScreen(drawings[i]),
                      ),
                    );
                    onReturn();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            drawings[i].title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: bodyText(
                              14,
                              color: ink,
                              weight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        StatusPill(drawings[i].status),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: inkFaint,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Read-only history of the brief — same feed the studio side sees.
class _HistoryCard extends StatelessWidget {
  final Future<List<BriefActivity>> future;
  const _HistoryCard({required this.future});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<BriefActivity>>(
      future: future,
      builder: (context, snap) {
        final activities = snap.data ?? const <BriefActivity>[];
        if (snap.connectionState != ConnectionState.waiting &&
            activities.isEmpty) {
          return const SizedBox.shrink();
        }
        return SectionCard(
          title: 'Brief history',
          child: snap.connectionState == ConnectionState.waiting
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: LoadingView(),
                )
              : Column(
                  children: [
                    for (var i = 0; i < activities.length; i++) ...[
                      if (i > 0) const Divider(height: 22),
                      _HistoryRow(activity: activities[i]),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

class _HistoryRow extends StatelessWidget {
  final BriefActivity activity;
  const _HistoryRow({required this.activity});

  @override
  Widget build(BuildContext context) {
    final when = activity.createdAt;
    final who = activity.authorName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(activity.body, style: bodyText(13.5, color: ink)),
        const SizedBox(height: 3),
        Text(
          [?who, if (when != null) formatDate(when)].join(' · '),
          style: bodyText(12, color: inkFaint),
        ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final RequirementForm form;
  const _StatusBadge({required this.form});

  @override
  Widget build(BuildContext context) {
    final submitted = form.submitted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: submitted ? goodSoft : warnSoft,
        borderRadius: cardRadius,
      ),
      child: Row(
        children: [
          Icon(
            submitted
                ? Icons.check_circle_outline_rounded
                : Icons.pending_outlined,
            size: 19,
            color: submitted ? good : warn,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              submitted
                  ? 'Submitted ${formatDate(form.submittedAt)} — your designer has it.'
                  : "Draft — finish it so your designer can start.",
              style: bodyText(
                13.5,
                color: submitted ? good : warn,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final String value;
  const _Row({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 120,
        child: Padding(
          padding: const EdgeInsets.only(top: 3),
          child: MicroLabel(label),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(value, style: bodyText(14, color: ink)),
      ),
    ],
  );
}

class _Rooms extends StatelessWidget {
  final List<Room> rooms;
  const _Rooms({required this.rooms});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < rooms.length; i++) ...[
          if (i > 0) const Divider(height: 24),
          _RoomBlock(room: rooms[i]),
        ],
      ],
    );
  }
}

class _RoomBlock extends StatelessWidget {
  final Room room;
  const _RoomBlock({required this.room});

  @override
  Widget build(BuildContext context) {
    final details = <({String label, String value})>[
      for (final entry in [
        (label: 'Primary use', value: room.primaryUse),
        (label: 'Must-haves', value: room.mustHaves),
        (label: 'Storage', value: room.storageNeeds),
        (label: 'Colours', value: room.colorPreference),
        (label: 'Notes', value: room.notes),
      ])
        if ((entry.value ?? '').trim().isNotEmpty)
          (label: entry.label, value: prettyValue(entry.value!.trim())),
    ];
    final items = [
      for (final item in room.items)
        if ((item.item ?? item.category ?? '').isNotEmpty)
          (item.item ?? item.category)!,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(prettyValue(room.displayName), style: display(15)),
            ),
            if ((room.floor ?? '').isNotEmpty)
              Text(room.floor!, style: bodyText(12, color: inkFaint)),
          ],
        ),
        for (final detail in details) ...[
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${detail.label}: ',
                  style: bodyText(13, color: inkFaint, weight: FontWeight.w600),
                ),
                TextSpan(
                  text: detail.value,
                  style: bodyText(13, color: ink),
                ),
              ],
            ),
          ),
        ],
        if (items.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in items)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: const BoxDecoration(
                    color: surfaceTint,
                    borderRadius: pillRadius,
                  ),
                  child: Text(
                    prettyValue(item),
                    style: bodyText(12, color: terra),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
