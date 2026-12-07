import 'package:flutter/material.dart';

import '../api.dart';
import '../market.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/film.dart';
import '../widgets/native.dart';
import '../widgets/widgets.dart';
import 'brief_wizard_screen.dart';
import 'chat_screen.dart';
import 'consultation_screens.dart';
import 'curated_screens.dart';
import 'designer_search_screen.dart';
import 'discover_screens.dart';
import 'knowledge_screens.dart';
import 'live_connect.dart';
import 'showcase_project_screen.dart';

// ---- shared by the designer-flow screens ---------------------------------------

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String weekdayShort(DateTime d) => _weekdays[d.weekday - 1];
String clock(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// `Thu 3 Dec, 11:00` — market wall-clock, 24-hour.
String formatSlot(DateTime? d) =>
    d == null ? '' : '${weekdayShort(d)} ${d.day} ${_monthNames[d.month - 1]}, ${clock(d)}';

/// "2026-12" → "December 2026"; anything else is shown as sent.
String formatMonth(String? ym) {
  final m = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(ym ?? '');
  if (m == null) return ym ?? '';
  const long = [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  final month = int.parse(m[2]!);
  return month < 1 || month > 12 ? ym! : '${long[month - 1]} ${m[1]}';
}

class FlowAvatar extends StatelessWidget {
  final String name;
  final String? url;
  final double radius;
  const FlowAvatar(this.name, this.url, {super.key, this.radius = 22});

  @override
  Widget build(BuildContext context) => url == null
      ? InitialsAvatar(name, radius: radius)
      : ClipOval(child: SizedBox(width: radius * 2, height: radius * 2, child: netImage(url)));
}

/// Pinned action area: one primary button, an optional line under it.
class FlowBar extends StatelessWidget {
  final Widget child;
  final String? note;
  const FlowBar({super.key, required this.child, this.note});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(color: surface, border: Border(top: hairline)),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          child,
          if (note != null) ...[
            const SizedBox(height: 6),
            Text(note!, textAlign: TextAlign.center, style: bodyText(12, color: inkFaint)),
          ],
        ]),
      ),
    ),
  );
}

/// Small rounded label: "New on BeSpoke", "Call booked", "Shared by studio".
class FlowPill extends StatelessWidget {
  final String text;
  final Color color;
  final Color background;
  const FlowPill(this.text, {super.key, this.color = inkMuted, this.background = surfaceTint});
  const FlowPill.good(this.text, {super.key}) : color = good, background = goodSoft;
  const FlowPill.warn(this.text, {super.key}) : color = warn, background = warnSoft;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(color: background, borderRadius: pillRadius),
    child: Text(text, style: bodyText(11.5, color: color, weight: FontWeight.w600, height: 1.2)),
  );
}

/// Grey placeholder block shown while a section loads.
class Skeleton extends StatelessWidget {
  final double height;
  final double? width;
  const Skeleton({super.key, this.height = 14, this.width});

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    width: width,
    margin: const EdgeInsets.only(bottom: 10),
    decoration: const BoxDecoration(color: surfaceTint, borderRadius: cardRadius),
  );
}

/// The one-line fit verdict on cards and the profile. Null = say nothing.
({String text, bool good})? fitLine(PublicDesigner d) {
  final fit = d.fit;
  if (fit == null) return null;
  if (fit.fits) {
    return (
      text: fit.likeYours > 0
          ? 'Fits your brief · ${d.firstName} has shared ${fit.likeYours} ${fit.likeYours == 1 ? 'home' : 'homes'} like yours'
          : 'Fits your brief',
      good: true,
    );
  }
  if (fit.partial) return (text: fit.reason ?? 'Only partly matches your brief', good: false);
  return null;
}

/// "Online now" only when the server says so and the designer allows it;
/// otherwise the measured reply time; otherwise nothing.
String? presenceLine(PublicDesigner d) {
  if (d.online) return 'Online now';
  return switch (d.replyHours) {
    null => null,
    24 => 'Usually replies within a day',
    final h => 'Usually replies within $h h',
  };
}

/// Google's rating, always apart from BeSpoke's and labelled as Google's.
class GoogleRatingLine extends StatelessWidget {
  final GoogleRating google;
  const GoogleRatingLine(this.google, {super.key});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: google.url == null ? null : () => openExternal(context, google.url!),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          'Google ${google.rating.toStringAsFixed(1)} (${google.count})${google.url == null ? '' : ' ›'}',
          style: bodyText(13.5, color: google.url == null ? ink : terraDeep, weight: FontWeight.w600),
        ),
        Text('Shown as Google shows it. Not part of the BeSpoke rating.', style: bodyText(12, color: inkFaint)),
      ]),
    ),
  );
}

/// Rating once there is a reviewed BeSpoke handover; otherwise it says so.
class BespokeRating extends StatelessWidget {
  final PublicDesigner d;
  const BespokeRating(this.d, {super.key});

  @override
  Widget build(BuildContext context) => d.rating == null
      ? const FlowPill('New on BeSpoke')
      : Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.star_rounded, size: 16, color: warn),
          const SizedBox(width: 3),
          Text(
            '${d.rating!.toStringAsFixed(1)} · ${d.ratingCount ?? 0} verified',
            style: bodyText(12.5, color: ink, weight: FontWeight.w600),
          ),
        ]);
}

// ---- profile ------------------------------------------------------------------

/// The designer profile. The card passed in renders at once; the full
/// profile, the shortlist and (when needed) nothing else load behind it.
/// Every section is left out when its data is missing — nothing is invented.
class DesignerProfileScreen extends StatefulWidget {
  final PublicDesigner designer;
  final Future<PublicDesigner> Function(int id)? load;
  final Future<Shortlist?> Function()? loadShortlist;
  const DesignerProfileScreen({super.key, required this.designer, this.load, this.loadShortlist});

  @override
  State<DesignerProfileScreen> createState() => _DesignerProfileScreenState();
}

class _DesignerProfileScreenState extends State<DesignerProfileScreen> {
  late Future<PublicDesigner> _full = _load();
  Shortlist? _shortlist;
  bool _shortlistLoaded = false;
  bool _saving = false;
  String? _room;

  Future<PublicDesigner> _load() => (widget.load ?? Api.designerProfile)(widget.designer.id);

  @override
  void initState() {
    super.initState();
    _loadShortlist();
    briefVersion.addListener(_refresh);
  }

  @override
  void dispose() {
    briefVersion.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() { _full = _load(); });
    _loadShortlist();
  }

  Future<void> _loadShortlist() async {
    Shortlist? list;
    try {
      list = await (widget.loadShortlist ?? Api.shortlist)();
    } catch (_) {}
    if (mounted) setState(() { _shortlist = list; _shortlistLoaded = true; });
  }

  Future<void> _toggleSave(PublicDesigner d) async {
    if (Api.selectedLeadId.value == null) return needsProject(context);
    final list = _shortlist;
    if (list == null || _saving) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() { _saving = true; });
    try {
      list.has(d.id) ? await Api.unsaveDesigner(d.id) : await Api.saveDesigner(d.id);
      await _loadShortlist();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(userMessage(e))));
    } finally {
      if (mounted) setState(() { _saving = false; });
    }
  }

  void _push(Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen)).then((_) {
    if (mounted) _loadShortlist();
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<PublicDesigner>(
    future: _full,
    builder: (context, snap) {
      final d = snap.data ?? widget.designer;
      final loading = snap.connectionState != ConnectionState.done;
      final film = d.page?.film;
      final cover = film?.posterUrl ?? d.page?.coverUrl ?? d.cardPhotoUrl ?? d.portfolioUrls.firstOrNull;
      final saved = _shortlist?.has(d.id) ?? false;
      return Scaffold(
        bottomNavigationBar: _bar(d),
        body: CustomScrollView(slivers: [
          SliverAppBar(
            pinned: true,
            leading: cover == null ? null : const ScrimBackButton(),
            actions: [
              if (_shortlist != null && !_shortlist!.decided)
                _HeartButton(saved: saved, overImage: cover != null, onPressed: _saving ? null : () => _toggleSave(d)),
              ShareButton('${d.name} on BeSpoke: https://bespokedesign.in/designers/${d.id}', overImage: cover != null),
            ],
            expandedHeight: cover == null ? null : 260,
            flexibleSpace: cover == null
                ? null
                : FlexibleSpaceBar(
                    background: Hero(
                      tag: 'designer-${d.id}',
                      child: film == null ? netImage(cover) : FilmPoster(film, fallbackPoster: cover),
                    ),
                  ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            sliver: SliverList.list(children: [
              _who(d),
              if (snap.hasError)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: _RetryBanner(
                    "Couldn't load the full profile.",
                    onRetry: () => setState(() { _full = _load(); }),
                  ),
                ),
              if (loading) ...const [
                SizedBox(height: 24),
                Skeleton(height: 18, width: 180),
                Skeleton(height: 90),
                Skeleton(height: 18, width: 140),
                Skeleton(height: 140),
              ] else ...[
                _trust(d),
                _fitCard(d),
                _pricing(d),
                _homes(d),
                _designs(d),
                _process(),
                _reviews(d),
                _protection(),
                _brands(d),
              ],
            ]),
          ),
        ]),
      );
    },
  );

  // ---- who ----

  Widget _who(PublicDesigner d) {
    final line = fitLine(d);
    final noBrief = d.fit != null && !d.fit!.fits && !d.fit!.partial;
    final verified = d.checks.where((c) => c.verified).map((c) => c.label).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FlowAvatar(d.name, d.avatarUrl, radius: 28),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.name, style: display(24, height: 1.15)),
            const SizedBox(height: 4),
            if ([d.title, d.city].nonNulls.isNotEmpty)
              Text([d.title, d.city].nonNulls.join(' · '), style: bodyText(13.5)),
            if (d.companyName != null)
              InkWell(
                onTap: d.companySlug == null ? null : () => openStudio(context, d.companySlug!),
                child: Text(
                  d.companySlug == null ? d.companyName! : '${d.companyName} ›',
                  style: bodyText(13.5, color: d.companySlug == null ? inkMuted : terraDeep, weight: FontWeight.w600),
                ),
              ),
            if (presenceLine(d) case final presence?) ...[
              const SizedBox(height: 4),
              Text(
                presence,
                style: bodyText(12.5, color: d.online ? good : inkFaint, weight: FontWeight.w600),
              ),
            ],
          ]),
        ),
      ]),
      if (line != null) ...[
        const SizedBox(height: 14),
        _Hook(
          line.good ? line.text : '${line.text} See who fits ›',
          good: line.good,
          onTap: line.good ? null : () => _push(const DesignerSearchScreen()),
        ),
      ] else if (noBrief) ...[
        const SizedBox(height: 14),
        _Hook(
          'Tell us about your home (2 min) to see if ${d.firstName} fits',
          good: false,
          arrow: true,
          onTap: () => Api.selectedLeadId.value == null ? needsProject(context) : openBriefWizard(context),
        ),
      ],
      if (d.page?.quote != null) ...[
        const SizedBox(height: 16),
        Text('“${d.page!.quote}”', style: display(17, weight: FontWeight.w500, style: FontStyle.italic, height: 1.4)),
      ] else if (d.bio?.isNotEmpty ?? false) ...[
        const SizedBox(height: 16),
        Text(d.bio!, style: bodyText(14.5, color: ink)),
      ],
      if (d.checks.isNotEmpty) ...[
        const SizedBox(height: 14),
        InkWell(
          onTap: () => _push(DesignerChecksScreen(designer: d)),
          child: Row(children: [
            Icon(verified.isEmpty ? Icons.hourglass_top_rounded : Icons.verified_outlined,
                size: 17, color: verified.isEmpty ? warn : good),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                verified.isEmpty
                    ? 'Checks in progress'
                    : verified.length > 2
                    ? 'Checked by BeSpoke · ${verified.length} checks'
                    : 'Checked by BeSpoke · ${verified.join(' · ')}',
                style: bodyText(13, color: ink, weight: FontWeight.w600),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 18, color: inkFaint),
          ]),
        ),
      ],
    ]);
  }

  /// Three honest cells: rating or "none yet", self-reported years, homes
  /// with their source.
  Widget _trust(PublicDesigner d) {
    final cells = <(String, String)>[
      d.rating == null
          ? ('No BeSpoke reviews yet', 'New on BeSpoke')
          : ('★ ${d.rating!.toStringAsFixed(1)}', '${d.ratingCount ?? 0} verified reviews'),
      if (d.yearsExperience != null) ('${d.yearsExperience} years', 'self-reported'),
      if (d.homesOnPlatform > 0)
        ('${d.homesOnPlatform}', 'homes on BeSpoke')
      else if (d.sharedHomes > 0)
        ('${d.sharedHomes}', 'homes shared by studio'),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, c) in cells.indexed) ...[
            if (i > 0) const VerticalDivider(width: 20, color: line),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.$1, style: bodyText(14, color: ink, weight: FontWeight.w700, height: 1.25)),
                const SizedBox(height: 2),
                Text(c.$2, style: bodyText(12, color: inkFaint, height: 1.3)),
              ]),
            ),
          ],
        ]),
      ),
    );
  }

  // ---- right for your home? ----

  Widget _fitCard(PublicDesigner d) {
    final p = d.page;
    final timeline = p?.timelineMinDays == null
        ? null
        : p!.timelineMaxDays == null || p.timelineMaxDays == p.timelineMinDays
        ? '${p.timelineMinDays} days'
        : '${p.timelineMinDays}–${p.timelineMaxDays} days';
    final rows = <(String, String)>[
      if (p?.homeTypes.isNotEmpty ?? false) ('Homes', p!.homeTypes.join(' · ')),
      if (p?.serviceAreas.isNotEmpty ?? false) ('Works in', p!.serviceAreas.join(', ')),
      if (d.priceMin != null || d.priceMax != null)
        ('Homes delivered', '${market.range(d.priceMin, d.priceMax)} · ${d.homesOnPlatform} on BeSpoke'),
      if (timeline != null) ('Timeline', timeline),
      if (p?.availableFrom != null) ('Can start', formatMonth(p!.availableFrom)),
      if (p?.languages.isNotEmpty ?? false) ('Speaks', p!.languages.join(', ')),
    ];
    // Styles and services are the designer's specialities (the v6 tags).
    final tags = {...d.styles, ...?p?.services}.toList();
    if (rows.isEmpty && tags.isEmpty) return const SizedBox.shrink();
    return _Section('Right for your home?', children: [
      if (rows.isNotEmpty) _KeyValues(rows),
      if (tags.isNotEmpty) ...[
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final t in tags) FlowPill(t)]),
      ],
    ]);
  }

  // ---- pricing ----

  Widget _pricing(PublicDesigner d) {
    final m = market;
    final fees = d.page?.fees ?? const <DesignerFee>[];
    final cards = m.platformPackages
        ? [
            for (final p in m.packages)
              (
                p.name,
                p.from.isEmpty ? null : 'from ${m.moneyShort(p.from.values.reduce((a, b) => a < b ? a : b))}',
                p.includes,
              ),
          ]
        : [for (final f in fees) (f.name, f.price == null ? f.label : m.moneyShort(f.price!), f.description)];
    if (cards.isEmpty) return const SizedBox.shrink();
    return _Section(m.platformPackages ? 'BeSpoke packages' : '${d.firstName}’s fees', children: [
      if (m.pricingNote != null)
        Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(m.pricingNote!, style: bodyText(13))),
      for (final c in cards)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SectionCard(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(c.$1, style: display(16))),
                if (c.$2 != null) Text(c.$2!, style: bodyText(14, color: ink, weight: FontWeight.w700)),
              ]),
              if (c.$3 != null) ...[const SizedBox(height: 4), Text(c.$3!, style: bodyText(13))],
            ]),
          ),
        ),
      if (m.platformPackages && m.packages.any((p) => p.from.length > 1))
        InkWell(
          onTap: () => _showIncluded(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text('Prices by home type ›', style: bodyText(13.5, color: terraDeep, weight: FontWeight.w600)),
          ),
        ),
      if (m.taxLine.isNotEmpty) Text(m.taxLine, style: bodyText(12, color: inkFaint)),
    ]);
  }

  // ---- homes ----

  Widget _homes(PublicDesigner d) {
    final rooms = {for (final p in d.projects) ...p.rooms}.toList();
    final shown = _room == null ? d.projects : d.projects.where((p) => p.rooms.contains(_room)).toList();
    final photos = d.page?.portfolio.where((p) => p.url.isNotEmpty).toList() ?? const <ShowcasePhoto>[];
    final loose = photos.isNotEmpty ? photos.map((p) => p.url).toList() : d.portfolioUrls;
    return _Section('Recent homes', children: [
      if (d.projects.isEmpty && loose.isEmpty)
        SectionCard(
          tinted: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('No projects shared yet', style: bodyText(14.5, color: ink, weight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('${d.firstName} is adding past work. Until then, ask about it in a free call.', style: bodyText(13.5)),
          ]),
        ),
      if (rooms.length > 1)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(label: const Text('All'), selected: _room == null, onSelected: (_) => setState(() { _room = null; })),
            for (final r in rooms)
              ChoiceChip(label: Text(r), selected: _room == r, onSelected: (_) => setState(() { _room = r; })),
          ]),
        ),
      for (final p in shown) _ProjectCard(p, onTap: () => _push(ShowcaseProjectScreen(project: p, designer: d))),
      if (d.projects.isEmpty && loose.isNotEmpty) ...[
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          children: [
            for (final url in loose)
              Semantics(
                button: true,
                label: 'Portfolio image',
                child: GestureDetector(
                  onTap: () => openImage(context, url),
                  child: ClipRRect(borderRadius: cardRadius, child: netImage(url)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text('Photos shared by the studio. Not checked by BeSpoke.', style: bodyText(12, color: inkFaint)),
      ],
    ]);
  }

  Widget _designs(PublicDesigner d) => d.companySlug == null
      ? const SizedBox.shrink()
      : Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: terraDeep, padding: EdgeInsets.zero),
            onPressed: () => _push(CuratedSpacesScreen(studio: d.companySlug)),
            icon: const Icon(Icons.auto_awesome_outlined, size: 18),
            label: const Text('3D designs from this studio'),
          ),
        );

  // ---- process, reviews, protection, brands ----

  Widget _process() {
    final steps = market.steps;
    if (steps.isEmpty) return const SizedBox.shrink();
    return _Section('How it works', children: [
      for (final (i, s) in steps.indexed) _Numbered(i + 1, s.$1, s.$2),
    ]);
  }

  Widget _reviews(PublicDesigner d) => _Section('What homeowners say', children: [
    if (d.rating == null)
      SectionCard(
        tinted: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('No BeSpoke reviews yet', style: bodyText(14.5, color: ink, weight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(
            'Reviews appear after a BeSpoke project is handed over. Only those homeowners can review.',
            style: bodyText(13.5),
          ),
        ]),
      )
    else
      SectionCard(
        onTap: () => _push(DesignerReviewsScreen(designer: d)),
        child: Row(children: [
          const Icon(Icons.star_rounded, color: warn, size: 22),
          const SizedBox(width: 6),
          Text(d.rating!.toStringAsFixed(1), style: display(20)),
          const SizedBox(width: 10),
          Expanded(child: Text('${d.ratingCount ?? 0} verified reviews', style: bodyText(13.5))),
          Text('See all ›', style: bodyText(13.5, color: terraDeep, weight: FontWeight.w600)),
        ]),
      ),
    if (d.google != null) ...[const SizedBox(height: 10), GoogleRatingLine(d.google!)],
  ]);

  Widget _protection() {
    final rows = market.protection;
    if (rows.isEmpty) return const SizedBox.shrink();
    return _Section('How you’re protected', children: [
      for (final r in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.$1, style: bodyText(14, color: ink, weight: FontWeight.w600)),
            Text(r.$2, style: bodyText(13.5)),
          ]),
        ),
    ]);
  }

  Widget _brands(PublicDesigner d) {
    final brands = d.page?.brands ?? const <String>[];
    return _Section(brands.isEmpty ? 'Materials and brands' : 'Brands ${d.firstName} trusts', children: [
      for (final b in brands)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(b, style: bodyText(14, color: ink, weight: FontWeight.w600)),
            if (d.page?.brandNotes[b] case final note?)
              Text('“$note”', style: bodyText(13.5, style: FontStyle.italic)),
          ]),
        ),
      InkWell(
        onTap: () => _push(const KnowledgeCentreScreen()),
        child: Text('Preferred brands · Knowledge Centre ›',
            style: bodyText(13.5, color: terraDeep, weight: FontWeight.w600)),
      ),
    ]);
  }

  // ---- bottom bar ----

  /// One action, chosen by where this customer and this designer stand.
  Widget? _bar(PublicDesigner d) {
    if (!_shortlistLoaded) return null;
    final list = _shortlist;
    if (Api.selectedLeadId.value == null) {
      return FlowBar(
        note: 'A 2-minute brief tells the designer what you need.',
        child: PrimaryButton(label: 'Start 2-min brief', onPressed: () => needsProject(context)),
      );
    }
    // Server without the shortlist flow: today's direct Connect.
    if (list == null) {
      return FlowBar(
        child: PrimaryButton(
          label: 'Connect with ${d.firstName}',
          onPressed: () => connectWithDesigner(context, d),
        ),
      );
    }
    if (list.decided) {
      final mine = list.assignedDesignerId == d.id ||
          (list.assignedStudioSlug != null && list.assignedStudioSlug == d.companySlug);
      // With another studio: no action — a project has one studio.
      if (!mine) return null;
      return FlowBar(
        child: PrimaryButton(
          label: 'Message your designer',
          icon: Icons.chat_bubble_outline_rounded,
          onPressed: () => _push(const ChatScreen()),
        ),
      );
    }
    final booking = list.of(d.id)?.consultation;
    if (booking != null && (booking.active || booking.done)) {
      return FlowBar(
        note: booking.requested ? 'Waiting for ${d.firstName} to confirm' : null,
        child: PrimaryButton(
          label: booking.done ? 'See ${d.firstName}’s summary' : 'View your booking',
          onPressed: () => _push(BookingStatusScreen(consultation: booking)),
        ),
      );
    }
    if (d.page?.acceptingProjects == false) {
      return FlowBar(
        note: '${d.firstName} is fully booked right now.',
        child: PrimaryButton(label: 'See other designers', onPressed: () => _push(const DesignerSearchScreen())),
      );
    }
    final format = market.formats.firstOrNull;
    return FlowBar(
      note: format == null ? null : 'Free · ${format.minutes} minutes · up to 3 designers',
      child: PrimaryButton(
        label: format == null ? 'Book a consultation' : 'Book a ${format.label.toLowerCase()}',
        onPressed: () => _push(BookConsultationScreen(designer: d)),
      ),
    );
  }
}

/// Package prices for every home type (the "what's included" sheet).
void _showIncluded(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) {
    final m = market;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('What’s included, by home type', style: display(19)),
          const SizedBox(height: 14),
          for (final p in m.packages) ...[
            Text(p.name, style: display(16)),
            if (p.includes != null) Text(p.includes!, style: bodyText(13.5)),
            const SizedBox(height: 6),
            _KeyValues([for (final e in p.from.entries) (e.key, 'from ${m.moneyShort(e.value)}')]),
            const SizedBox(height: 14),
          ],
          if (m.taxLine.isNotEmpty) Text(m.taxLine, style: bodyText(12, color: inkFaint)),
        ]),
      ),
    );
  },
);

class _HeartButton extends StatelessWidget {
  final bool saved;
  final bool overImage;
  final VoidCallback? onPressed;
  const _HeartButton({required this.saved, required this.overImage, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final button = IconButton(
      tooltip: saved ? 'Remove from shortlist' : 'Save to shortlist',
      icon: Icon(saved ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: saved ? terra : ink, size: 20),
      onPressed: onPressed,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: overImage ? Material(color: bg.withValues(alpha: 0.92), shape: const CircleBorder(), child: button) : button,
    );
  }
}

class _Hook extends StatelessWidget {
  final String text;
  final bool good;
  final bool arrow;
  final VoidCallback? onTap;
  const _Hook(this.text, {required this.good, this.arrow = false, this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: good ? goodSoft : surfaceTint, borderRadius: cardRadius),
      child: Row(children: [
        Icon(
          arrow ? Icons.arrow_forward_rounded : good ? Icons.check_circle_outline_rounded : Icons.info_outline_rounded,
          size: 17,
          color: good ? const Color(0xFF3F6C51) : inkMuted,
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: bodyText(13.5, color: ink, weight: FontWeight.w600))),
      ]),
    ),
  );
}

class _RetryBanner extends StatelessWidget {
  final String text;
  final VoidCallback onRetry;
  const _RetryBanner(this.text, {required this.onRetry});

  @override
  Widget build(BuildContext context) => SectionCard(
    background: warnSoft,
    padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
    child: Row(children: [
      Expanded(child: Text(text, style: bodyText(13.5, color: ink))),
      TextButton(onPressed: onRetry, child: const Text('Retry')),
    ]),
  );
}

class _Section extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Section(this.title, {required this.children});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: display(19)),
      const SizedBox(height: 12),
      ...children,
    ]),
  );
}

/// Label/value rows with hairlines between them.
class _KeyValues extends StatelessWidget {
  final List<(String, String)> rows;
  const _KeyValues(this.rows);

  @override
  Widget build(BuildContext context) => Column(children: [
    for (final (i, r) in rows.indexed)
      Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(border: i == 0 ? null : const Border(top: hairline)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 112, child: Text(r.$1, style: bodyText(13))),
          Expanded(child: Text(r.$2, style: bodyText(13.5, color: ink, weight: FontWeight.w600))),
        ]),
      ),
  ]);
}

class _Numbered extends StatelessWidget {
  final int number;
  final String title;
  final String body;
  const _Numbered(this.number, this.title, this.body);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      CircleAvatar(
        radius: 12,
        backgroundColor: surfaceTint,
        child: Text('$number', style: bodyText(12, color: terraDeep, weight: FontWeight.w700, height: 1)),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: bodyText(14, color: ink, weight: FontWeight.w600)),
          if (body.isNotEmpty) Text(body, style: bodyText(13.5)),
        ]),
      ),
    ]),
  );
}

class _ProjectCard extends StatelessWidget {
  final ShowcaseProject p;
  final VoidCallback onTap;
  const _ProjectCard(this.p, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cost = market.range(p.costMin, p.costMax);
    final meta = [
      p.homeType,
      if (cost.isNotEmpty) cost,
      if (p.durationDays != null) '${p.durationDays} days',
      p.society ?? p.locality,
    ].whereType<String>().join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: InkWell(
        onTap: onTap,
        borderRadius: cardRadius,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: cardRadius,
            child: AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(fit: StackFit.expand, children: [
                netImage(p.cover),
                if (!p.onPlatform) const Positioned(left: 10, top: 10, child: PhotoLabel('Shared by studio')),
                if (p.photos.map((x) => x.film).nonNulls.firstOrNull case final film?)
                  Positioned(
                    left: 10,
                    bottom: 10,
                    child: PhotoLabel(film.badge.isEmpty ? '▶ Film' : '▶ ${film.badge}'),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          Text(p.title, style: display(16)),
          if (meta.isNotEmpty) Text(meta, style: bodyText(13)),
        ]),
      ),
    );
  }
}

// ---- checks -------------------------------------------------------------------

/// "Checks on {designer}": what BeSpoke has verified, and — kept apart —
/// what the studio has only declared so far.
class DesignerChecksScreen extends StatelessWidget {
  final PublicDesigner designer;
  const DesignerChecksScreen({super.key, required this.designer});

  @override
  Widget build(BuildContext context) {
    final done = designer.checks.where((c) => c.verified).toList();
    final pending = designer.checks.where((c) => !c.verified).toList();
    Widget row(DesignerCheck c) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SectionCard(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.label, style: bodyText(14, color: ink, weight: FontWeight.w600)),
              if (c.detail != null && !c.detail!.toLowerCase().contains(c.pendingLabel.toLowerCase()))
                Text(c.detail!, style: bodyText(13)),
            ]),
          ),
          c.verified ? const FlowPill.good('✓ Checked') : FlowPill.warn(c.pendingLabel),
        ]),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Checked by BeSpoke')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
        Text('Checks on ${designer.firstName}', style: display(24)),
        const SizedBox(height: 6),
        Text(
          [
            '${done.length} ${done.length == 1 ? 'check' : 'checks'} done',
            if (pending.isNotEmpty) '${pending.length} not checked yet',
          ].join(' · '),
          style: bodyText(13.5),
        ),
        const SizedBox(height: 18),
        for (final c in done) row(c),
        if (pending.isNotEmpty) ...[
          const SizedBox(height: 10),
          const MicroLabel('Declared by the studio, not checked yet'),
          const SizedBox(height: 10),
          for (final c in pending) row(c),
        ],
        if (market.legalLine != null) ...[
          const SizedBox(height: 10),
          Text(market.legalLine!, style: bodyText(12, color: inkFaint)),
        ],
      ]),
    );
  }
}

// ---- reviews ------------------------------------------------------------------

class DesignerReviewsScreen extends StatefulWidget {
  final PublicDesigner designer;
  final Future<List<PublicReview>> Function(int id)? load;
  const DesignerReviewsScreen({super.key, required this.designer, this.load});

  @override
  State<DesignerReviewsScreen> createState() => _DesignerReviewsScreenState();
}

class _DesignerReviewsScreenState extends State<DesignerReviewsScreen> {
  late Future<List<PublicReview>> _future = _load();
  Future<List<PublicReview>> _load() => (widget.load ?? Api.designerReviews)(widget.designer.id);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Reviews of ${widget.designer.firstName}')),
    body: FutureBuilder<List<PublicReview>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const LoadingView();
        if (snap.hasError) {
          return ErrorView(userMessage(snap.error), onRetry: () => setState(() { _future = _load(); }));
        }
        final list = snap.data!;
        return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
          if (list.isEmpty)
            const EmptyState(
              icon: Icons.rate_review_outlined,
              title: 'No BeSpoke reviews yet',
              message: 'Reviews appear after a BeSpoke project is handed over.',
            ),
          for (final r in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SectionCard(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Semantics(
                    label: '${r.stars} out of 5 stars',
                    child: ExcludeSemantics(
                      child: Row(children: [
                        for (var i = 0; i < 5; i++)
                          Icon(Icons.star_rounded, size: 17, color: i < r.stars ? warn : line),
                      ]),
                    ),
                  ),
                  if (r.comment != null) ...[
                    const SizedBox(height: 6),
                    Text(r.comment!, style: bodyText(14, color: ink)),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    ['✓ Verified', r.author, r.homeType, r.city, formatDate(r.at)]
                        .whereType<String>()
                        .where((s) => s.isNotEmpty)
                        .join(' · '),
                    style: bodyText(12, color: inkFaint),
                  ),
                ]),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'Only homeowners with a finished BeSpoke project can leave a review, and only with their consent to publish.',
            style: bodyText(12, color: inkFaint),
          ),
          if (widget.designer.google != null) ...[
            const SizedBox(height: 18),
            GoogleRatingLine(widget.designer.google!),
          ],
        ]);
      },
    ),
  );
}
