import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/native.dart';
import '../widgets/widgets.dart';
import 'designer_profile_screen.dart';
import 'discover_screens.dart';

/// Preferred brands by material category, with designers' own reasons, and
/// BeSpoke's guides. Reached from every profile and past home. No counts and
/// no "popular" badges: a brand is listed, never ranked.
class KnowledgeCentreScreen extends StatefulWidget {
  final Future<KnowledgeCentre> Function({String? q})? load;
  const KnowledgeCentreScreen({super.key, this.load});

  @override
  State<KnowledgeCentreScreen> createState() => _KnowledgeCentreScreenState();
}

class _KnowledgeCentreScreenState extends State<KnowledgeCentreScreen> {
  final _search = TextEditingController();
  late Future<KnowledgeCentre> _future = _load();
  Timer? _debounce;
  String? _slug;

  Future<KnowledgeCentre> _load() => (widget.load ?? Api.knowledge)(q: _search.text.trim());

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) setState(() { _future = _load(); });
    });
  }

  void _push(Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(leading: const FlowBack(), leadingWidth: 64),
    body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
      const FlowHeader(
        'Brands our designers trust',
        kicker: 'Knowledge Centre',
        sub: 'Pick a material to see the brands, and why designers use them.',
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _search,
        onChanged: _onSearch,
        textInputAction: TextInputAction.search,
        style: bodyText(15.5, color: ink),
        decoration: const InputDecoration(
          hintText: 'Search brands, materials or guides',
          prefixIcon: Icon(Icons.search_rounded, color: inkFaint),
          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          border: OutlineInputBorder(borderRadius: pillRadius, borderSide: hairline),
          enabledBorder: OutlineInputBorder(borderRadius: pillRadius, borderSide: hairline),
          focusedBorder: OutlineInputBorder(borderRadius: pillRadius, borderSide: BorderSide(color: terra)),
        ),
      ),
      const SizedBox(height: 16),
      FutureBuilder<KnowledgeCentre>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Column(children: [Skeleton(height: 36), Skeleton(height: 90), Skeleton(height: 90)]);
          }
          if (snap.hasError) {
            return ErrorView(userMessage(snap.error), onRetry: () => setState(() { _future = _load(); }));
          }
          final k = snap.data!;
          final categories = k.categories.where((c) => c.brands.isNotEmpty).toList();
          if (categories.isEmpty && k.guides.isEmpty) {
            return EmptyState(
              icon: Icons.menu_book_outlined,
              title: _search.text.trim().isEmpty ? 'Brand guides are on the way' : 'Nothing matches that search',
              message: _search.text.trim().isEmpty ? 'Browse the Material Library in the meantime.' : null,
            );
          }
          final current = categories.where((c) => c.slug == _slug).firstOrNull ?? categories.firstOrNull;
          final guides = current == null
              ? k.guides
              : [
                  ...k.guides.where((g) => g.categorySlug == current.slug),
                  ...k.guides.where((g) => g.categorySlug != current.slug),
                ];
          // Brands someone has a reason for lead; the rest keep their order.
          // (A real reason first, not a ranking: no counts are shown.)
          bool said(KnowledgeBrand b) => b.designerNotes.isNotEmpty || b.note != null;
          final brands = current == null
              ? const <KnowledgeBrand>[]
              : [...current.brands.where(said), ...current.brands.where((b) => !said(b))];
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (current != null) ...[
              // One scrolling row: fourteen materials wrapped would fill the screen.
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: Row(children: [
                  for (final c in categories)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FlowChip(c.name, selected: c == current, onTap: () => setState(() { _slug = c.slug; })),
                    ),
                ]),
              ),
              const SizedBox(height: 16),
              SectionCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final (i, b) in brands.indexed)
                    DecoratedBox(
                      decoration: BoxDecoration(border: i == 0 ? null : const Border(top: hairline)),
                      child: _BrandCard(b, onDesigner: (n) => _push(_designerFor(n))),
                    ),
                ]),
              ),
              const SizedBox(height: 12),
              OutlineButton(
                label: 'See ${current.name} in the Material Library',
                onPressed: () => _push(MaterialListScreen(slug: current.slug, name: current.name)),
              ),
            ],
            if (guides.isNotEmpty) ...[
              const SizedBox(height: 26),
              Text('Guides and ideas', style: display(22, height: 1.25)),
              const SizedBox(height: 14),
              // Two columns that grow with the text, so large fonts never clip.
              LayoutBuilder(
                builder: (context, box) => Wrap(spacing: 14, runSpacing: 18, children: [
                  for (final g in guides)
                    SizedBox(
                      width: (box.maxWidth - 14) / 2,
                      child: _GuideCard(g, onTap: () => _push(GuideScreen(guide: g))),
                    ),
                ]),
              ),
            ],
          ]);
        },
      ),
    ]),
  );

  static Widget _designerFor(DesignerNote n) => DesignerProfileScreen(
    designer: PublicDesigner.fromJson({'id': n.designerId, 'name': n.designerName, 'avatarUrl': n.avatarUrl}),
  );
}

class _BrandCard extends StatelessWidget {
  final KnowledgeBrand b;
  final void Function(DesignerNote) onDesigner;
  const _BrandCard(this.b, {required this.onDesigner});

  @override
  Widget build(BuildContext context) => Padding(
    // A name on its own needs a row, not a card's worth of space.
    padding: b.note == null && b.designerNotes.isEmpty && b.imageUrl == null
        ? const EdgeInsets.symmetric(horizontal: 18, vertical: 12)
        : const EdgeInsets.fromLTRB(18, 16, 18, 16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (b.imageUrl != null) ...[
            ClipRRect(
              borderRadius: cardRadius,
              child: SizedBox(width: 52, height: 52, child: netImage(b.imageUrl, fit: BoxFit.contain)),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.name, style: bodyText(16, color: ink, weight: FontWeight.w700)),
              if (b.note != null) Text(b.note!, style: bodyText(14)),
            ]),
          ),
        ]),
        for (final n in b.designerNotes.take(3))
          InkWell(
            onTap: () => onDesigner(n),
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FlowAvatar(n.designerName, n.avatarUrl, radius: 13),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: '“${n.note}” ', style: bodyText(15, color: ink, style: FontStyle.italic, height: 1.5)),
                    TextSpan(text: n.designerName, style: bodyText(14, color: inkFaint)),
                  ])),
                ),
              ]),
            ),
          ),
    ]),
  );
}

class _GuideCard extends StatelessWidget {
  final Guide g;
  final VoidCallback onTap;
  const _GuideCard(this.g, {required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: cardRadius,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(borderRadius: cardRadius, child: AspectRatio(aspectRatio: 1.5, child: netImage(g.coverUrl))),
      const SizedBox(height: 8),
      Text(g.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: bodyText(15, color: ink, weight: FontWeight.w700, height: 1.35)),
      if (g.readMinutes != null) Text('${g.readMinutes} min read', style: bodyText(13.5, color: inkFaint)),
    ]),
  );
}

/// One guide. The body is Markdown from BeSpoke's admin; raw HTML in it is
/// not rendered, and only web links open.
class GuideScreen extends StatefulWidget {
  final Guide guide;
  final Future<Guide> Function(String slug)? load;
  const GuideScreen({super.key, required this.guide, this.load});

  @override
  State<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends State<GuideScreen> {
  late Future<Guide> _future = _load();
  Future<Guide> _load() => (widget.load ?? Api.guide)(widget.guide.slug);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: FutureBuilder<Guide>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const LoadingView();
        if (snap.hasError) {
          return ErrorView(userMessage(snap.error), onRetry: () => setState(() { _future = _load(); }));
        }
        final g = snap.data!;
        return ListView(padding: const EdgeInsets.only(bottom: 32), children: [
          if (g.coverUrl != null) AspectRatio(aspectRatio: 16 / 9, child: netImage(g.coverUrl)),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(g.title, style: display(24, height: 1.2)),
              if (g.readMinutes != null) Text('${g.readMinutes} min read', style: bodyText(12.5, color: inkFaint)),
              const SizedBox(height: 14),
              MarkdownBody(
                data: g.body ?? g.summary ?? '',
                styleSheet: MarkdownStyleSheet(
                  p: bodyText(15, color: ink, height: 1.55),
                  h1: display(21),
                  h2: display(19),
                  h3: display(17),
                  listBullet: bodyText(15, color: ink),
                  a: bodyText(15, color: terraDeep, weight: FontWeight.w600),
                ),
                onTapLink: (text, href, title) {
                  if (href != null && href.startsWith('https://')) openExternal(context, href);
                },
                imageBuilder: (uri, title, alt) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: ClipRRect(borderRadius: cardRadius, child: netImage(uri.toString(), fit: BoxFit.fitWidth)),
                ),
              ),
            ]),
          ),
        ]);
      },
    ),
  );
}
