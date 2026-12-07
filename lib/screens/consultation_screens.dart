import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../market.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/native.dart';
import '../widgets/widgets.dart';
import 'designer_profile_screen.dart';
import 'designer_search_screen.dart';
import 'profile_screen.dart' show SupportView;
import 'shortlist_screen.dart';

/// Before a designer is chosen there is no chat thread, so questions go to
/// BeSpoke support.
void openSupport(BuildContext context) => Navigator.of(context).push(
  MaterialPageRoute(
    builder: (_) => Scaffold(appBar: AppBar(title: const Text('Help & support')), body: const SupportView()),
  ),
);

const _visitGets = [
  'A walk through your home, with measurements',
  'How the designer would plan each room',
  'A rough cost, with no obligation',
];
const _callGets = [
  'Your home and photos, talked through',
  'The designer’s approach',
  'Rough costs and timing, with no obligation',
];
const _visitPrep = [
  ('Your floor plan', 'A photo of it is enough'),
  ('Building rules', 'Work hours, lift use, deposits'),
  ('Budget and must-haves', 'What stays, what goes?'),
];
const _callPrep = [
  ('Photos of each room', 'Phone photos are fine'),
  ('Your floor plan', 'If you have one'),
  ('Budget and must-haves', 'What stays, what goes?'),
];

// ---- book ---------------------------------------------------------------------

/// Pick a format and a time. Sending it makes a *request*: the designer
/// confirms, proposes another time, or declines.
class BookConsultationScreen extends StatefulWidget {
  final PublicDesigner designer;

  /// Set when moving an existing booking to a new time.
  final Consultation? reschedule;
  final Future<List<SlotDay>> Function(int designerId)? loadSlots;
  final Future<Consultation> Function({
    required int designerId,
    required String format,
    required String slotAt,
    String? address,
  })?
  submit;
  const BookConsultationScreen({super.key, required this.designer, this.reschedule, this.loadSlots, this.submit});

  @override
  State<BookConsultationScreen> createState() => _BookConsultationScreenState();
}

class _BookConsultationScreenState extends State<BookConsultationScreen> {
  late Future<List<SlotDay>> _slots = _load();
  late ConsultFormat? _format = _initialFormat();
  final _address = TextEditingController();
  int _day = 0;
  Slot? _slot;
  bool _busy = false;
  String? _addressError;

  Future<List<SlotDay>> _load() => (widget.loadSlots ?? Api.designerSlots)(widget.designer.id);

  ConsultFormat? _initialFormat() {
    final formats = market.formats;
    final current = widget.reschedule?.format;
    return formats.where((f) => f.code == current).firstOrNull ?? formats.firstOrNull;
  }

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  bool get _needsAddress => (_format?.isVisit ?? false) && widget.reschedule == null;

  Future<void> _submit() async {
    final slot = _slot;
    final format = _format;
    if (slot == null || format == null || _busy) return;
    final address = _address.text.trim();
    if (_needsAddress && address.length < 10) {
      setState(() { _addressError = 'Enter the full address for the visit.'; });
      return;
    }
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() { _busy = true; _addressError = null; });
    try {
      final existing = widget.reschedule;
      final booked = existing != null
          ? await Api.rescheduleConsultation(existing.id, slot.at)
          : await (widget.submit ?? Api.requestConsultation)(
              designerId: widget.designer.id,
              format: format.code,
              slotAt: slot.at,
              address: _needsAddress ? address : null,
            );
      nav.pushReplacement(MaterialPageRoute(builder: (_) => BookingStatusScreen(consultation: booked, goHome: true)));
    } catch (e) {
      // 409: someone took the slot a moment ago. Show fresh times.
      messenger.showSnackBar(SnackBar(content: Text(userMessage(e))));
      if (mounted) setState(() { _busy = false; _slot = null; _slots = _load(); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.designer;
    final format = _format;
    final formats = market.formats;
    final when = _slot?.time;
    return Scaffold(
      appBar: AppBar(),
      bottomNavigationBar: FlowBar(
        note: '${d.firstName} confirms the time. Nothing to pay.',
        child: PrimaryButton(
          label: when == null ? 'Choose a time' : 'Request ${formatSlot(when)}',
          busy: _busy,
          onPressed: when == null ? null : _submit,
        ),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
        const MicroLabel('Consultation'),
        const SizedBox(height: 6),
        Text(
          widget.reschedule != null
              ? 'Pick a new time with ${d.firstName}'
              : 'Book a ${(format?.label ?? 'consultation').toLowerCase()} with ${d.firstName}',
          style: display(24, height: 1.2),
        ),
        const SizedBox(height: 20),
        Text('What you get', style: display(17)),
        const SizedBox(height: 8),
        for (final line in (format?.isVisit ?? false) ? _visitGets : _callGets) _Bullet(line),
        if (formats.length > 1 && widget.reschedule == null) ...[
          const SizedBox(height: 20),
          Text('How would you like to meet?', style: display(17)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final f in formats)
              ChoiceChip(
                label: Text('${f.label} · ${f.minutes} min · free'),
                selected: f.code == format?.code,
                onSelected: (_) => setState(() { _format = f; }),
              ),
          ]),
        ],
        if (_needsAddress) ...[
          const SizedBox(height: 20),
          LabeledField(
            'Address for the visit',
            child: TextField(
              controller: _address,
              minLines: 2,
              maxLines: 3,
              textCapitalization: TextCapitalization.words,
              keyboardType: TextInputType.streetAddress,
              decoration: InputDecoration(
                hintText: market.isIndia ? 'Flat, building, society and PIN' : 'Flat, building, street and postcode',
                errorText: _addressError,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text('Shared with ${d.firstName} only after the visit is confirmed.', style: bodyText(12.5, color: inkFaint)),
        ],
        const SizedBox(height: 20),
        Text('Choose a time', style: display(17)),
        if (market.timeZoneLabel.isNotEmpty) Text(market.timeZoneLabel, style: bodyText(12.5, color: inkFaint)),
        const SizedBox(height: 10),
        FutureBuilder<List<SlotDay>>(
          future: _slots,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Column(children: [Skeleton(height: 56), Skeleton(height: 44), Skeleton(height: 44)]);
            }
            if (snap.hasError) {
              return ErrorView(userMessage(snap.error), onRetry: () => setState(() { _slots = _load(); }));
            }
            final days = snap.data!;
            if (days.isEmpty) {
              return Text('${d.firstName} has no open times this week. Try again in a day or two.',
                  style: bodyText(13.5));
            }
            final day = days[_day.clamp(0, days.length - 1)];
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final (i, x) in days.indexed)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('${weekdayShort(x.date)} ${x.date.day}'),
                        selected: i == _day,
                        onSelected: (_) => setState(() { _day = i; _slot = null; }),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final s in day.slots)
                  if (s.time != null)
                    ChoiceChip(
                      label: Text(clock(s.time!)),
                      selected: _slot?.at == s.at,
                      onSelected: s.taken ? null : (_) => setState(() { _slot = s; }),
                    ),
              ]),
            ]);
          },
        ),
        if (when != null && format != null) ...[
          const SizedBox(height: 20),
          SectionCard(
            tinted: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${format.label} · ${formatSlot(when)}', style: bodyText(14.5, color: ink, weight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text('Free · ${format.minutes} minutes', style: bodyText(13.5)),
            ]),
          ),
        ],
        const SizedBox(height: 20),
        Text('What happens next', style: display(17)),
        const SizedBox(height: 8),
        _Bullet('${d.firstName} confirms, or suggests another time'),
        _Bullet('Confirmation by ${market.channel}'),
        const _Bullet('Reschedule or cancel free, any time before you meet'),
      ]),
    );
  }
}

class _Bullet extends StatelessWidget {
  final String text;
  const _Bullet(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Padding(padding: EdgeInsets.only(top: 7), child: Icon(Icons.circle, size: 5, color: terra)),
      const SizedBox(width: 10),
      Expanded(child: Text(text, style: bodyText(14, color: ink))),
    ]),
  );
}

// ---- status -------------------------------------------------------------------

/// Opens a booking from just its id (notification links).
class BookingLinkScreen extends StatefulWidget {
  final int id;
  final Future<Consultation> Function(int id)? load;
  const BookingLinkScreen({super.key, required this.id, this.load});

  @override
  State<BookingLinkScreen> createState() => _BookingLinkScreenState();
}

class _BookingLinkScreenState extends State<BookingLinkScreen> {
  late Future<Consultation> _future = _load();
  Future<Consultation> _load() => (widget.load ?? Api.consultation)(widget.id);

  @override
  Widget build(BuildContext context) => FutureBuilder<Consultation>(
    future: _future,
    builder: (context, snap) {
      if (snap.hasData) return BookingStatusScreen(consultation: snap.data!, load: widget.load);
      return Scaffold(
        appBar: AppBar(),
        body: snap.hasError
            ? ErrorView(userMessage(snap.error), onRetry: () => setState(() { _future = _load(); }))
            : const LoadingView(),
      );
    },
  );
}

/// One booking through its whole life: requested, confirmed (how to join),
/// done (the designer's summary, or "not sent yet"), declined, cancelled.
class BookingStatusScreen extends StatefulWidget {
  final Consultation consultation;
  final Future<Consultation> Function(int id)? load;

  /// Just sent: show the confirmation for a moment, then go back home.
  final bool goHome;
  const BookingStatusScreen({super.key, required this.consultation, this.load, this.goHome = false});

  @override
  State<BookingStatusScreen> createState() => _BookingStatusScreenState();
}

class _BookingStatusScreenState extends State<BookingStatusScreen> {
  late Consultation _c = widget.consultation;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    if (widget.goHome) {
      _home = Timer(const Duration(seconds: 3), () {
        // Not if they've opened something from here (reschedule, cancel).
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          Navigator.of(context).popUntil((r) => r.isFirst);
        }
      });
    }
  }

  Timer? _home;

  @override
  void dispose() {
    _home?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final fresh = await (widget.load ?? Api.consultation)(_c.id);
      if (mounted) setState(() { _c = fresh; });
    } catch (_) {
      // Keep showing what we have; pull to refresh retries.
    }
  }

  Future<void> _act(Future<Consultation> Function() action) async {
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() { _busy = true; });
    try {
      final next = await action();
      if (mounted) setState(() { _c = next; });
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(userMessage(e))));
    } finally {
      if (mounted) setState(() { _busy = false; });
    }
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Cancel this booking?'),
        content: Text('We’ll let ${_c.firstName} know. There is no charge.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep it')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Cancel booking')),
        ],
      ),
    );
    if (ok == true) await _act(() => Api.cancelConsultation(_c.id));
  }

  PublicDesigner get _designer => PublicDesigner.fromJson({
    'id': _c.designerId,
    'name': _c.designerName,
    'avatarUrl': _c.designerAvatarUrl,
    'companyName': _c.studioName,
  });

  void _pickTime() => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => BookConsultationScreen(designer: _designer, reschedule: _c)))
      .then((_) => _refresh());

  void _shortlist() =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ShortlistScreen()));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    bottomNavigationBar: _bar(),
    body: RefreshIndicator(
      color: terra,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: switch (_c.status) {
          'CONFIRMED' => _confirmed(),
          'DONE' => _done(),
          'DECLINED' => _declined(),
          'CANCELLED' => _cancelled(),
          _ => _requested(),
        },
      ),
    ),
  );

  Widget _head(IconData icon, Color color, String title, [String? sub]) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: color, size: 34),
        const SizedBox(height: 12),
        Text(title, style: display(24, height: 1.2)),
        if (sub != null) ...[const SizedBox(height: 6), Text(sub, style: bodyText(14))],
        const SizedBox(height: 20),
      ]);

  Widget _when() {
    final format = _c.isVisit ? 'Site visit' : 'Video call';
    return SectionCard(
      tinted: true,
      child: Row(children: [
        FlowAvatar(_c.designerName, _c.designerAvatarUrl),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(formatSlot(_c.slotAt), style: bodyText(15, color: ink, weight: FontWeight.w700)),
            Text(
              [format, '${_c.durationMin} min', if (market.timeZoneLabel.isNotEmpty) market.timeZoneLabel].join(' · '),
              style: bodyText(13),
            ),
          ]),
        ),
      ]),
    );
  }

  List<Widget> _manage() => [
    const SizedBox(height: 14),
    Row(children: [
      Expanded(child: OutlineButton(label: 'Reschedule', onPressed: _busy ? null : _pickTime)),
      const SizedBox(width: 10),
      Expanded(child: OutlineButton(label: 'Cancel', color: bad, onPressed: _busy ? null : _cancel)),
    ]),
  ];

  // Requested is not booked: nothing here may read as a confirmation.
  List<Widget> _requested() => [
    _head(Icons.schedule_send_outlined, warn, 'Request sent',
        'Waiting for ${_c.firstName} to confirm. You’ll hear by ${market.channel}.'),
    _when(),
    if (_c.proposedAt != null) ...[
      const SizedBox(height: 14),
      SectionCard(
        background: warnSoft,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${_c.firstName} suggests another time', style: bodyText(14.5, color: ink, weight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(formatSlot(_c.proposedAt), style: display(18)),
          const SizedBox(height: 12),
          DecisionButtons(
            primary: PrimaryButton(
              label: 'Accept this time',
              busy: _busy,
              onPressed: () => _act(() => Api.answerProposedTime(_c.id, accept: true)),
            ),
            secondary: OutlineButton(
              label: 'Pick another',
              onPressed: _busy
                  ? null
                  : () async {
                      await _act(() => Api.answerProposedTime(_c.id, accept: false));
                      if (mounted) _pickTime();
                    },
            ),
          ),
        ]),
      ),
    ],
    ..._manage(),
  ];

  /// Google Calendar's "add event" page: opens in the Calendar app where
  /// installed, else the browser. No calendar permission or package needed.
  String? _calendarUrl() {
    final start = _c.slotInstant;
    if (start == null) return null;
    String stamp(DateTime d) => '${d.toIso8601String().replaceAll(RegExp(r'[-:]'), '').split('.').first}Z';
    final end = start.add(Duration(minutes: _c.durationMin));
    return Uri.https('calendar.google.com', '/calendar/render', {
      'action': 'TEMPLATE',
      'text': '${_c.isVisit ? 'Site visit' : 'Video call'} with ${_c.designerName} (BeSpoke)',
      'dates': '${stamp(start)}/${stamp(end)}',
      'details': _c.meetingUrl == null ? 'Your BeSpoke consultation.' : 'Join: ${_c.meetingUrl}',
      'location': ?(_c.isVisit ? _c.address : _c.meetingUrl),
    }).toString();
  }

  /// A visit happening today: what the homeowner needs at the door.
  Widget _visitToday() {
    final at = _c.slotAt!;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: SectionCard(
        background: goodSoft,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${_c.firstName} visits today at ${clock(at)}', style: display(17)),
          if (_c.address != null) ...[const SizedBox(height: 4), Text(_c.address!, style: bodyText(13.5, color: ink))],
          const SizedBox(height: 10),
          _Bullet('Tell your building or society security to expect ${_c.firstName}'),
          const _Bullet('Keep the floor plan and any building rules handy'),
          const _Bullet('Running late or need to move it? Reschedule below'),
        ]),
      ),
    );
  }

  List<Widget> _confirmed() => [
    _head(Icons.check_circle_outline_rounded, good, 'You’re booked with ${_c.firstName}'),
    _when(),
    if (_c.isVisit && _c.slotAt != null && DateUtils.isSameDay(_c.slotAt, DateTime.now())) _visitToday(),
    if (_calendarUrl() case final url?)
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: terraDeep, padding: EdgeInsets.zero),
          onPressed: () => openExternal(context, url),
          icon: const Icon(Icons.event_available_outlined, size: 18),
          label: const Text('Add to calendar'),
        ),
      ),
    const SizedBox(height: 20),
    Text('How to join', style: display(17)),
    const SizedBox(height: 6),
    Text(
      _c.isVisit
          ? '${_c.firstName} comes to your home.${_c.address == null ? '' : '\n${_c.address}'}'
          : _c.meetingUrl == null
          ? 'Your meeting link will appear here and in your ${market.channel}.'
          : 'Join with the link below, or from your ${market.channel}. BeSpoke doesn’t record calls.',
      style: bodyText(14, color: ink),
    ),
    const SizedBox(height: 20),
    Text('Before you meet', style: display(17)),
    const SizedBox(height: 8),
    for (final p in _c.isVisit ? _visitPrep : _callPrep)
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p.$1, style: bodyText(14, color: ink, weight: FontWeight.w600)),
          Text(p.$2, style: bodyText(13)),
        ]),
      ),
    ..._manage(),
  ];

  List<Widget> _done() {
    final s = _c.summary;
    if (s == null || s.sentAt == null) {
      return [
        _head(Icons.hourglass_top_rounded, warn, '${_c.firstName} hasn’t sent the summary yet',
            'We’ve reminded ${_c.firstName}. It usually arrives within 2 days. You can still decide without it.'),
        _when(),
      ];
    }
    final build = market.range(s.buildMin, s.buildMax);
    final advice = <(String, String)>[
      if (s.recommendation != null) ('Recommended', s.recommendation!),
      if (s.fee != null) ('Design fee', s.fee!),
      if (build.isNotEmpty) ('Build estimate', '$build · not binding'),
      if (s.start != null) ('Can start', s.start!),
    ];
    return [
      const MicroLabel('After your call'),
      const SizedBox(height: 6),
      Text('${_c.firstName}’s summary', style: display(24)),
      Text(formatSlot(_c.slotAt), style: bodyText(13)),
      if (s.discussed.isNotEmpty) ...[
        const SizedBox(height: 20),
        Text('What you talked about', style: display(17)),
        const SizedBox(height: 8),
        for (final line in s.discussed) _Bullet(line),
      ],
      if (advice.isNotEmpty) ...[
        const SizedBox(height: 20),
        Text('Advice from ${_c.firstName}', style: display(17)),
        const SizedBox(height: 8),
        SectionCard(
          child: Column(children: [
            for (final (i, a) in advice.indexed)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(border: i == 0 ? null : const Border(top: hairline)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 118, child: Text(a.$1, style: bodyText(13))),
                  Expanded(child: Text(a.$2, style: bodyText(13.5, color: ink, weight: FontWeight.w600))),
                ]),
              ),
          ]),
        ),
      ],
    ];
  }

  List<Widget> _declined() => [
    _head(Icons.info_outline_rounded, inkMuted, '${_c.firstName} can’t take your project', _c.declineReason),
    const SectionCard(
      background: goodSoft,
      child: Text('Nothing was charged, so there is nothing to refund.'),
    ),
  ];

  List<Widget> _cancelled() => [
    _head(Icons.event_busy_outlined, inkMuted, 'This booking was cancelled', 'There was no charge.'),
  ];

  Widget? _bar() => switch (_c.status) {
    'CONFIRMED' when !_c.isVisit && _c.meetingUrl != null => FlowBar(
      child: PrimaryButton(
        label: 'Join the call',
        icon: Icons.videocam_outlined,
        onPressed: () => openExternal(context, _c.meetingUrl!),
      ),
    ),
    'DONE' => FlowBar(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        PrimaryButton(label: 'See your shortlist', onPressed: _shortlist),
        TextButton(onPressed: () => openSupport(context), child: const Text('Ask BeSpoke a question')),
      ]),
    ),
    'DECLINED' || 'CANCELLED' => FlowBar(
      child: PrimaryButton(
        label: 'See designers who fit',
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const DesignerSearchScreen())),
      ),
    ),
    _ => null,
  };
}
