import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'brief_wizard_screen.dart';
import 'checkout_screen.dart';

/// Product discovery and native single-product checkout.

const _heroImage =
    'https://images.unsplash.com/photo-1616486338812-3dadae4b4ace?q=80&w=1200&auto=format&fit=crop';

// ProductCategory enum values — backend taxonomy, not an admin picklist.
const _categories = {
  'DESIGNS': 'Designs',
  'FURNITURE': 'Furniture',
  'MATERIALS': 'Materials',
};

const _roomIcons = <String, IconData>{
  'BEDROOM': Icons.bed_outlined,
  'MASTER_BEDROOM': Icons.king_bed_outlined,
  'KIDS_ROOM': Icons.child_care_outlined,
  'KITCHEN': Icons.countertops_outlined,
  'LIVING_ROOM': Icons.weekend_outlined,
  'BATHROOM': Icons.bathtub_outlined,
  'DINING': Icons.table_restaurant_outlined,
  'STUDY': Icons.desk_outlined,
  'BALCONY': Icons.balcony_outlined,
  'TERRACE': Icons.deck_outlined,
  'POOJA': Icons.temple_hindu_outlined,
  'FOYER': Icons.door_front_door_outlined,
};

const _fallbackRooms = <String, (String, IconData)>{
  'BEDROOM': ('Bedroom', Icons.bed_outlined),
  'KITCHEN': ('Kitchen', Icons.countertops_outlined),
  'LIVING_ROOM': ('Living room', Icons.weekend_outlined),
  'BATHROOM': ('Washroom', Icons.bathtub_outlined),
  'STUDY': ('Home office', Icons.desk_outlined),
  'TERRACE': ('Open terrace', Icons.deck_outlined),
};

/// The room filter, from the admin's ROOM_CHOICE list — same values the web
/// shop filters on. Icons are app chrome, keyed by value.
Map<String, (String, IconData)> get _rooms {
  final options = platformOptions['ROOM_CHOICE'];
  if (options == null || options.isEmpty) return _fallbackRooms;
  return {
    for (final o in options)
      o.value: (o.label, _roomIcons[o.value] ?? Icons.chair_outlined),
  };
}

IconData _categoryIcon(String category) => switch (category) {
      'FURNITURE' => Icons.chair_outlined,
      'MATERIALS' => Icons.layers_outlined,
      _ => Icons.architecture_outlined,
    };

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _search = TextEditingController();
  String _category = 'DESIGNS';
  String? _room;
  String _query = '';
  bool _searchOpen = false;
  late Future<List<Product>> _future = _load();
  late Future<Journey> _journeyFuture = Api.journey();

  Future<List<Product>> _load() =>
      Api.shopProducts(category: _category, room: _room, q: _query);

  void _reload() => setState(() { _future = _load(); });

  void _applySearch(String value) => setState(() {
        _query = value.trim();
        _future = _load();
      });

  @override
  void initState() {
    super.initState();
    // The brief may be completed from a different tab (My Projects, the
    // brief screen) while this one stays alive off-screen — refetch on
    // every save so the banner doesn't linger stale until manually pulled.
    briefVersion.addListener(_onBriefSaved);
  }

  void _onBriefSaved() => setState(() { _journeyFuture = Api.journey(); });

  @override
  void dispose() {
    briefVersion.removeListener(_onBriefSaved);
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: terra,
      onRefresh: () async {
        _journeyFuture = Api.journey();
        _reload();
        try {
          await _future;
        } catch (_) {
          // the FutureBuilder renders the error
        }
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
        children: [
          _briefBanner(),
          _hero(),
          const SizedBox(height: 22),
          _categoryTabs(),
          const SizedBox(height: 22),
          const MicroLabel('Shop by room'),
          const SizedBox(height: 12),
          _roomGrid(),
          const SizedBox(height: 24),
          FutureBuilder<List<Product>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: LoadingView(message: 'Curating…'),
                );
              }
              if (snap.hasError) {
                return Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: ErrorView('${snap.error}', onRetry: _reload),
                );
              }
              final products = snap.data ?? const <Product>[];
              if (products.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.only(top: 20),
                  child: EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Nothing in this corner yet',
                    message: 'Try another category, or clear the room filter.',
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MicroLabel('${products.length} ${_categories[_category]!}'),
                  const SizedBox(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      childAspectRatio: 0.70,
                    ),
                    itemCount: products.length,
                    itemBuilder: (_, i) => _ProductCard(products[i]),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  /// The new-user nudge: finish the brief. Never blocks the shop — while the
  /// journey is loading or errored we simply render nothing.
  Widget _briefBanner() => FutureBuilder<Journey>(
        future: _journeyFuture,
        builder: (context, snap) {
          final journey = snap.data;
          final needsBrief =
              journey != null && (!journey.hasForm || journey.formStatus == 'DRAFT');
          if (!needsBrief) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: SectionCard(
              tinted: true,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              onTap: () => openBriefWizard(context),
              child: Row(
                children: [
                  Container(
                    height: 38,
                    width: 38,
                    decoration:
                        const BoxDecoration(color: surface, shape: BoxShape.circle),
                    child:
                        const Icon(Icons.assignment_outlined, size: 19, color: terra),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Finish your design brief', style: display(15.5)),
                        const SizedBox(height: 4),
                        Text('Tell us about your home so your designer can start.',
                            style: bodyText(13)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, size: 20, color: inkFaint),
                ],
              ),
            ),
          );
        },
      );

  Widget _hero() => ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: SizedBox(
          height: 210,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.network(
                _heroImage,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const ColoredBox(color: surfaceTint),
                loadingBuilder: (_, child, progress) =>
                    progress == null ? child : const ColoredBox(color: surfaceTint),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [ink.withValues(alpha: 0.10), ink.withValues(alpha: 0.62)],
                  ),
                ),
              ),
              Positioned(
                left: 20,
                right: 20,
                top: 20,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const MicroLabel('The BeSpoke edit', color: Colors.white70),
                    const SizedBox(height: 8),
                    Text(
                      'Pieces our studios\nspecify and trust',
                      style: display(23, color: Colors.white, height: 1.2),
                    ),
                  ],
                ),
              ),
              Positioned(left: 16, right: 16, bottom: 16, child: _searchPill()),
            ],
          ),
        ),
      );

  Widget _searchPill() {
    if (!_searchOpen) {
      return Material(
        color: surface,
        shape: const StadiumBorder(),
        elevation: 6,
        shadowColor: ink.withValues(alpha: 0.35),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => setState(() => _searchOpen = true),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
            child: Row(
              children: [
                const Icon(Icons.search_rounded, size: 19, color: terra),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _query.isEmpty ? 'Find My Design' : _query,
                    overflow: TextOverflow.ellipsis,
                    style: bodyText(14.5, color: ink, weight: FontWeight.w600),
                  ),
                ),
                if (_query.isNotEmpty)
                  GestureDetector(
                    onTap: () {
                      _search.clear();
                      _applySearch('');
                    },
                    child: const Icon(Icons.close_rounded, size: 18, color: inkFaint),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return Material(
      color: surface,
      shape: const StadiumBorder(),
      elevation: 6,
      shadowColor: ink.withValues(alpha: 0.35),
      child: Padding(
        padding: const EdgeInsets.only(left: 18, right: 4),
        child: Row(
          children: [
            const Icon(Icons.search_rounded, size: 19, color: terra),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _search,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onSubmitted: _applySearch,
                style: bodyText(14.5, color: ink, weight: FontWeight.w500),
                decoration: InputDecoration(
                  filled: false,
                  isDense: true,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 15),
                  hintText: 'Oak flooring, linen sofa, brass…',
                  hintStyle: bodyText(14.5, color: inkFaint),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 19, color: inkFaint),
              onPressed: () {
                FocusScope.of(context).unfocus();
                _search.clear();
                setState(() {
                  _searchOpen = false;
                  _query = '';
                  _future = _load();
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryTabs() => Row(
        children: [
          for (final entry in _categories.entries) ...[
            Expanded(
              child: _Tab(
                label: entry.value,
                selected: _category == entry.key,
                onTap: () => setState(() {
                  _category = entry.key;
                  _future = _load();
                }),
              ),
            ),
            if (entry.key != _categories.keys.last) const SizedBox(width: 8),
          ],
        ],
      );

  Widget _roomGrid() => GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.15,
        children: [
          for (final entry in _rooms.entries)
            _RoomTile(
              label: entry.value.$1,
              icon: entry.value.$2,
              selected: _room == entry.key,
              onTap: () => setState(() {
                _room = _room == entry.key ? null : entry.key;
                _future = _load();
              }),
            ),
        ],
      );
}

class _Tab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Tab({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? terra : surface,
        shape: StadiumBorder(side: selected ? BorderSide.none : hairline),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: Text(
                label.toUpperCase(),
                style: microStyle(
                  color: selected ? Colors.white : inkMuted,
                  weight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      );
}

class _RoomTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _RoomTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? surfaceTint : surface,
        borderRadius: cardRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: cardRadius,
              border: Border.all(color: selected ? terra : line),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 22, color: selected ? terra : inkMuted),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: bodyText(
                      11.5,
                      color: selected ? terra : inkMuted,
                      weight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _ProductCard extends StatelessWidget {
  final Product product;
  const _ProductCard(this.product);

  @override
  Widget build(BuildContext context) => Material(
        color: surface,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(borderRadius: cardRadius, side: hairline),
        child: InkWell(
          onTap: () => _showProduct(context, product),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _ProductImage(product)),
              Padding(
                padding: const EdgeInsets.fromLTRB(11, 10, 11, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: bodyText(13.5, color: ink, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      product.vendor?.name ?? 'BeSpoke atelier',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: bodyText(11.5, color: inkFaint),
                    ),
                    const SizedBox(height: 6),
                    MoneyText(product.price, size: 15),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class _ProductImage extends StatelessWidget {
  final Product product;
  const _ProductImage(this.product);

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: surfaceTint,
      alignment: Alignment.center,
      child: Icon(
        _categoryIcon(product.category),
        size: 30,
        color: terra.withValues(alpha: 0.55),
      ),
    );
    final url = fileUrl(product.imageUrl);
    if (url.isEmpty) return placeholder;
    return Image.network(
      url,
      fit: BoxFit.cover,
      width: double.infinity,
      errorBuilder: (_, _, _) => placeholder,
      loadingBuilder: (_, child, progress) =>
          progress == null ? child : Container(color: surfaceTint),
    );
  }
}

void _showProduct(BuildContext context, Product product) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  height: 4,
                  width: 44,
                  decoration: const BoxDecoration(color: line, borderRadius: pillRadius),
                ),
              ),
              const SizedBox(height: 18),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: AspectRatio(aspectRatio: 16 / 11, child: _ProductImage(product)),
              ),
              const SizedBox(height: 18),
              MicroLabel([
                _categories[product.category] ?? statusLabel(product.category),
                if (product.roomType != null && product.roomType!.isNotEmpty)
                  _rooms[product.roomType]?.$1 ?? statusLabel(product.roomType!),
              ].join(' · ')),
              const SizedBox(height: 8),
              Text(product.name, style: display(23, height: 1.2)),
              const SizedBox(height: 10),
              MoneyText(product.price, size: 20, color: terra),
              const SizedBox(height: 18),
              FilledButton(onPressed: () async {
                try {
                  final latest = await Api.shopProduct(product.id);
                  if (!context.mounted) return;
                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CheckoutScreen(product: latest)));
                } catch (e) { if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
              }, child: const Text('Review & order')),
              if (product.description != null && product.description!.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(product.description!, style: bodyText(14)),
              ],
              if (product.vendor != null) ...[
                if (product.spatial != null) ...[
                  const SizedBox(height: 16),
                  SectionCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Made to fit your space', style: display(18)),
                    const SizedBox(height: 8),
                    Text('${product.spatial!["widthMm"]} × ${product.spatial!["depthMm"]} × ${product.spatial!["heightMm"]} mm', style: bodyText(14)),
                    Text('Width × depth × height · supplied by the vendor', style: bodyText(12)),
                  ])),
                ],
                const SizedBox(height: 20),
                SectionCard(
                  tinted: true,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      InitialsAvatar(product.vendor!.name, radius: 18, background: surface),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const MicroLabel('Supplied by'),
                            const SizedBox(height: 4),
                            Text(
                              product.vendor!.name,
                              style: bodyText(14.5, color: ink, weight: FontWeight.w600),
                            ),
                            if (product.vendor!.city != null &&
                                product.vendor!.city!.isNotEmpty)
                              Text(product.vendor!.city!, style: bodyText(12.5)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
