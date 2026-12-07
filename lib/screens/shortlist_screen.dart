import 'package:flutter/material.dart';

import '../api.dart';
import '../market.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'brief_wizard_screen.dart';
import 'chat_screen.dart';
import 'consultation_screens.dart';
import 'designer_profile_screen.dart';
import 'designer_search_screen.dart';
import 'discover_screens.dart';

String shortlistStatusLabel(String status) => switch (status) {
  'CALL_BOOKED' => 'Call booked',
  'CALL_DONE' => 'Call done',
  'CHOSEN' => 'Chosen',
  _ => 'Saved',
};

/// One compare row: a label and one value per designer, in entry order.
typedef CompareRow = ({String label, List<String> values});

/// The compare table's rows. A row whose value is the same for every
/// designer says nothing, so it is moved to [same] and named once instead of
/// being shown as if it were a difference.
({List<CompareRow> shown, List<CompareRow> same}) compareRows(List<ShortlistEntry> entries) {
  String fit(PublicDesigner d) {
    final f = d.fit;
    if (f == null) return '—';
    if (f.fits) return f.likeYours > 0 ? '${f.likeYours} homes like yours' : 'Fits your brief';
    return f.partial ? (f.reason ?? 'Partly fits') : '—';
  }

  String estimate(ShortlistEntry e) {
    final s = e.consultation?.summary;
    final range = market.range(s?.buildMin, s?.buildMax);
    if (range.isNotEmpty) return range;
    return e.consultation?.active ?? false ? 'after the call' : '—';
  }

  final rows = <CompareRow>[
    (label: 'Fit', values: [for (final e in entries) fit(e.designer)]),
    (label: 'Estimate', values: [for (final e in entries) estimate(e)]),
    (label: 'Design fee', values: [for (final e in entries) e.consultation?.summary?.fee ?? '—']),
    (
      label: 'Can start',
      values: [
        for (final e in entries)
          e.consultation?.summary?.start ??
              (e.designer.page?.availableFrom == null ? '—' : formatMonth(e.designer.page!.availableFrom)),
      ],
    ),
    (
      label: 'Rating',
      values: [
        for (final e in entries)
          e.designer.rating == null
              ? 'No BeSpoke reviews yet'
              : '${e.designer.rating!.toStringAsFixed(1)} · ${e.designer.ratingCount ?? 0}',
      ],
    ),
  ];
  // A row nobody has a value for yet says nothing at all: leave it out.
  final known = rows.where((r) => r.values.any((v) => v != '—')).toList();
  bool identical(CompareRow r) => entries.length > 1 && r.values.toSet().length == 1;
  return (shown: known.where((r) => !identical(r)).toList(), same: known.where(identical).toList());
}

// ---- shortlist ----------------------------------------------------------------

/// Up to three designers for this project, side by side. Any of them can be
/// chosen, with or without a call first.
class ShortlistScreen extends StatefulWidget {
  final Future<Shortlist?> Function()? load;
  final Future<void> Function(int designerId)? choose;
  const ShortlistScreen({super.key, this.load, this.choose});

  @override
  State<ShortlistScreen> createState() => _ShortlistScreenState();
}

class _ShortlistScreenState extends State<ShortlistScreen> {
  late Future<Shortlist?> _future = _load();
  int? _pick;

  Future<Shortlist?> _load() => (widget.load ?? Api.shortlist)();
  void _reload() {
    if (mounted) setState(() { _future = _load(); });
  }

  void _push(Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen)).then((_) => _reload());

  void _continue(ShortlistEntry picked, List<ShortlistEntry> entries) => _push(
    ChooseConfirmScreen(entry: picked, others: entries.where((e) => e != picked).toList(), choose: widget.choose),
  );

  /// Keep the other bookings and come back after them.
  void _wait(List<ShortlistEntry> pending) {
    setState(() { _pick = null; });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
        'Your ${pending.length == 1 ? 'booking' : 'bookings'} with '
        '${pending.map((e) => e.designer.firstName).join(' and ')} ${pending.length == 1 ? 'stays' : 'stay'}. '
        'Compare again after the call.',
      ),
    ));
  }

  Future<void> _remove(ShortlistEntry e) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await Api.unsaveDesigner(e.designer.id);
      if (_pick == e.designer.id) _pick = null;
    } catch (err) {
      messenger.showSnackBar(SnackBar(content: Text(userMessage(err))));
    }
    _reload();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Shortlist?>(
    future: _future,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return Scaffold(
          appBar: AppBar(),
          body: const Padding(
            padding: EdgeInsets.all(20),
            child: Column(children: [Skeleton(height: 26, width: 220), Skeleton(height: 180), Skeleton(height: 120)]),
          ),
        );
      }
      if (snap.hasError) {
        return Scaffold(appBar: AppBar(), body: ErrorView(userMessage(snap.error), onRetry: _reload));
      }
      final list = snap.data;
      if (list != null && list.decided) return const WorkingWithScreen();
      final entries = list?.entries ?? const <ShortlistEntry>[];
      final picked = entries.length == 1 ? entries.single : entries.where((e) => e.designer.id == _pick).firstOrNull;
      return Scaffold(
        appBar: AppBar(),
        bottomNavigationBar: entries.isEmpty
            ? null
            : FlowBar(
                note: entries.length > 1
                    ? 'We let the others know politely. You confirm on the next step.'
                    : 'You confirm on the next step.',
                child: PrimaryButton(
                  label: picked == null ? 'Choose a designer' : 'Continue with ${picked.designer.firstName}',
                  onPressed: picked == null ? null : () => _continue(picked, entries),
                ),
              ),
        body: entries.isEmpty
            ? EmptyState(
                icon: Icons.favorite_border_rounded,
                title: 'Your shortlist is empty',
                message: 'Save up to ${list?.max ?? 3} designers to compare them side by side.',
                action: PrimaryButton(
                  label: 'Find designers',
                  expand: false,
                  onPressed: () => _push(const DesignerSearchScreen()),
                ),
              )
            : ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
                const MicroLabel('Your shortlist'),
                const SizedBox(height: 6),
                Text(
                  entries.length == 1 ? 'Your shortlisted designer' : 'Compare your ${entries.length} designers',
                  style: display(24, height: 1.2),
                ),
                const SizedBox(height: 6),
                Text(
                  'Up to ${list!.max} designers at a time for this project. You can choose anyone, with or without a call.',
                  style: bodyText(13.5),
                ),
                const SizedBox(height: 18),
                _table(entries),
                if (entries.length < list.max) ...[
                  const SizedBox(height: 14),
                  OutlineButton(label: 'Add another designer', onPressed: () => _push(const DesignerSearchScreen())),
                ],
              ]),
      );
    },
  );

  Widget _table(List<ShortlistEntry> entries) {
    final rows = compareRows(entries);
    final cancelled = _pick == null
        ? const <ShortlistEntry>[]
        : entries.where((e) => e.designer.id != _pick && (e.consultation?.active ?? false)).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final e in entries)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _Column(
                single: entries.length == 1,
                e,
                picked: _pick == e.designer.id || entries.length == 1,
                onPick: () => setState(() { _pick = _pick == e.designer.id ? null : e.designer.id; }),
                onOpen: () => _push(DesignerProfileScreen(designer: e.designer)),
                onBooking: e.consultation == null ? null : () => _push(BookingStatusScreen(consultation: e.consultation!)),
                onRemove: () => _remove(e),
              ),
            ),
          ),
      ]),
      const SizedBox(height: 14),
      for (final r in rows.shown) ...[
        const Divider(height: 1, color: line),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            MicroLabel(r.label),
            const SizedBox(height: 4),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final v in r.values)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(v, style: bodyText(13, color: ink, weight: FontWeight.w600, height: 1.3)),
                  ),
                ),
            ]),
          ]),
        ),
      ],
      const Divider(height: 1, color: line),
      if (rows.same.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(
          'Same for every designer, so not shown: '
          '${rows.same.map((r) => '${r.label} (${r.values.first.toLowerCase()})').join(', ')}',
          style: bodyText(12.5, color: inkFaint),
        ),
      ],
      const SizedBox(height: 10),
      Text(
        market.platformPackages
            ? 'Package prices are the same with every designer. Estimates differ only by the scope each '
                  'visit found, and aren’t binding. BeSpoke doesn’t rank designers.'
            : 'Estimates come from each designer’s call and aren’t binding. BeSpoke doesn’t rank designers.',
        style: bodyText(12.5, color: inkFaint),
      ),
      if (cancelled.isNotEmpty) ...[
        const SizedBox(height: 14),
        SectionCard(
          tinted: true,
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              [
                for (final e in cancelled)
                  '${e.designer.firstName}’s ${e.consultation!.isVisit ? 'visit' : 'call'} is '
                      '${formatSlot(e.consultation!.slotAt)}.',
              ].join(' '),
              style: bodyText(14, color: ink, weight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(
              'Decide now, or wait for that call? Deciding now cancels it, at no cost.',
              style: bodyText(13.5),
            ),
            const SizedBox(height: 12),
            DecisionButtons(
              primary: PrimaryButton(
                label: 'Decide now',
                onPressed: () => _continue(entries.firstWhere((e) => e.designer.id == _pick), entries),
              ),
              secondary: OutlineButton(
                label: 'Wait for ${cancelled.first.designer.firstName}',
                onPressed: () => _wait(cancelled),
              ),
            ),
          ]),
        ),
      ],
    ]);
  }
}

class _Column extends StatelessWidget {
  final ShortlistEntry e;
  final bool picked;
  final VoidCallback onPick;
  final VoidCallback onOpen;
  final VoidCallback? onBooking;
  final VoidCallback onRemove;
  final bool single;
  const _Column(
    this.e, {
    required this.picked,
    required this.onPick,
    required this.onOpen,
    required this.onBooking,
    required this.onRemove,
    this.single = false,
  });

  @override
  Widget build(BuildContext context) {
    final d = e.designer;
    // Only the designer's own work: a studio-wide photo repeated on every card says nothing.
    final photo = d.cardPhotoUrl ?? d.page?.coverUrl;
    return Column(children: [
      InkWell(
        onTap: onOpen,
        child: Column(children: [
          // Same box with or without a photo, so the columns line up.
          // One column spans the screen: keep its photo a banner, not a square.
          ClipRRect(
            borderRadius: cardRadius,
            child: AspectRatio(
              aspectRatio: single ? 16 / 9 : 1,
              child: photo == null
                  ? ColoredBox(color: surfaceTint, child: Center(child: FlowAvatar(d.name, d.avatarUrl, radius: 30)))
                  : netImage(photo),
            ),
          ),
          const SizedBox(height: 8),
          Text(d.firstName, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(15)),
          if (d.companyName != null)
            Text(d.companyName!, maxLines: 1, overflow: TextOverflow.ellipsis, style: bodyText(11.5)),
        ]),
      ),
      const SizedBox(height: 6),
      InkWell(onTap: onBooking, child: FlowPill(shortlistStatusLabel(e.status))),
      const SizedBox(height: 8),
      SizedBox(
        width: double.infinity,
        child: picked
            ? FilledButton(
                onPressed: onPick,
                style: FilledButton.styleFrom(minimumSize: const Size(0, 38), padding: EdgeInsets.zero),
                child: const Text('✓ Chosen'),
              )
            : OutlinedButton(
                onPressed: onPick,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: EdgeInsets.zero,
                  foregroundColor: ink,
                ),
                child: const Text('Choose'),
              ),
      ),
      TextButton(
        onPressed: onRemove,
        style: TextButton.styleFrom(foregroundColor: inkFaint, minimumSize: const Size(0, 32)),
        child: const Text('Remove'),
      ),
    ]);
  }
}

// ---- choose -------------------------------------------------------------------

/// The last step before the project moves to a studio. Says plainly what
/// choosing does in this market, then does it once.
class ChooseConfirmScreen extends StatefulWidget {
  final ShortlistEntry entry;
  final List<ShortlistEntry> others;
  final Future<void> Function(int designerId)? choose;
  const ChooseConfirmScreen({super.key, required this.entry, this.others = const [], this.choose});

  @override
  State<ChooseConfirmScreen> createState() => _ChooseConfirmScreenState();
}

class _ChooseConfirmScreenState extends State<ChooseConfirmScreen> {
  bool _busy = false;

  Future<void> _choose() async {
    if (_busy) return;
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() { _busy = true; });
    try {
      await (widget.choose ?? Api.chooseDesigner)(widget.entry.designer.id);
      // Home, workspace and chat all key off the journey: tell them it moved.
      briefVersion.value++;
      nav.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const WorkingWithScreen()), (r) => r.isFirst);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(userMessage(e))));
      if (mounted) setState(() { _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.entry.designer;
    final m = market;
    final studio = d.companyName ?? 'the studio';
    final dropped = widget.others.where((e) => e.consultation?.active ?? false).toList();
    return Scaffold(
      appBar: AppBar(),
      bottomNavigationBar: FlowBar(
        note: m.canCancel ? null : 'This can’t be undone in the app.',
        child: PrimaryButton(label: 'Choose ${d.firstName}', busy: _busy, onPressed: _choose),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
        const MicroLabel('Your choice'),
        const SizedBox(height: 6),
        Text('Work with ${d.firstName}?', style: display(24, height: 1.2)),
        const SizedBox(height: 4),
        Text([d.companyName, d.city].whereType<String>().join(' · '), style: bodyText(13.5)),
        const SizedBox(height: 18),
        SectionCard(
          background: m.canCancel ? goodSoft : warnSoft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m.chooseTitle, style: display(17)),
            const SizedBox(height: 4),
            Text(m.chooseBody, style: bodyText(14, color: ink)),
          ]),
        ),
        const SizedBox(height: 22),
        Text('What happens next', style: display(17)),
        const SizedBox(height: 8),
        _Step('Your project moves to $studio', 'Chat with ${d.firstName} opens in the app.'),
        _Step('$studio sends your quote', 'Scope, price and payment stages, in your project.'),
        const _Step('You approve the quote', 'Nothing is paid before that.'),
        if (dropped.isNotEmpty)
          _Step(
            'Your booking with ${dropped.map((e) => e.designer.firstName).join(' and ')} is cancelled',
            'At no cost. We let them know politely.',
          ),
      ]),
    );
  }
}

class _Step extends StatelessWidget {
  final String title;
  final String body;
  const _Step(this.title, this.body);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Padding(padding: EdgeInsets.only(top: 3), child: Icon(Icons.arrow_forward_rounded, size: 16, color: terra)),
      const SizedBox(width: 10),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: bodyText(14, color: ink, weight: FontWeight.w600)),
          Text(body, style: bodyText(13.5)),
        ]),
      ),
    ]),
  );
}

// ---- after choosing -----------------------------------------------------------

/// "You're working with {designer}": what happens next, any changed terms
/// waiting for an answer, and — only where the market gives the right — the
/// cancellation deadline.
class WorkingWithScreen extends StatefulWidget {
  final Future<Journey> Function()? loadJourney;
  final Future<List<Quote>> Function()? loadQuotes;
  final DateTime Function()? now;
  const WorkingWithScreen({super.key, this.loadJourney, this.loadQuotes, this.now});

  @override
  State<WorkingWithScreen> createState() => _WorkingWithScreenState();
}

class _WorkingWithScreenState extends State<WorkingWithScreen> {
  late Future<(Journey, List<Quote>)> _future = _load();

  Future<(Journey, List<Quote>)> _load() async {
    final journey = (widget.loadJourney ?? Api.journey)();
    // Quotes are a bonus here; the page still stands without them.
    final quotes = (widget.loadQuotes ?? Api.quotes)().catchError((_) => <Quote>[]);
    return (await journey, await quotes);
  }

  void _reload() {
    if (mounted) setState(() { _future = _load(); });
  }

  void _push(Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen)).then((_) => _reload());

  @override
  Widget build(BuildContext context) => FutureBuilder<(Journey, List<Quote>)>(
    future: _future,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return Scaffold(appBar: AppBar(), body: const LoadingView());
      }
      if (snap.hasError) {
        return Scaffold(appBar: AppBar(), body: ErrorView(userMessage(snap.error), onRetry: _reload));
      }
      final (j, quotes) = snap.data!;
      final name = j.designer?.name ?? j.company?.name ?? 'your designer';
      final first = name.trim().split(' ').first;
      final studio = j.company?.name ?? 'The studio';
      final approved = quotes.where((q) => q.status == 'APPROVED').fold<Quote?>(
        null,
        (a, b) => a == null || b.version > a.version ? b : a,
      );
      final proposed = approved == null
          ? null
          // A changed-terms proposal carries a note; a plain new draft doesn't.
          : quotes
                .where((q) => q.status == 'SENT' && q.changeNote != null && q.version > approved.version)
                .firstOrNull;
      return Scaffold(
        appBar: AppBar(),
        bottomNavigationBar: j.messagingUnlocked
            ? FlowBar(
                child: PrimaryButton(
                  label: 'Message $first',
                  icon: Icons.chat_bubble_outline_rounded,
                  onPressed: () => _push(const ChatScreen()),
                ),
              )
            : null,
        body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
          FlowAvatar(name, j.designer?.avatarUrl, radius: 30),
          const SizedBox(height: 12),
          Text('You’re working with $first', style: display(24, height: 1.2)),
          Text([j.company?.name, j.company?.city].whereType<String>().join(' · '), style: bodyText(13.5)),
          if (proposed != null) ...[
            const SizedBox(height: 18),
            SectionCard(
              background: warnSoft,
              onTap: () => _push(ChangedTermsScreen(current: approved!, proposed: proposed, designerName: first)),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('$first proposes changes', style: bodyText(14.5, color: ink, weight: FontWeight.w600)),
                    Text('Nothing changes unless you accept.', style: bodyText(13.5)),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: inkFaint),
              ]),
            ),
          ],
          const SizedBox(height: 22),
          Text('Here’s what happens next', style: display(17)),
          const SizedBox(height: 10),
          _Step('$studio sends your quote', approved == null ? 'It appears in your project.' : 'Done — you approved it.'),
          const _Step('Design', 'You approve every drawing before work starts.'),
          const _Step('Build and handover', 'Site updates and invoices stay in your project.'),
          const SizedBox(height: 10),
          ..._cancellation(j, studio),
        ]),
      );
    },
  );

  /// Requested, completed and refunded are three separate facts; each is
  /// shown only once it is true.
  List<Widget> _cancellation(Journey j, String studio) {
    final c = j.cancellation;
    if (c != null) {
      return [
        SectionCard(
          tinted: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              c.completed ? 'Your agreement is cancelled' : 'Cancellation requested',
              style: bodyText(14.5, color: ink, weight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(
              c.completed
                  ? 'Cancelled on ${formatDate(c.completedAt)}. We’ve told $studio.'
                  : 'Sent on ${formatDate(c.requestedAt)}. BeSpoke is confirming it with $studio.',
              style: bodyText(13.5),
            ),
            if (c.refundedAt != null || c.refundAmount != null) ...[
              const SizedBox(height: 6),
              Text(
                '${c.refundAmount == null ? 'Refund' : 'Refund of ${market.money(c.refundAmount!)}'} sent'
                '${c.refundedAt == null ? '' : ' on ${formatDate(c.refundedAt)}'}.',
                style: bodyText(13.5, color: good, weight: FontWeight.w600),
              ),
            ] else if (c.completed) ...[
              const SizedBox(height: 6),
              Text('If a refund is due, it will be shown here once it is sent.', style: bodyText(13)),
            ],
          ]),
        ),
      ];
    }
    final support = InkWell(
      onTap: () => openSupport(context),
      child: Text('Talk to BeSpoke support ›', style: bodyText(13.5, color: terraDeep, weight: FontWeight.w600)),
    );
    if (!market.canCancel) {
      return [Text('Need help with your project?', style: bodyText(13.5)), const SizedBox(height: 2), support];
    }
    final until = j.cancelUntil;
    if (until != null && !(widget.now ?? DateTime.now)().isBefore(until)) {
      return [
        Text('The cancellation period ended on ${formatDate(until.toLocal())}.', style: bodyText(13.5)),
        const SizedBox(height: 2),
        support,
      ];
    }
    return [
      SectionCard(
        background: goodSoft,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const MicroLabel('You can cancel until', color: good),
          const SizedBox(height: 4),
          Text(until == null ? 'You accept a quote' : formatDate(until.toLocal()), style: display(19)),
          const SizedBox(height: 4),
          Text(
            until == null
                ? 'Free of charge, and for ${market.cancelDays} days after you accept.'
                : 'For any reason. ${market.cancelDays} days from the day you accepted the quote.',
            style: bodyText(13.5),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () => _push(CancelAgreementScreen(studio: studio, until: until)),
            child: Text('Changed your mind? Cancel ›', style: bodyText(13.5, color: bad, weight: FontWeight.w600)),
          ),
        ]),
      ),
    ];
  }
}

// ---- cancel (markets with a window) --------------------------------------------

class CancelAgreementScreen extends StatefulWidget {
  final String studio;
  final DateTime? until;
  final Future<void> Function(String? reason)? submit;
  const CancelAgreementScreen({super.key, required this.studio, this.until, this.submit});

  @override
  State<CancelAgreementScreen> createState() => _CancelAgreementScreenState();
}

class _CancelAgreementScreenState extends State<CancelAgreementScreen> {
  final _reason = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() { _busy = true; });
    try {
      final reason = _reason.text.trim();
      await (widget.submit ?? Api.requestCancellation)(reason.isEmpty ? null : reason);
      briefVersion.value++;
      nav.pop();
    } catch (e) {
      // Includes "the cancellation period has ended" from the server.
      messenger.showSnackBar(SnackBar(content: Text(userMessage(e))));
      if (mounted) setState(() { _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    bottomNavigationBar: FlowBar(
      child: FilledButton(
        onPressed: _busy ? null : _send,
        style: FilledButton.styleFrom(backgroundColor: bad, minimumSize: const Size(double.infinity, 48)),
        child: Text(_busy ? 'Sending…' : 'Send cancellation request'),
      ),
    ),
    body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
      Text('Cancel with ${widget.studio}', style: display(24, height: 1.2)),
      const SizedBox(height: 6),
      Text(
        widget.until == null
            ? 'You haven’t accepted a quote, so you can leave free of charge.'
            : 'You can cancel until ${formatDate(widget.until!.toLocal())}, for any reason.',
        style: bodyText(14, color: ink),
      ),
      const SizedBox(height: 18),
      SectionCard(
        tinted: true,
        child: Text(
          'This sends a cancellation request dated today. BeSpoke confirms it with the studio. '
          'If you have paid anything, the refund is arranged separately and shown in the app once it is sent.',
          style: bodyText(13.5, color: ink),
        ),
      ),
      const SizedBox(height: 18),
      LabeledField(
        'Tell us why (optional)',
        child: TextField(
          controller: _reason,
          minLines: 3,
          maxLines: 5,
          maxLength: 500,
          decoration: const InputDecoration(hintText: 'It helps the designer improve.'),
        ),
      ),
      if (market.legalLine != null) Text(market.legalLine!, style: bodyText(12, color: inkFaint)),
    ]),
  );
}

// ---- changed terms ------------------------------------------------------------

/// A new quote version sent after one was approved. The approved version
/// stays in force until the customer accepts this one.
class ChangedTermsScreen extends StatefulWidget {
  final Quote current;
  final Quote proposed;
  final String designerName;
  final Future<Quote> Function(int id, String decision)? decide;
  const ChangedTermsScreen({
    super.key,
    required this.current,
    required this.proposed,
    required this.designerName,
    this.decide,
  });

  @override
  State<ChangedTermsScreen> createState() => _ChangedTermsScreenState();
}

class _ChangedTermsScreenState extends State<ChangedTermsScreen> {
  bool _busy = false;

  Future<void> _accept() async {
    if (_busy) return;
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() { _busy = true; });
    try {
      await (widget.decide ?? Api.decideQuote)(widget.proposed.id, 'APPROVED');
      nav.pop();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(userMessage(e))));
      if (mounted) setState(() { _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.current;
    final b = widget.proposed;
    final changes = <(String, String, String)>[
      if (a.total != b.total) ('Price', market.money(a.total), market.money(b.total)),
      if (a.title != b.title) ('Scope', a.title, b.title),
      if (b.proposedStartDate != null)
        ('Start date', a.proposedStartDate == null ? 'As agreed' : formatDate(a.proposedStartDate), formatDate(b.proposedStartDate)),
    ];
    return Scaffold(
      appBar: AppBar(),
      bottomNavigationBar: FlowBar(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          PrimaryButton(label: 'Accept the changes', busy: _busy, onPressed: _accept),
          TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChatScreen())),
            child: Text('Talk it through with ${widget.designerName}'),
          ),
        ]),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
        Text('${widget.designerName} proposes changes', style: display(24, height: 1.2)),
        const SizedBox(height: 6),
        Text(
          'Nothing changes unless you accept. Until then your current quote stays exactly as it is.',
          style: bodyText(14, color: ink),
        ),
        const SizedBox(height: 18),
        if (b.changeNote != null) ...[
          SectionCard(tinted: true, child: Text(b.changeNote!, style: bodyText(14, color: ink))),
          const SizedBox(height: 12),
        ],
        if (changes.isEmpty)
          Text('The details changed inside the quote. Open it in your project to compare line by line.',
              style: bodyText(13.5)),
        for (final c in changes)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SectionCard(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                MicroLabel(c.$1),
                const SizedBox(height: 6),
                Text(c.$2, style: bodyText(14, color: inkFaint).copyWith(decoration: TextDecoration.lineThrough)),
                Text(c.$3, style: bodyText(15.5, color: ink, weight: FontWeight.w700)),
              ]),
            ),
          ),
      ]),
    );
  }
}
