import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/native.dart';
import '../widgets/widgets.dart';
import 'brief_wizard_screen.dart';
import 'chat_screen.dart';
import 'checkout_screen.dart';
import 'curated_screens.dart';
import 'discover_screens.dart' show ShareButton;
import 'modular_screens.dart';

/// Product discovery and native single-product checkout.

const _heroImage =
    'https://images.unsplash.com/photo-1616486338812-3dadae4b4ace?q=80&w=1200&auto=format&fit=crop';

const _modular = 'Modular';

/// Contract §2 table — used only until /api/public/options loads (its
/// SHOP_SUBCATEGORY `note` carries the parent category).
const _fallbackSubcategories = <String, List<String>>{
  'Modular': ['Wardrobe', 'Kitchen', 'TV Unit', 'Pantry', 'Shoe Rack', 'Storage Unit', 'Vanity', 'Dresser'],
  'Lights & Switches': ['Ceiling light', 'Pendant light', 'Chandelier', 'Floor lamp', 'Table lamp', 'Wall sconce', 'Cove & profile lighting', 'Switches & sockets'],
  'Curtains & Fabrics': ['Curtains', 'Blinds', 'Cushions', 'Bedding', 'Upholstery fabric'],
  'Decor & Arts': ['Wall art', 'Mirrors', 'Planters', 'Vases & showpieces', 'Clocks'],
  'Carpets & Rugs': ['Rugs & carpets', 'Runners', 'Door mats'],
};

/// Home Center's rail: every SHOP_CATEGORY except Modular (its own tab).
List<OptionItem> get _storeRail {
  final options = platformOptions['SHOP_CATEGORY'];
  final all = options == null || options.isEmpty
      ? [for (final c in _fallbackSubcategories.keys) OptionItem.of(c)]
      : options;
  return all.where((o) => o.value != _modular).toList();
}

List<OptionItem> _subcategories(String category) {
  final options = platformOptions['SHOP_SUBCATEGORY'];
  if (options == null || options.isEmpty) {
    return [for (final v in _fallbackSubcategories[category] ?? const <String>[]) OptionItem.of(v)];
  }
  return options.where((o) => o.note == category).toList();
}

IconData _storeIcon(String? category) => switch (category) {
      'Modular' => Icons.kitchen_outlined,
      'Lights & Switches' => Icons.light_outlined,
      'Curtains & Fabrics' => Icons.curtains_outlined,
      'Carpets & Rugs' => Icons.texture_rounded,
      _ => Icons.chair_outlined,
    };

typedef ShopLoader = Future<ProductPage> Function({
  String? q,
  String? shopCategory,
  String? shopSubCategory,
  String? brand,
  String? city,
  String? room,
  int page,
  int size,
});

typedef FacetLoader = Future<ShopFacets> Function({
  String? q,
  String? shopCategory,
  String? shopSubCategory,
  String? room,
  String? city,
});

/// Room chip label: the admin's ROOM_CHOICE label, else prettified.
String _roomLabel(String room) =>
    platformOptions['ROOM_CHOICE']?.where((o) => o.value == room).firstOrNull?.label ?? statusLabel(room);

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({
    super.key,
    this.shopCategory,
    this.initialCategory,
    this.initialSubCategory,
    this.city,
    this.room,
    this.load,
    this.facets,
  });

  /// Room card pre-selection (`roomType`, e.g. BEDROOM).
  final String? room;

  /// 'Modular' locks the screen to the Modular store; null is Home Center.
  final String? shopCategory;

  /// Home Center rail pre-selection (e.g. from a room card).
  final String? initialCategory;
  final String? initialSubCategory;

  /// Hides vendor items whose vendor doesn't serve this city.
  final String? city;

  @visibleForTesting
  final ShopLoader? load;
  @visibleForTesting
  final FacetLoader? facets;

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  static const _pageSize = 24;
  final _search = TextEditingController();
  final _scroll = ScrollController();
  late String? _category = widget.shopCategory ?? widget.initialCategory;
  late String? _sub = widget.initialSubCategory;
  late String? _room = widget.room;
  String _query = '';
  bool _searchOpen = false;
  late Future<Journey>? _journeyFuture = _loadJourney();

  final _items = <Product>[];
  int _total = 0;
  int _page = 0;
  bool _loading = false;
  Object? _error;

  /// Bumped on every filter change so late pages of an old query are dropped.
  int _generation = 0;

  /// Chip counts for the current filters (one /facets call); values with
  /// 0 products are absent, so their chips are hidden. Null until loaded.
  ShopFacets? _facets;
  bool _facetsFailed = false;

  bool get _modularOnly => widget.shopCategory == _modular;

  /// The selected rail tab and chip; scrolled into view when preselected
  /// (e.g. from a room card) so the active filter is never off-screen.
  final _selectedTab = GlobalKey();
  final _selectedChip = GlobalKey();

  void _revealSelected() => WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final key in [_selectedTab, _selectedChip]) {
          final c = key.currentContext;
          final box = c?.findRenderObject();
          // Only the horizontal row scrolls; the page itself stays put.
          if (c != null && box != null) {
            Scrollable.of(c).position.ensureVisible(box, alignment: 0.5, duration: const Duration(milliseconds: 250));
          }
        }
      });
  ShopLoader get _loader => widget.load ?? Api.shopProducts;

  Future<Journey>? _loadJourney() =>
      Api.selectedLeadId.value == null ? null : Api.journey();

  @override
  void initState() {
    super.initState();
    // The brief may be completed from a different tab (My Projects, the
    // brief screen) while this one stays alive off-screen — refetch on
    // every save so the banner doesn't linger stale until manually pulled.
    briefVersion.addListener(_onBriefSaved);
    _scroll.addListener(_maybeLoadMore);
    _restart();
  }

  void _onBriefSaved() => setState(() { _journeyFuture = _loadJourney(); });

  @override
  void dispose() {
    briefVersion.removeListener(_onBriefSaved);
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// New filter: drop what's shown, fetch page 0 and the chip counts.
  /// The old counts stay up until the new ones land, so chips don't flicker.
  Future<void> _restart() {
    _generation++;
    setState(() {
      _items.clear();
      _total = 0;
      _page = 0;
      _error = null;
      _loading = false;
    });
    _loadFacets();
    return _loadPage();
  }

  Future<void> _loadPage() async {
    if (_loading) return;
    final generation = _generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _loader(
        q: _query,
        shopCategory: _category,
        shopSubCategory: _sub,
        city: widget.city,
        room: _room,
        page: _page,
        size: _pageSize,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _items.addAll(page.items);
        _total = page.total;
        _page++;
      });
    } catch (e) {
      if (mounted && generation == _generation) setState(() { _error = e; });
    } finally {
      if (mounted && generation == _generation) setState(() { _loading = false; });
    }
  }

  bool get _hasMore => _items.length < _total;

  void _maybeLoadMore() {
    if (_hasMore && !_loading && _error == null && _scroll.position.extentAfter < 600) {
      _loadPage();
    }
  }

  Future<void> _loadFacets() async {
    final generation = _generation;
    try {
      final facets = await (widget.facets ?? Api.shopFacets)(
        q: _query,
        shopCategory: _category,
        shopSubCategory: _sub,
        room: _room,
        city: widget.city,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _facets = facets;
        _facetsFailed = false;
      });
      _revealSelected();
    } catch (_) {
      // Chips fall back to the full option list without counts.
      if (mounted && generation == _generation) setState(() { _facetsFailed = true; });
    }
  }

  void _applySearch(String value) {
    _query = value.trim();
    _restart();
  }

  void _pickCategory(String? category) {
    if (category == _category) return;
    _category = category;
    _sub = null;
    _restart();
  }

  void _pickSub(String? sub) {
    if (sub == _sub) return;
    _sub = sub;
    _restart();
  }

  void _pickRoom(String? room) {
    if (room == _room) return;
    _room = room;
    _restart();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: terra,
      onRefresh: () async {
        setState(() { _journeyFuture = _loadJourney(); });
        await _restart();
      },
      child: ListView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
        children: [
          _briefBanner(),
          _hero(),
          if (!_modularOnly && widget.load == null) const CuratedStrip(),
          if (!_modularOnly) ...[
            const SizedBox(height: 22),
            _rail(),
          ],
          if (_category != null) ...[
            const SizedBox(height: 14),
            _subChips(),
          ],
          _roomChips(),
          const SizedBox(height: 22),
          ..._results(),
        ],
      ),
    );
  }

  List<Widget> _results() {
    if (_items.isEmpty && _loading) {
      return const [Padding(padding: EdgeInsets.only(top: 40), child: LoadingView(message: 'Curating…'))];
    }
    if (_items.isEmpty && _error != null) {
      return [ErrorView(userMessage(_error), onRetry: _loadPage)];
    }
    if (_items.isEmpty) {
      return [
        EmptyState(
          icon: Icons.search_off_rounded,
          title: 'Nothing here yet',
          message: _query.isNotEmpty
              ? 'No pieces match "$_query". Try another word.'
              : 'Try another category.',
        ),
      ];
    }
    return [
      MicroLabel('$_total ${_total == 1 ? 'piece' : 'pieces'}'),
      const SizedBox(height: 12),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 240,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
          mainAxisExtent: 286,
        ),
        itemCount: _items.length,
        itemBuilder: (_, i) => _ProductCard(_items[i]),
      ),
      if (_hasMore || _error != null)
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: _error != null
              ? Center(
                  child: TextButton.icon(
                    onPressed: _loadPage,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text("Couldn't load more. Retry"),
                  ),
                )
              : const Center(
                  child: SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(strokeWidth: 2, color: terra),
                  ),
                ),
        ),
    ];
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
        // Sized by its content (min 210) so large text pushes the search
        // pill down instead of overlapping the headline.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 210),
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.network(
                  _heroImage,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const ColoredBox(color: surfaceTint),
                  loadingBuilder: (_, child, progress) =>
                      progress == null ? child : const ColoredBox(color: surfaceTint),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [ink.withValues(alpha: 0.10), ink.withValues(alpha: 0.62)],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: MicroLabel(_modularOnly ? 'BeSpoke Modular' : 'The BeSpoke edit', color: Colors.white70),
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        _modularOnly ? 'Wardrobes, kitchens\nand storage, made to fit' : 'Pieces our studios\nspecify and trust',
                        style: display(23, color: Colors.white, height: 1.2),
                      ),
                    ),
                    const SizedBox(height: 28),
                    _searchPill(),
                  ],
                ),
              ),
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
          onTap: () => setState(() { _searchOpen = true; }),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
            child: Row(
              children: [
                const Icon(Icons.search_rounded, size: 19, color: terra),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _query.isEmpty ? 'Search the edit' : _query,
                    overflow: TextOverflow.ellipsis,
                    style: bodyText(14.5, color: ink, weight: FontWeight.w600),
                  ),
                ),
                if (_query.isNotEmpty)
                  IconButton(
                    tooltip: 'Clear search',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                    onPressed: () {
                      _search.clear();
                      _applySearch('');
                    },
                    icon: const Icon(Icons.close_rounded, size: 18, color: inkFaint),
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
                  hintText: _modularOnly ? 'Oak wardrobe, shoe rack…' : 'Pendant light, jute rug, brass…',
                  hintStyle: bodyText(14.5, color: inkFaint),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Close search',
              icon: const Icon(Icons.close_rounded, size: 19, color: inkFaint),
              onPressed: () {
                FocusScope.of(context).unfocus();
                _search.clear();
                setState(() { _searchOpen = false; });
                if (_query.isNotEmpty) _applySearch('');
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Hidden once counts say a value has no products (counts ignore their
  /// own row's selection, so the selected chip never disappears).
  bool _shown(Map<String, int>? counts, String value, String? selected) =>
      counts == null || value == selected || (counts[value] ?? 0) > 0;

  Widget _rail() {
    final counts = _facetsFailed ? null : _facets?.shopCategories;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final o in [null, ..._storeRail.where((o) => _shown(counts, o.value, _category))]) ...[
            _Tab(
              key: _category == o?.value ? _selectedTab : null,
              label: o?.label ?? 'All',
              icon: o == null ? Icons.grid_view_rounded : _storeIcon(o.value),
              selected: _category == o?.value,
              onTap: () => _pickCategory(o?.value),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _chips(List<(String?, String)> values, String? selected, ValueChanged<String?> onPick, GlobalKey? key) =>
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(
          children: [
            for (final (value, label) in values) ...[
              ChoiceChip(
                key: key != null && selected == value ? key : null,
                label: Text(label),
                selected: selected == value,
                showCheckmark: false,
                onSelected: (_) => onPick(value),
              ),
              const SizedBox(width: 8),
            ],
          ],
        ),
      );

  Widget _subChips() {
    if (_facets == null && !_facetsFailed) return const SizedBox(height: 36);
    final counts = _facetsFailed ? null : _facets!.shopSubCategories;
    final subs = _subcategories(_category!).where((o) => _shown(counts, o.value, _sub)).toList();
    if (subs.isEmpty) return const SizedBox.shrink();
    return _chips([
      (null, 'All'),
      for (final o in subs) (o.value, counts?[o.value] == null ? o.label : '${o.label} · ${counts![o.value]}'),
    ], _sub, _pickSub, _selectedChip);
  }

  /// Room row, from the facet counts (biggest first).
  Widget _roomChips() {
    final rooms = (_facetsFailed ? null : _facets?.rooms) ?? const <String, int>{};
    if (rooms.isEmpty && _room == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: _chips([
        (null, 'Any room'),
        if (_room != null && !rooms.containsKey(_room)) (_room, _roomLabel(_room!)),
        for (final e in rooms.entries) (e.key, '${_roomLabel(e.key)} · ${e.value}'),
      ], _room, _pickRoom, null),
    );
  }
}

class _Tab extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _Tab({super.key, required this.label, required this.icon, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? terra : surface,
          shape: StadiumBorder(side: selected ? BorderSide.none : hairline),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 16, color: selected ? Colors.white : terra),
                  const SizedBox(width: 7),
                  Text(
                    label.toUpperCase(),
                    style: microStyle(
                      color: selected ? Colors.white : inkMuted,
                      weight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _ProductCard extends StatelessWidget {
  final Product product;
  const _ProductCard(this.product);

  @override
  Widget build(BuildContext context) {
    final off = product.discountPercent;
    return Material(
      color: surface,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(borderRadius: cardRadius, side: hairline),
      child: InkWell(
        onTap: () => _showProduct(context, product),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _ProductImage(product),
                  if (product.material != null)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: surface.withValues(alpha: 0.92),
                          borderRadius: pillRadius,
                        ),
                        child: Text(product.material!,
                            style: bodyText(10.5, color: ink, weight: FontWeight.w600)),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(11, 10, 11, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MicroLabel(product.maker),
                  const SizedBox(height: 4),
                  Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: bodyText(13, color: ink, weight: FontWeight.w600, height: 1.3),
                  ),
                  const SizedBox(height: 6),
                  _PriceLine(product, size: 15, off: off),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Price, with MRP struck through and "-21%" when discounted.
class _PriceLine extends StatelessWidget {
  final Product product;
  final double size;
  final int? off;
  const _PriceLine(this.product, {required this.size, required this.off});

  @override
  Widget build(BuildContext context) => Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        children: [
          MoneyText(product.price, size: size),
          if (off != null) ...[
            Text(
              formatMoney(product.mrp),
              style: bodyText(size * 0.75, color: inkFaint)
                  .copyWith(decoration: TextDecoration.lineThrough),
            ),
            Text('-$off%', style: bodyText(size * 0.75, color: good, weight: FontWeight.w700)),
          ],
        ],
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
        _storeIcon(product.shopCategory),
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
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          // Room for the keyboard: Modular pieces take a size here.
          padding: EdgeInsets.fromLTRB(20, 12, 20, 28 + MediaQuery.viewInsetsOf(sheet).bottom),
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
                product.maker,
                if (product.shopSubCategory != null) product.shopSubCategory!,
                if (product.material != null) product.material!,
              ].join(' · ')),
              const SizedBox(height: 8),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text(product.name, style: display(23, height: 1.2))),
                ShareButton('${product.name}: https://bespokedesign.in/shop/${product.id}'),
              ]),
              const SizedBox(height: 10),
              _PriceLine(product, size: 20, off: product.discountPercent),
              const SizedBox(height: 18),
              if (product.madeToSize)
                ModularActions(product)
              else if (product.orderable)
                _OrderButton(product)
              else
                _ReferenceActions(product),
              if (product.description != null && product.description!.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(product.description!, style: bodyText(14)),
              ],
              if (product.orderable && product.vendor != null) ...[
                if (product.spatial != null) ...[
                  const SizedBox(height: 16),
                  SectionCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Made to fit your space', style: display(18)),
                    const SizedBox(height: 8),
                    Text('${[for (final k in ['widthMm', 'depthMm', 'heightMm']) product.spatial![k] ?? '–'].join(' × ')} mm', style: bodyText(14)),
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

/// Reference items (`orderable: false`) can't be checked out: link out to
/// the brand, or hand the piece to the project's designer over chat.
class _ReferenceActions extends StatefulWidget {
  final Product product;
  const _ReferenceActions(this.product);
  @override
  State<_ReferenceActions> createState() => _ReferenceActionsState();
}

class _ReferenceActionsState extends State<_ReferenceActions> {
  bool _busy = false;

  Future<void> _askDesigner() async {
    final p = widget.product;
    setState(() { _busy = true; });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await Api.sendMessage([
        'Could you source this for my project?',
        '${p.name} (${p.maker}, ${formatMoney(p.price)})',
        if (p.sourceUrl != null) p.sourceUrl!,
      ].join('\n'));
      if (!mounted) return;
      final nav = Navigator.of(context);
      nav.pop();
      messenger.showSnackBar(SnackBar(
        content: const Text('Sent to your designer.'),
        action: SnackBarAction(
          label: 'Open chat',
          onPressed: () => nav.push(MaterialPageRoute(builder: (_) => const ChatScreen())),
        ),
      ));
    } catch (e) {
      if (mounted) messenger.showSnackBar(SnackBar(content: Text(userMessage(e))));
    } finally {
      if (mounted) setState(() { _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (p.sourceUrl != null)
          PrimaryButton(
            label: 'View on ${p.maker}',
            icon: Icons.open_in_new_rounded,
            onPressed: () => openExternal(context, p.sourceUrl!),
          ),
        if (Api.selectedLeadId.value != null) ...[
          const SizedBox(height: 10),
          OutlineButton(
            label: _busy ? 'Sending…' : 'Ask my designer',
            icon: Icons.chat_bubble_outline_rounded,
            onPressed: _busy ? null : _askDesigner,
          ),
        ],
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(Icons.info_outline_rounded, size: 15, color: inkFaint),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                "Shown for reference at ${p.maker}'s price. Ask your designer to source it.",
                style: bodyText(12.5, color: inkFaint),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Re-fetches the product so checkout uses the server's current price;
/// busy blocks a second tap from pushing a second checkout.
class _OrderButton extends StatefulWidget {
  final Product product;
  const _OrderButton(this.product);
  @override
  State<_OrderButton> createState() => _OrderButtonState();
}

class _OrderButtonState extends State<_OrderButton> {
  bool _busy = false;

  Future<void> _go() async {
    setState(() { _busy = true; });
    try {
      final latest = await Api.shopProduct(widget.product.id);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CheckoutScreen(product: latest)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(userMessage(e))));
    } finally {
      if (mounted) setState(() { _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) => PrimaryButton(label: 'Review & order', busy: _busy, onPressed: _go);
}
