import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'brief_wizard_screen.dart';
import 'discover_screens.dart';
import 'designer_search_screen.dart';
import 'explore_screen.dart';
import 'live_connect.dart';
import 'projects_screen.dart';
import 'shortlist_screen.dart';
import 'workspace_screen.dart' show FadeSlideIn;

/// Orders tab — the Stitch "Explore" page: brief CTA, quick browse, rooms,
/// verified designers, methodology and consultation.

/// Browsing city, shared with the app-bar chip. Separate from project city.
final exploreCity = ValueNotifier<String?>(null);
final exploreCities = ValueNotifier<List<String>>(const []);

const _tint = Color(0xFFF8EFEC);
const _chip = Color(0xFFF1E7E3);

Future<void> pickExploreCity(BuildContext context) async {
  final picked = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          Text('Browse by city', style: display(22)),
          const SizedBox(height: 8),
          for (final city in ['', ...exploreCities.value])
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(city.isEmpty ? 'All cities' : city),
              trailing: (exploreCity.value ?? '') == city
                  ? const Icon(Icons.check_rounded, color: terraDeep)
                  : null,
              onTap: () => Navigator.pop(c, city),
            ),
        ],
      ),
    ),
  );
  if (picked != null) exploreCity.value = picked.isEmpty ? null : picked;
}

/// App-bar city chip ("Bengaluru, KA" in the design).
class CityChip extends StatelessWidget {
  final bool compact;
  const CityChip({super.key, this.compact = false});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String?>(
    valueListenable: exploreCity,
    builder: (context, city, _) => Material(
      color: compact ? surface : _tint,
      shape: compact
          ? const StadiumBorder(side: BorderSide(color: line))
          : const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(4))),
      child: InkWell(
        customBorder: compact ? const StadiumBorder() : null,
        onTap: () => pickExploreCity(context),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12, vertical: compact ? 6 : 9),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.location_on_outlined, size: compact ? 14 : 16, color: terraDeep),
            const SizedBox(width: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 110),
              child: Text(city ?? 'All cities',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: bodyText(compact ? 12.5 : 13.5, color: ink, weight: FontWeight.w600)),
            ),
            const SizedBox(width: 2),
            const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: inkMuted),
          ]),
        ),
      ),
    ),
  );
}

class OrdersTab extends StatefulWidget {
  /// Only drives the Live badge (`online`).
  final Future<List<PublicDesigner>> Function()? loadDesigners;
  final Future<List<PublicStudio>> Function()? loadStudios;
  final Future<Journey> Function()? loadJourney;
  final Future<List<ShopRoom>> Function()? loadRooms;
  const OrdersTab({super.key, this.loadDesigners, this.loadStudios, this.loadJourney, this.loadRooms});
  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab> {
  late Future<List<PublicDesigner>> _designers = (widget.loadDesigners ?? Api.publicDesigners)();
  late Future<List<PublicStudio>> _studios = _load();
  late Future<List<ShopRoom>> _rooms = _loadRooms();
  Future<List<ShopRoom>> _loadRooms() => (widget.loadRooms ?? Api.shopRooms)();

  /// Null without a project: Methodology then shows the static steps.
  late Future<Journey>? _journey = _loadJourney();

  Future<Journey>? _loadJourney() => widget.loadJourney?.call() ??
      (Api.selectedLeadId.value == null ? null : Api.journey());
  String? _style;

  /// Null without a project, or on a server that predates the shortlist.
  late Future<Shortlist?> _shortlist = _loadShortlist();
  Future<Shortlist?> _loadShortlist() => Api.shortlist().catchError((_) => null);

  Future<List<PublicStudio>> _load() async {
    final list = (await (widget.loadStudios ?? Api.publicStudios)())
        .where((s) => s.type == null || s.type == 'DESIGN')
        .toList();
    final cities = {for (final st in list) ...st.cities}.toList()..sort();
    exploreCities.value = cities;
    if (exploreCity.value == null && Api.isSignedIn) {
      try {
        final mine = (await Api.me()).city;
        if (cities.contains(mine)) exploreCity.value = mine;
      } catch (_) {}
    }
    return list;
  }

  @override
  void initState() {
    super.initState();
    exploreCity.addListener(_cityChanged);
    briefVersion.addListener(_briefSaved);
  }

  @override
  void dispose() {
    exploreCity.removeListener(_cityChanged);
    briefVersion.removeListener(_briefSaved);
    super.dispose();
  }

  void _briefSaved() {
    if (mounted) setState(() { _journey = _loadJourney(); _shortlist = _loadShortlist(); });
  }

  void _cityChanged() {
    if (mounted) setState(() { _style = null; });
  }

  void _push(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  void _shop({String? store, String? category, String? sub, String? room}) => _push(Scaffold(
    appBar: AppBar(title: Text(store ?? 'Home Center')),
    body: ExploreScreen(
      shopCategory: store,
      initialCategory: category,
      initialSubCategory: sub,
      room: room,
      city: exploreCity.value,
    ),
  ));

  /// With a project, ring a live designer (contract §1: signed-in customers
  /// skip the enquiry form); without one, book the free consultation.
  void _consult() => Api.selectedLeadId.value != null
      ? ringDesigners(context)
      : _push(const ConsultationScreen());

  @override
  Widget build(BuildContext context) {
    var i = 0;
    Widget enter(Widget c) => FadeSlideIn(index: i++, child: c);
    return RefreshIndicator(
      color: terraDeep,
      onRefresh: () async {
        final f = _load();
        setState(() {
          _studios = f;
          _rooms = _loadRooms();
          _journey = _loadJourney();
          _designers = (widget.loadDesigners ?? Api.publicDesigners)();
        });
        try {
          await f;
        } catch (_) {}
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          enter(_hero()),
          enter(_stats()),
          enter(_findDesigner()),
          enter(_quickBrowse()),
          enter(_spaces()),
          enter(_verifiedDesigners()),
          enter(_methodology()),
          enter(_consultation()),
        ],
      ),
    );
  }

  // ---- hero ----

  Widget _hero() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: const BoxDecoration(color: _chip, borderRadius: pillRadius),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.verified, size: 14, color: terraDeep),
            const SizedBox(width: 6),
            Text('CURATED ARCHITECTURAL NETWORK', style: microStyle(color: ink).copyWith(fontSize: 10.5, letterSpacing: 0.6)),
          ]),
        ),
        const SizedBox(height: 14),
        // Once the brief is in, the tile turns into "talk to a designer".
        FutureBuilder<Journey>(
          future: _journey,
          builder: (context, snap) => snap.data?.hasForm ?? false
              ? _HeroTile(
                  icon: Icons.task_alt_rounded,
                  title: 'Your brief is in',
                  body: "We're matching you with a designer. Talk to one live now.",
                  onTap: _consult,
                  done: true,
                )
              : _HeroTile(
                  icon: Icons.edit_note_rounded,
                  title: 'Start your 2-min project brief',
                  body: "We'll match you with a verified designer near you.",
                  onTap: () => openBriefWizard(context),
                ),
        ),
      ],
    ),
  );

  Widget _stats() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
    // Captions wrap differently; keep the three tiles the same height.
    child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (icon, value, label) in const [
        (Icons.timer_outlined, '2 Min', 'Quick Brief'),
        (Icons.badge_outlined, '1:1 Designer', 'Dedicated Designer'),
        (Icons.local_shipping_outlined, '100% On Time', 'Delivery'),
      ]) ...[
        if (value != '2 Min') const SizedBox(width: 6),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
            color: _tint,
            child: Column(children: [
              ExcludeSemantics(child: Icon(icon, size: 20, color: terraDeep)),
              const SizedBox(height: 8),
              Text(value, textAlign: TextAlign.center, style: bodyText(12.5, color: ink, weight: FontWeight.w700, letterSpacing: 0.4)),
              Text(label, textAlign: TextAlign.center, style: bodyText(11, color: inkMuted, weight: FontWeight.w500, letterSpacing: 0.3)),
            ]),
          ),
        ),
      ],
    ])),
  );

  // ---- find a designer ----

  /// Entry to the compare-then-choose flow; shows the shortlist once it has
  /// someone on it.
  Widget _findDesigner() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
    child: FutureBuilder<Shortlist?>(
      future: _shortlist,
      builder: (context, snap) {
        final list = snap.data;
        final decided = list?.decided ?? false;
        final count = list?.entries.length ?? 0;
        return SectionCard(
          tinted: true,
          padding: const EdgeInsets.all(16),
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(
                builder: (_) => decided || count > 0 ? const ShortlistScreen() : const DesignerSearchScreen(),
              ))
              .then((_) => _briefSaved()),
          child: Row(children: [
            Icon(count > 0 ? Icons.favorite_rounded : Icons.person_search_outlined, color: terraDeep),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  decided
                      ? 'Your designer'
                      : count > 0
                      ? 'Your shortlist · $count of ${list!.max}'
                      : 'Find your designer',
                  style: display(17),
                ),
                Text(
                  decided
                      ? 'See what happens next'
                      : count > 0
                      ? list!.entries.map((e) => '${e.designer.firstName}: ${shortlistStatusLabel(e.status)}').join(' · ')
                      : 'Talk to up to 3 designers free, then choose',
                  style: bodyText(13),
                ),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: inkFaint),
          ]),
        );
      },
    ),
  );

  // ---- quick browse ----

  Widget _quickBrowse() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 32, 20, 0),
    child: Column(children: [
      Row(children: [
        const Icon(Icons.explore_outlined, size: 16, color: terraDeep),
        const SizedBox(width: 6),
        Expanded(child: Text('QUICK BROWSE', style: microStyle(color: terraDeep))),
        Text('Curated Directory', style: bodyText(12, color: ink, weight: FontWeight.w500)),
      ]),
      const SizedBox(height: 14),
      FutureBuilder<List<PublicDesigner>>(
        future: _designers,
        builder: (context, snap) {
          final live = snap.data?.any((d) => d.online) ?? false;
          return _grid([
            _BrowseCard(Icons.design_services_outlined, 'Live Designers', 'Talk to one now',
                () => _push(const LiveDesignersScreen()), live: live),
            _BrowseCard(Icons.kitchen_outlined, 'Modular', 'Wardrobes & Kitchen', () => _shop(store: 'Modular')),
            _BrowseCard(Icons.palette_outlined, 'Material Library', 'Stone, Wood & Brass',
                () => _push(const MaterialLibraryScreen())),
            _BrowseCard(Icons.chair_outlined, 'Home Center', 'Lights, Rugs & Decor', () => _shop()),
          ]);
        },
      ),
    ]),
  );

  Widget _grid(List<Widget> cards) => Column(children: [
    for (var r = 0; r < cards.length; r += 2)
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: cards[r]),
            const SizedBox(width: 10),
            Expanded(child: cards[r + 1]),
          ]),
        ),
      ),
  ]);

  // ---- spaces ----

  /// Over-line and copy per room; title, photo and counts come from
  /// /api/shop/rooms.
  static const _roomCopy = {
    'LIVING_ROOM': ('SPATIAL SHOWCASE', 'Where your home greets the world. Calibrated proportions and handcrafted materiality.'),
    'KITCHEN': ('FUNCTION & FORM', 'Modular, hardworking, beautiful. Ergonomics optimized for Indian culinary rituals.'),
    'BEDROOM': ('SANCTUARY', 'Rest, designed deliberately. Layered textures, quiet acoustics, and ambient restfulness.'),
    'BATHROOM': ('RITUAL', 'Stone, light and water. Calm surfaces that age gracefully.'),
    'STUDY': ('FOCUS', 'A room that works as hard as you do, and still feels like home.'),
    'TERRACE': ('OPEN AIR', 'The outdoors, made yours. Biophilic greens, weather-resistant wood, and jali accents.'),
  };

  Widget _spaces() => Padding(
    padding: const EdgeInsets.only(top: 30),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('SPACES WE CURATE', style: microStyle(color: terraDeep)),
              const SizedBox(height: 6),
              Text.rich(TextSpan(children: [
                TextSpan(text: 'Every room, ', style: display(24)),
                TextSpan(text: 'considered.', style: display(24, color: terraDeep, weight: FontWeight.w500, style: FontStyle.italic)),
              ])),
            ]),
          ),
          TextButton(
            onPressed: () => _shop(),
            style: TextButton.styleFrom(foregroundColor: terraDeep, padding: EdgeInsets.zero),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text('View all', style: bodyText(13.5, color: terraDeep, weight: FontWeight.w600)),
              const Icon(Icons.chevron_right_rounded, size: 18),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 14),
      FutureBuilder<List<ShopRoom>>(
        future: _rooms,
        builder: (context, snap) {
          final rooms = snap.data;
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ErrorView(userMessage(snap.error), onRetry: () => setState(() { _rooms = _loadRooms(); })),
            );
          }
          return SizedBox(
            // 170 image + text block that grows with the text scale.
            height: 170 + MediaQuery.textScalerOf(context).scale(130),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: rooms?.length ?? 3,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, k) => SizedBox(
                width: 250,
                child: rooms == null ? const ColoredBox(color: _tint) : _RoomCard(rooms[k], onTap: () => _shop(room: rooms[k].roomType)),
              ),
            ),
          );
        },
      ),
    ]),
  );

  // ---- verified designers ----

  Widget _verifiedDesigners() => Container(
    margin: const EdgeInsets.only(top: 30),
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
    decoration: const BoxDecoration(border: Border(top: hairline)),
    child: ValueListenableBuilder<String?>(
      valueListenable: exploreCity,
      builder: (context, city, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.verified_outlined, size: 14, color: terraDeep),
          const SizedBox(width: 5),
          // Per-studio accreditations show on each card; no blanket claim here.
          Expanded(child: Text('VERIFIED BY BESPOKE', style: microStyle(color: terraDeep))),
          const CityChip(compact: true),
        ]),
        const SizedBox(height: 8),
        Text.rich(TextSpan(children: [
          TextSpan(text: city == null ? 'Verified Designers' : 'Verified Designers in ', style: display(24, height: 1.25)),
          if (city != null)
            TextSpan(text: city, style: display(24, color: terraDeep, weight: FontWeight.w500, style: FontStyle.italic, height: 1.25)),
        ])),
        const SizedBox(height: 6),
        Text(
          'Handpicked principal architects and interior studios with verified site executions and escrow compliance.',
          style: bodyText(14, color: inkMuted),
        ),
        const SizedBox(height: 14),
        FutureBuilder<List<PublicStudio>>(
          future: _studios,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(padding: EdgeInsets.all(24), child: LoadingView());
            }
            if (snap.hasError) {
              return ErrorView("Couldn't load studios", onRetry: () => setState(() { _studios = _load(); }));
            }
            final inCity = snap.data!.where((st) => city == null || st.cities.contains(city)).toList();
            final styles = {for (final st in inCity) ...st.styles}.toList()..sort();
            final shown = _style == null ? inCity : inCity.where((st) => st.styles.contains(_style)).toList();
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  _StyleChip('All (${inCity.length})', _style == null, () => setState(() { _style = null; })),
                  for (final s in styles) _StyleChip(s, _style == s, () => setState(() { _style = s; })),
                ]),
              ),
              const SizedBox(height: 14),
              if (shown.isEmpty)
                const EmptyState(
                  icon: Icons.person_search_outlined,
                  title: 'No studios here yet',
                  message: 'Try another city or style.',
                ),
              AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 250),
                child: Column(
                  key: ValueKey('$city|$_style'),
                  children: [
                    for (var k = 0; k < shown.length; k++)
                      _StudioCard(shown[k], index: k, onOpen: () => _push(StudioScreen(studio: shown[k]))),
                  ],
                ),
              ),
            ]);
          },
        ),
      ]),
    ),
  );

  // ---- methodology ----

  Widget _methodology() => Container(
    margin: const EdgeInsets.only(top: 24),
    color: _tint,
    padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('METHODOLOGY', style: microStyle(color: terraDeep)),
      const SizedBox(height: 6),
      Text.rich(TextSpan(children: [
        TextSpan(text: 'From brief to ', style: display(24, height: 1.25)),
        TextSpan(text: 'the right designer.', style: display(24, color: terraDeep, weight: FontWeight.w500, style: FontStyle.italic, height: 1.25)),
      ])),
      const SizedBox(height: 6),
      Text('A transparent architectural journey with zero middlemen or lost WhatsApp threads.', style: bodyText(14, color: inkMuted)),
      const SizedBox(height: 18),
      FutureBuilder<Journey>(
        future: _journey,
        builder: (context, snap) {
          // Real journey once loaded; the static steps otherwise (no project,
          // still loading, or failed) so the section never sits empty.
          if (snap.hasData) return JourneyStepsView(journey: snap.data!);
          return Column(children: [
            for (final (i, title, body) in const [
              (1, 'Drop your requirement', 'Tell us about your floor plan, preferences, and timeline in 120 seconds through our structured intake.'),
              (2, 'Scope & style scoring', 'Our algorithmic studio match pairs your architectural taste and square footage with vetted capacity.'),
              (3, 'Dedicated designer assigned', 'No sales reps or call centers. Your lead designer visits the site and stays through final snag checks.'),
              (4, 'Execution with line-item pricing', 'Every screw, finish coat, and carpenter labor rate is itemized upfront with milestone release escrow.'),
            ])
              MethodStep(number: i, title: title, body: body, state: i == 1 ? JourneyMark.current : JourneyMark.future),
          ]);
        },
      ),
    ]),
  );

  // ---- consultation ----

  Widget _consultation() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
    child: Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(color: ink, borderRadius: BorderRadius.all(Radius.circular(4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.headset_mic_outlined, size: 15, color: sand),
          const SizedBox(width: 6),
          Text('ZERO PRESSURE GUIDANCE', style: microStyle(color: sand)),
        ]),
        const SizedBox(height: 12),
        Text('Need guidance first? Book a free 20-min consultation call.', style: display(19, color: Colors.white, height: 1.3)),
        const SizedBox(height: 8),
        Text(
          'Speak directly with a principal architect to discuss feasibility, ballpark budgets, and site nuances before deciding.',
          style: bodyText(13.5, color: Colors.white70),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              backgroundColor: sand,
              foregroundColor: ink,
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(2))),
            ),
            onPressed: _consult,
            icon: const Icon(Icons.calendar_month_outlined, size: 18),
            label: Text('Schedule Free Consultation',
                textAlign: TextAlign.center, style: bodyText(15, color: ink, weight: FontWeight.w600, height: 1.2)),
          ),
        ),
      ]),
    ),
  );
}

class _BrowseCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool live;
  const _BrowseCard(this.icon, this.title, this.subtitle, this.onTap, {this.live = false});

  @override
  Widget build(BuildContext context) => Material(
    color: _tint,
    shape: const RoundedRectangleBorder(borderRadius: cardRadius, side: hairline),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(color: surface, borderRadius: BorderRadius.all(Radius.circular(4))),
              child: Icon(icon, size: 22, color: terraDeep),
            ),
            const Spacer(),
            if (live)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: const BoxDecoration(color: Color(0xFFE3EADF), borderRadius: pillRadius),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const _PulseDot(),
                  const SizedBox(width: 4),
                  Text('Live', style: bodyText(11.5, color: ink, weight: FontWeight.w600)),
                ]),
              ),
          ]),
          const SizedBox(height: 14),
          Text(title, style: display(16)),
          const SizedBox(height: 2),
          Text(subtitle, style: bodyText(12.5, color: inkMuted)),
        ]),
      ),
    ),
  );
}

/// Breathing dot on the Live badge; static under reduced motion.
class _PulseDot extends StatefulWidget {
  const _PulseDot();
  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
      _c.value = 1;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: 0.35, end: 1.0).animate(_c),
    child: Container(width: 6, height: 6, decoration: const BoxDecoration(color: terraDeep, shape: BoxShape.circle)),
  );
}

class _StyleChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _StyleChip(this.label, this.selected, this.onTap);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? terraDeep : _chip,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(label, style: bodyText(14, color: selected ? Colors.white : ink, weight: selected ? FontWeight.w600 : FontWeight.w400)),
          ),
        ),
      ),
    ),
  );
}

const _markColors = [(terraDeep, Colors.white), (ink, Colors.white), (Color(0xFFF6DDBE), terraDeep)];

class _StudioCard extends StatelessWidget {
  final PublicStudio st;
  final int index;
  final VoidCallback onOpen;
  const _StudioCard(this.st, {required this.index, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final (markBg, markFg) = _markColors[index % _markColors.length];
    final years = st.yearsExperience;
    final lead = st.leadName == null
        ? (years == null ? '' : '$years yrs experience')
        : [
            st.leadName,
            [st.leadTitle, if (years != null) '($years yrs)'].whereType<String>().join(' '),
          ].whereType<String>().where((s) => s.isNotEmpty).join(' • ');
    final photos = st.portfolioUrls.take(2).toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: _tint, border: Border.all(color: line), borderRadius: cardRadius),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: markBg, borderRadius: cardRadius),
            child: Text(InitialsAvatar.initialsOf(st.name), style: display(18, color: markFg)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(st.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(17))),
                const SizedBox(width: 4),
                const Icon(Icons.verified_outlined, size: 14, color: terraDeep),
              ]),
              if (lead.isNotEmpty) Text(lead, style: bodyText(13, color: inkMuted)),
              const SizedBox(height: 2),
              StudioRating(st.rating, st.ratingCount),
              Accreditation(st.accreditation),
            ]),
          ),
        ]),
        if ((st.tagline ?? st.about)?.isNotEmpty ?? false) ...[
          const SizedBox(height: 8),
          Text((st.tagline ?? st.about)!, maxLines: 2, overflow: TextOverflow.ellipsis, style: bodyText(13.5, color: ink)),
        ],
        if (photos.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 96,
            child: Row(children: [
              for (var p = 0; p < photos.length; p++) ...[
                if (p > 0) const SizedBox(width: 6),
                Expanded(
                  child: GestureDetector(
                    onTap: () => openImage(context, photos[p]),
                    child: Stack(fit: StackFit.expand, children: [
                      netImage(photos[p]),
                      if (st.portfolioSections[photos[p]] != null)
                        Positioned(left: 8, bottom: 8, child: PhotoLabel(st.portfolioSections[photos[p]]!)),
                    ]),
                  ),
                ),
              ],
            ]),
          ),
        ],
        const Divider(height: 22, color: line),
        Row(children: [
          Expanded(
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              for (final s in st.styles.take(2))
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  color: _chip,
                  child: Text(s, style: bodyText(12, color: inkMuted)),
                ),
            ]),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: terraDeep,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(0, 40),
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(2))),
            ),
            onPressed: onOpen,
            child: Text('View Portfolio', style: bodyText(14, color: Colors.white, weight: FontWeight.w600)),
          ),
        ]),
      ]),
    );
  }
}

class _RoomCard extends StatelessWidget {
  final ShopRoom room;
  final VoidCallback onTap;
  const _RoomCard(this.room, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (over, desc) = _OrdersTabState._roomCopy[room.roomType] ?? ('SHOP THE ROOM', null);
    final homes = room.projectCount;
    return Material(
      color: _tint,
      clipBehavior: Clip.antiAlias,
      borderRadius: const BorderRadius.all(Radius.circular(2)),
      child: InkWell(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: 170,
            child: Stack(fit: StackFit.expand, children: [
              room.imageUrl == null
                  ? const ColoredBox(color: surfaceTint, child: Icon(Icons.chair_outlined, size: 34, color: terra))
                  : netImage(room.imageUrl),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment(0, -0.3),
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Color(0xD9000000)],
                  ),
                ),
              ),
              Positioned(
                left: 14,
                bottom: 12,
                right: 14,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(over, style: microStyle(color: const Color(0xFFE2A77F)).copyWith(fontSize: 10)),
                  Text(room.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(20, color: Colors.white)),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                [
                  '${groupIndian(room.productCount)} pieces',
                  if (homes > 0) '$homes ${homes == 1 ? 'home' : 'homes'} in progress',
                ].join(' · '),
                style: bodyText(12, color: terraDeep, weight: FontWeight.w600),
              ),
              if (desc != null) ...[
                const SizedBox(height: 4),
                Text(desc, maxLines: 3, overflow: TextOverflow.ellipsis, style: bodyText(13, color: inkMuted)),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Home's lead tile: one tappable row instead of a headline block.
class _HeroTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final VoidCallback onTap;
  final bool done;
  const _HeroTile({required this.icon, required this.title, required this.body, required this.onTap, this.done = false});

  @override
  Widget build(BuildContext context) {
    final fg = done ? ink : Colors.white;
    final muted = done ? inkMuted : Colors.white.withValues(alpha: 0.85);
    return Material(
      color: done ? _tint : terraDeep,
      borderRadius: const BorderRadius.all(Radius.circular(4)),
      child: InkWell(
        borderRadius: const BorderRadius.all(Radius.circular(4)),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          child: Row(children: [
            Icon(icon, size: 26, color: done ? good : Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: display(18, color: fg, height: 1.2)),
                const SizedBox(height: 2),
                Text(body, style: bodyText(13, color: muted, height: 1.3)),
              ]),
            ),
            const SizedBox(width: 8),
            Icon(Icons.arrow_forward_rounded, size: 20, color: done ? terraDeep : Colors.white),
          ]),
        ),
      ),
    );
  }
}
