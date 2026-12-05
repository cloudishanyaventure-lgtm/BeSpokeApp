import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/native.dart';
import '../widgets/widgets.dart';
import 'brief_wizard_screen.dart';
import 'curated_screens.dart';
import 'designer_profile_screen.dart';
import 'workspace_screen.dart' show FadeSlideIn;

/// Back button on a cream disc so it stays legible over cover photos.
class ScrimBackButton extends StatelessWidget {
  const ScrimBackButton({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(8),
    child: Material(
      color: bg.withValues(alpha: 0.92),
      shape: const CircleBorder(),
      child: const BackButton(color: ink),
    ),
  );
}

/// Fetches a studio by slug and opens its page; errors become a snackbar.
/// A second tap while the first fetch is in flight is ignored.
Future<void> openStudio(BuildContext context, String slug) async {
  if (_openingStudio) return;
  _openingStudio = true;
  final nav = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    final studio = await Api.publicStudio(slug);
    await nav.push(MaterialPageRoute(builder: (_) => StudioScreen(studio: studio)));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(userMessage(e))));
  } finally {
    _openingStudio = false;
  }
}

bool _openingStudio = false;

/// Share (OS sheet); on a cream disc when it sits over a cover photo.
class ShareButton extends StatelessWidget {
  final String text;
  final bool overImage;
  const ShareButton(this.text, {super.key, this.overImage = false});

  @override
  Widget build(BuildContext context) {
    final button = IconButton(
      tooltip: 'Share',
      icon: const Icon(Icons.ios_share_rounded, color: ink, size: 20),
      onPressed: () => shareText(context, text),
    );
    return Padding(
      padding: const EdgeInsets.all(8),
      child: overImage
          ? Material(color: bg.withValues(alpha: 0.92), shape: const CircleBorder(), child: button)
          : button,
    );
  }
}

/// Explore's secondary destinations: designer profile and Material Library.
/// Public endpoints only; absent fields are hidden, never invented.

Widget netImage(String? url, {BoxFit fit = BoxFit.cover}) => url == null || url.isEmpty
    ? const ColoredBox(color: surfaceTint)
    : Image.network(
        fileUrl(url),
        fit: fit,
        errorBuilder: (_, _, _) => const ColoredBox(
          color: surfaceTint,
          child: Center(child: Icon(Icons.image_not_supported_outlined, color: inkFaint)),
        ),
        frameBuilder: (_, child, frame, sync) => sync
            ? child
            : AnimatedOpacity(
                opacity: frame == null ? 0 : 1,
                duration: const Duration(milliseconds: 250),
                child: child,
              ),
      );

void openImage(BuildContext context, String url) => Navigator.of(context).push(
  PageRouteBuilder(
    opaque: false,
    barrierColor: Colors.black87,
    pageBuilder: (_, _, _) => Stack(children: [
      Positioned.fill(
        child: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: InteractiveViewer(maxScale: 5, child: Center(child: netImage(url, fit: BoxFit.contain))),
        ),
      ),
      SafeArea(
        child: Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: const EdgeInsets.all(8),
            // Own dark disc: a bare white X vanishes over bright or zoomed photos.
            child: Material(
              color: Colors.black54,
              shape: const CircleBorder(side: BorderSide(color: Colors.white24)),
              child: IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ),
          ),
        ),
      ),
    ]),
    transitionsBuilder: (_, a, _, c) => FadeTransition(opacity: a, child: c),
  ),
);

// ---- designer profile -----------------------------------------------------------

/// Kept as the one entry point every list already uses; the profile itself
/// lives in designer_profile_screen.dart.
class DesignerScreen extends StatelessWidget {
  final PublicDesigner designer;
  const DesignerScreen({super.key, required this.designer});

  @override
  Widget build(BuildContext context) => DesignerProfileScreen(designer: designer);
}

// ---- studio profile ------------------------------------------------------------

/// "View Portfolio": the card's data renders at once; the profile call adds
/// the team.
class StudioScreen extends StatefulWidget {
  final PublicStudio studio;
  final Future<PublicStudio> Function(String slug)? load;
  const StudioScreen({super.key, required this.studio, this.load});
  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  late final Future<PublicStudio> _full = (widget.load ?? Api.publicStudio)(widget.studio.slug);

  @override
  Widget build(BuildContext context) => FutureBuilder<PublicStudio>(
    future: _full,
    builder: (context, snap) {
      final st = snap.data ?? widget.studio;
      final cover = st.coverUrl ?? st.portfolioUrls.firstOrNull;
      final meta = [
        if (st.cities.isNotEmpty) st.cities.join(', '),
        if (st.yearsExperience != null) '${st.yearsExperience} yrs',
        if ((st.teamSize ?? 0) > 0) 'Team of ${st.teamSize}',
      ];
      return Scaffold(
        body: CustomScrollView(slivers: [
          SliverAppBar(
            pinned: true,
            leading: cover == null ? null : const ScrimBackButton(),
            actions: [
              ShareButton('${st.name} on BeSpoke: https://bespokedesign.in/studios/${st.slug}', overImage: cover != null),
            ],
            expandedHeight: cover == null ? null : 240,
            flexibleSpace: cover == null
                ? null
                : FlexibleSpaceBar(background: Hero(tag: 'studio-${st.id}', child: netImage(cover))),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            sliver: SliverList.list(children: [
              Row(children: [
                Expanded(child: Text(st.name, style: display(26))),
                if (st.verified)
                  const Tooltip(
                    message: 'Identity and business checked by BeSpoke',
                    child: Icon(Icons.verified_outlined, color: terraDeep, size: 20),
                  ),
              ]),
              const SizedBox(height: 4),
              StudioRating(st.rating, st.ratingCount, size: 14),
              Accreditation(st.accreditation),
              // The tagline is About's first sentence; skip it when About is shown right below.
              if (st.tagline != null && !(st.about ?? '').trim().startsWith(st.tagline!.trim())) ...[
                const SizedBox(height: 6),
                Text(st.tagline!, style: bodyText(14.5, color: ink, style: FontStyle.italic)),
              ],
              if (st.leadName != null)
                Text([st.leadName, st.leadTitle].whereType<String>().join(' • '), style: bodyText(14, color: inkMuted)),
              if (meta.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(meta.join(' · '), style: bodyText(13)),
              ],
              if (st.styles.isNotEmpty) ...[
                const SizedBox(height: 14),
                Wrap(spacing: 8, runSpacing: 8, children: [for (final s in st.styles) Chip(label: Text(s))]),
              ],
              if (st.about?.isNotEmpty ?? false) ...[
                const SizedBox(height: 14),
                Text(st.about!, style: bodyText(14.5, color: ink)),
              ],
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: terraDeep, padding: EdgeInsets.zero),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => CuratedSpacesScreen(studio: st.slug)),
                  ),
                  icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                  label: const Text('Designs from this studio'),
                ),
              ),
              if (st.portfolioUrls.isNotEmpty) ...[
                const SizedBox(height: 24),
                const MicroLabel('PORTFOLIO'),
                const SizedBox(height: 12),
                for (final url in st.portfolioUrls)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GestureDetector(
                      onTap: () => openImage(context, url),
                      child: ClipRRect(
                        borderRadius: cardRadius,
                        child: AspectRatio(
                          aspectRatio: 16 / 10,
                          child: Stack(fit: StackFit.expand, children: [
                            netImage(url),
                            if (st.portfolioSections[url] != null)
                              Positioned(left: 10, bottom: 10, child: PhotoLabel(st.portfolioSections[url]!)),
                          ]),
                        ),
                      ),
                    ),
                  ),
              ],
              if (st.designers.isNotEmpty) ...[
                const SizedBox(height: 14),
                const MicroLabel('THE TEAM'),
                const SizedBox(height: 8),
                for (final d in st.designers)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: d.avatarUrl == null
                        ? InitialsAvatar(d.name)
                        : CircleAvatar(foregroundImage: NetworkImage(fileUrl(d.avatarUrl))),
                    title: Text(d.name, style: bodyText(14.5, color: ink, weight: FontWeight.w600)),
                    subtitle: d.title == null ? null : Text(d.title!),
                    trailing: const Icon(Icons.chevron_right_rounded, color: inkFaint),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => DesignerScreen(designer: d)),
                    ),
                  ),
              ],
              if (Api.selectedLeadId.value != null) ...[
                const SizedBox(height: 24),
                PrimaryButton(label: 'Start 2-min Project Brief', onPressed: () => openBriefWizard(context)),
              ],
            ]),
          ),
        ]),
      );
    },
  );
}

// ---- knowledge centre ----------------------------------------------------------

/// Preferred brands by material category, reached from every profile and
/// past home. Brand notes are BeSpoke's own; no popularity counts are shown.
class KnowledgeCentreScreen extends StatefulWidget {
  final Future<List<Map<String, dynamic>>> Function()? load;
  const KnowledgeCentreScreen({super.key, this.load});

  @override
  State<KnowledgeCentreScreen> createState() => _KnowledgeCentreScreenState();
}

class _KnowledgeCentreScreenState extends State<KnowledgeCentreScreen> {
  late Future<List<Map<String, dynamic>>> _future = _load();
  String? _slug;

  Future<List<Map<String, dynamic>>> _load() => (widget.load ?? Api.materialCategories)();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Knowledge Centre')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const LoadingView();
        if (snap.hasError) {
          return ErrorView(userMessage(snap.error), onRetry: () => setState(() { _future = _load(); }));
        }
        final categories = [
          for (final c in snap.data!)
            if ((c['brands'] as List? ?? const []).whereType<Map>().isNotEmpty) c,
        ];
        if (categories.isEmpty) {
          return const EmptyState(
            icon: Icons.menu_book_outlined,
            title: 'Brand guides are on the way',
            message: 'Browse the Material Library in the meantime.',
          );
        }
        final current = categories.where((c) => c['slug'] == _slug).firstOrNull ?? categories.first;
        final brands = (current['brands'] as List).whereType<Map>().toList();
        return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
          Text('Brands our designers prefer', style: display(24, height: 1.2)),
          const SizedBox(height: 6),
          Text('The same guide on every profile. Pick a material to see the brands and why.', style: bodyText(13.5)),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in categories)
              ChoiceChip(
                label: Text('${c['name']}'),
                selected: c == current,
                onSelected: (_) => setState(() { _slug = c['slug'] as String?; }),
              ),
          ]),
          const SizedBox(height: 16),
          for (final b in brands)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SectionCard(
                padding: const EdgeInsets.all(14),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (b['imageUrl'] is String && (b['imageUrl'] as String).isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: cardRadius,
                      child: SizedBox(width: 52, height: 52, child: netImage(b['imageUrl'] as String, fit: BoxFit.contain)),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${b['name'] ?? ''}', style: display(16)),
                      if (b['note'] is String && (b['note'] as String).trim().isNotEmpty)
                        Text(b['note'] as String, style: bodyText(13.5)),
                    ]),
                  ),
                ]),
              ),
            ),
          const SizedBox(height: 6),
          OutlineButton(
            label: 'See ${current['name']} in the Material Library',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => MaterialListScreen(slug: '${current['slug']}', name: '${current['name']}'),
              ),
            ),
          ),
        ]);
      },
    ),
  );
}

/// Dark caption chip over a photo ("Living room").
class PhotoLabel extends StatelessWidget {
  final String text;
  const PhotoLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.62), borderRadius: const BorderRadius.all(Radius.circular(2))),
    child: Text(text, style: bodyText(11.5, color: Colors.white, weight: FontWeight.w500)),
  );
}

// ---- material library -------------------------------------------------------------

class MaterialLibraryScreen extends StatefulWidget {
  final Future<List<Map<String, dynamic>>> Function()? load;
  final Future<Paged<ProjectCard>> Function()? loadBoard;
  const MaterialLibraryScreen({super.key, this.load, this.loadBoard});
  @override
  State<MaterialLibraryScreen> createState() => _MaterialLibraryScreenState();
}

const _searchFill = Color(0xFFF0EDE7);
const _howPanel = Color(0xFFF7F0EC);
const _noBorder = OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(4)), borderSide: BorderSide.none);

/// Icon per category; keyword match so new categories still get something.
IconData materialIcon(String slug) {
  for (final (key, icon) in const [
    ('paint', Icons.format_paint_outlined),
    ('ply', Icons.layers_outlined),
    ('board', Icons.layers_outlined),
    ('hardware', Icons.handyman_outlined),
    ('kitchen', Icons.kitchen_outlined),
    ('tile', Icons.grid_view_outlined),
    ('stone', Icons.grid_view_outlined),
    ('electric', Icons.toggle_on_outlined),
    ('light', Icons.toggle_on_outlined),
    ('appliance', Icons.wind_power_outlined),
    ('fan', Icons.wind_power_outlined),
    ('sanitary', Icons.water_drop_outlined),
    ('bath', Icons.water_drop_outlined),
    ('glass', Icons.window_outlined),
    ('floor', Icons.texture_outlined),
    ('wall', Icons.wallpaper_outlined),
    ('ceiling', Icons.roofing_outlined),
    ('door', Icons.door_front_door_outlined),
    ('lock', Icons.lock_outline_rounded),
    ('wardrobe', Icons.checkroom_outlined),
    ('handle', Icons.drag_handle_rounded),
  ]) {
    if (slug.contains(key)) return icon;
  }
  return Icons.category_outlined;
}

class _MaterialLibraryScreenState extends State<MaterialLibraryScreen> {
  late Future<List<Map<String, dynamic>>> _future = _fetch();
  final _search = TextEditingController();
  Map<String, dynamic>? _scope;

  Future<List<Map<String, dynamic>>> _fetch() => (widget.load ?? Api.materialCategories)();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  void _submit(String q) {
    final query = q.trim();
    if (query.isEmpty) return;
    _open(MaterialListScreen(slug: _scope?['slug'] as String?, name: '"$query"', query: query));
  }

  Future<void> _pickScope(List<Map<String, dynamic>> cats) async {
    final picked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
          Text('Search within', style: display(20)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in <Map<String, dynamic>>[const {}, ...cats])
              ChoiceChip(
                label: Text(c.isEmpty ? 'All categories' : '${c['name']}'),
                selected: c.isEmpty ? _scope == null : _scope?['slug'] == c['slug'],
                onSelected: (_) => Navigator.pop(ctx, c),
              ),
          ]),
        ]),
      ),
    );
    if (picked != null) setState(() { _scope = picked.isEmpty ? null : picked; });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const LoadingView();
        if (snap.hasError) {
          return ErrorView(userMessage(snap.error), onRetry: () => setState(() { _future = _fetch(); }));
        }
        final cats = snap.data!.where((c) => c['active'] != false).toList()
          ..sort((a, b) => ((a['sortOrder'] ?? 0) as num).compareTo((b['sortOrder'] ?? 0) as num));
        final total = cats.fold<num>(0, (sum, c) => sum + ((c['materialCount'] as num?) ?? 0));
        final wide = MediaQuery.sizeOf(context).width >= 600;
        return ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 32), children: [
          FadeSlideIn(index: 0, child: _header(total)),
          const SizedBox(height: 16),
          FadeSlideIn(index: 1, child: _searchBar(cats)),
          const SizedBox(height: 32),
          FadeSlideIn(
            index: 2,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  MicroLabel('EXPLORE BY CATEGORY', color: terraDeep),
                  const SizedBox(height: 4),
                  Text('Material Categories', style: display(22)),
                ]),
              ),
              Text('${cats.length} Categories', style: bodyText(12.5, color: terraDeep, weight: FontWeight.w600)),
            ]),
          ),
          const SizedBox(height: 14),
          if (cats.isEmpty)
            const EmptyState(icon: Icons.layers_outlined, title: 'No materials yet', message: 'Check back soon.')
          else
            for (var r = 0; r < cats.length; r += wide ? 2 : 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: FadeSlideIn(
                  index: 3 + r,
                  child: wide
                      ? IntrinsicHeight(
                          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Expanded(child: _card(cats[r])),
                            const SizedBox(width: 14),
                            Expanded(child: r + 1 < cats.length ? _card(cats[r + 1]) : const SizedBox()),
                          ]),
                        )
                      : _card(cats[r]),
                ),
              ),
          ProjectBoardStrip(load: widget.loadBoard),
          const SizedBox(height: 14),
          const _HowItWorks(),
        ]);
      },
    ),
  );

  Widget _header(num total) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        MicroLabel('EXPLORE / ARCHIVE', color: inkMuted),
        const SizedBox(height: 6),
        Text('Material Library', style: display(30)),
      ]),
    ),
    if (total > 0)
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 6, height: 6, decoration: const BoxDecoration(color: sand, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text('$total Materials', style: bodyText(12, color: terraDeep, weight: FontWeight.w600)),
        ]),
      ),
  ]);

  Widget _searchBar(List<Map<String, dynamic>> cats) => Row(children: [
    Expanded(
      child: TextField(
        controller: _search,
        textInputAction: TextInputAction.search,
        onSubmitted: _submit,
        style: bodyText(14.5, color: ink),
        decoration: InputDecoration(
          hintText: _scope == null ? 'Italian marble, teak, fluted clay…' : 'Search in ${_scope!['name']}…',
          hintStyle: bodyText(14, color: inkFaint),
          prefixIcon: const Icon(Icons.search_rounded, color: ink),
          filled: true,
          fillColor: _searchFill,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
          border: _noBorder,
          enabledBorder: _noBorder,
          focusedBorder: _noBorder,
        ),
      ),
    ),
    const SizedBox(width: 10),
    Material(
      color: _scope == null ? _searchFill : terraDeep,
      borderRadius: const BorderRadius.all(Radius.circular(4)),
      child: InkWell(
        borderRadius: const BorderRadius.all(Radius.circular(4)),
        onTap: () => _pickScope(cats),
        child: SizedBox(
          width: 52,
          height: 52,
          child: Icon(Icons.tune_rounded, color: _scope == null ? terraDeep : Colors.white, semanticLabel: 'Filter by category'),
        ),
      ),
    ),
  ]);

  Widget _card(Map<String, dynamic> c) => _CategoryCard(
    c,
    onTap: () => _open(MaterialListScreen(slug: '${c['slug']}', name: '${c['name']}')),
  );
}

class _CategoryCard extends StatefulWidget {
  final Map<String, dynamic> c;
  final VoidCallback onTap;
  const _CategoryCard(this.c, {required this.onTap});
  @override
  State<_CategoryCard> createState() => _CategoryCardState();
}

class _CategoryCardState extends State<_CategoryCard> {
  bool _active = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final count = c['materialCount'] as num?;
    final calm = MediaQuery.disableAnimationsOf(context);
    return AnimatedContainer(
      duration: calm ? Duration.zero : const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: _active ? const Color(0xFFEDE7DE) : surface,
        border: Border.all(color: _active ? const Color(0xFFD9CFC3) : line),
        borderRadius: const BorderRadius.all(Radius.circular(3)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (v) => setState(() { _active = v; }),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              height: 150,
              child: Stack(fit: StackFit.expand, children: [
                AnimatedScale(
                  scale: _active && !calm ? 1.04 : 1,
                  duration: const Duration(milliseconds: 220),
                  child: netImage(c['imageUrl'] as String?),
                ),
                if (count != null && count > 0)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.68),
                        borderRadius: const BorderRadius.all(Radius.circular(3)),
                      ),
                      child: Text('$count items', style: bodyText(11.5, color: Colors.white)),
                    ),
                  ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(materialIcon('${c['slug']}'), size: 19, color: terraDeep),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('${c['name']}', maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: bodyText(15, color: ink, weight: FontWeight.w600)),
                  ),
                ]),
                if (c['tagline'] is String) ...[
                  const SizedBox(height: 6),
                  Text(c['tagline'] as String, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: bodyText(13, color: inkMuted)),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  static const _steps = [
    (Icons.category_outlined, 'Select Materials', 'Browse the curated list of items from trusted brands.'),
    (Icons.compare_arrows_rounded, 'Compare Multiple Quotes', 'Receive transparent quotes direct from verified authorised dealers.'),
    (Icons.receipt_long_outlined, 'Place Order', 'Order online with quality clearance, at the approved cost.'),
    (Icons.local_shipping_outlined, 'On-Site Delivery', 'Scheduled site delivery and doorstep drop-off, with live order tracking.'),
  ];

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
    decoration: BoxDecoration(
      color: _howPanel,
      border: Border.all(color: line),
      borderRadius: const BorderRadius.all(Radius.circular(3)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            MicroLabel('WORKFLOW & SOURCING', color: terraDeep),
            const SizedBox(height: 4),
            Text('How It Works', style: display(22)),
          ]),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFE2D3C6)),
            borderRadius: pillRadius,
          ),
          child: Text('4 Easy Steps', style: bodyText(11.5, color: terraDeep, weight: FontWeight.w600)),
        ),
      ]),
      const SizedBox(height: 14),
      for (final (i, (icon, title, body)) in _steps.indexed)
        Container(
          margin: EdgeInsets.only(bottom: i == _steps.length - 1 ? 0 : 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: surface, border: Border.all(color: line)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              color: i == 0 ? terraDeep : const Color(0xFFEFE8E0),
              child: Text('0${i + 1}',
                  style: bodyText(14, color: i == 0 ? Colors.white : terraDeep, weight: FontWeight.w700)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: bodyText(15.5, color: ink, weight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(body, style: bodyText(13, color: inkMuted)),
              ]),
            ),
            const SizedBox(width: 8),
            Icon(icon, size: 20, color: terraDeep),
          ]),
        ),
    ]),
  );
}

class MaterialListScreen extends StatefulWidget {
  final String? slug;
  final String name;
  final String? query;
  const MaterialListScreen({super.key, this.slug, required this.name, this.query});
  @override
  State<MaterialListScreen> createState() => _MaterialListScreenState();
}

class _MaterialListScreenState extends State<MaterialListScreen> {
  late Future<List<Map<String, dynamic>>> _future = Api.materials(category: widget.slug, q: widget.query);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.name)),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const LoadingView();
        if (snap.hasError) {
          return ErrorView(userMessage(snap.error),
              onRetry: () => setState(() { _future = Api.materials(category: widget.slug, q: widget.query); }));
        }
        final items = snap.data!;
        if (items.isEmpty) {
          return EmptyState(
            icon: Icons.layers_outlined,
            title: widget.query == null ? 'Nothing here yet' : 'No matches',
            message: widget.query == null ? 'Try another category.' : 'Try a different word, like marble or teak.',
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 220,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.72,
          ),
          itemCount: items.length,
          itemBuilder: (_, i) {
            final m = items[i];
            return SectionCard(
              padding: EdgeInsets.zero,
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MaterialDetailScreen(material: m))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                    child: SizedBox(width: double.infinity, child: netImage((m['imageUrl'] ?? m['categoryImageUrl']) as String?)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${m['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: display(13.5)),
                    if (m['finish'] is String) Text(m['finish'] as String, style: bodyText(11.5)),
                    if (materialPrice(m) != null)
                      Text(materialPrice(m)!, style: bodyText(12, color: terra, weight: FontWeight.w600)),
                  ]),
                ),
              ]),
            );
          },
        );
      },
    ),
  );
}

/// `₹85–140 / sq ft`; null when the server gives no price.
String? materialPrice(Map<String, dynamic> m) {
  final lo = m['priceMin'] as num?;
  final hi = m['priceMax'] as num?;
  if (lo == null && hi == null) return null;
  final range = lo != null && hi != null && lo != hi
      ? '${formatMoney(lo)}–${groupIndian(hi.round())}'
      : formatMoney(lo ?? hi);
  final unit = m['priceUnit'];
  return unit is String && unit.isNotEmpty ? '$range / $unit' : range;
}

/// `sheetSize` → `Sheet size`.
String prettyKey(String k) {
  final s = k.replaceAllMapped(RegExp(r'[A-Z]'), (m) => ' ${m[0]!.toLowerCase()}');
  return s[0].toUpperCase() + s.substring(1);
}

class MaterialDetailScreen extends StatelessWidget {
  final Map<String, dynamic> material;
  const MaterialDetailScreen({super.key, required this.material});

  @override
  Widget build(BuildContext context) {
    final m = material;
    final specs = <String, String>{
      for (final k in ['finish', 'colour', 'texture', 'thickness', 'sheetSize', 'standard', 'warranty', 'installation', 'usage'])
        if (m[k] is String && (m[k] as String).isNotEmpty) prettyKey(k): m[k] as String,
      ...((m['specs'] as Map?)?.map((k, v) => MapEntry('$k', '$v')) ?? const {}),
    };
    final flags = [
      if (m['waterResistant'] == true) 'Water resistant',
      if (m['fireResistant'] == true) 'Fire resistant',
      if (m['scratchResistant'] == true) 'Scratch resistant',
    ];
    final apps = (m['applications'] as List? ?? const []).whereType<String>().toList();
    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverAppBar(
          pinned: true,
          leading: const ScrimBackButton(),
          expandedHeight: 240,
          flexibleSpace: FlexibleSpaceBar(background: netImage((m['imageUrl'] ?? m['categoryImageUrl']) as String?)),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          sliver: SliverList.list(children: [
            if (m['categoryName'] is String) MicroLabel((m['categoryName'] as String).toUpperCase(), color: terra),
            const SizedBox(height: 6),
            Text('${m['name']}', style: display(24)),
            if (materialPrice(m) != null) ...[
              const SizedBox(height: 6),
              Text(materialPrice(m)!, style: bodyText(15, color: ink, weight: FontWeight.w600)),
            ],
            if (m['blurb'] is String) ...[
              const SizedBox(height: 10),
              Text(m['blurb'] as String, style: bodyText(14.5, color: ink)),
            ],
            if (flags.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final f in flags)
                  Chip(avatar: const Icon(Icons.check_rounded, size: 16, color: good), label: Text(f)),
              ]),
            ],
            if (m['description'] is String) ...[
              const SizedBox(height: 14),
              Text(m['description'] as String, style: bodyText(14)),
            ],
            if (specs.isNotEmpty) ...[
              const SizedBox(height: 20),
              SectionCard(
                title: 'Specifications',
                child: Column(children: [
                  for (final e in specs.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(width: 120, child: Text(e.key, style: bodyText(13))),
                        Expanded(child: Text(e.value, style: bodyText(13.5, color: ink, weight: FontWeight.w500))),
                      ]),
                    ),
                ]),
              ),
            ],
            if (apps.isNotEmpty) ...[
              const SizedBox(height: 20),
              const MicroLabel('USED FOR'),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [for (final a in apps) Chip(label: Text(a))]),
            ],
          ]),
        ),
      ]),
    );
  }
}
