import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/native.dart';
import '../widgets/paged.dart';
import '../widgets/widgets.dart';
import 'discover_screens.dart';

/// Active Project Board and Spaces We Curate —
/// API_CONTRACT_PROJECT_BOARD_CURATED. Both feeds are public and never name
/// the customer.

const _stages = {
  'DESIGN_BRIEF': 'Design brief',
  'CONCEPT_DESIGN': 'Concept',
  'DESIGN_APPROVAL': 'Approval',
  'PROCUREMENT': 'Procurement',
  'EXECUTION': 'Execution',
  'SNAG_HANDOVER': 'Handover',
};

/// Room chips; the API matches `space` by "contains", case-insensitive.
const _spaces = {
  'living': 'Living',
  'kitchen': 'Kitchen',
  'bedroom': 'Bedroom',
  'dining': 'Dining',
  'bath': 'Bathroom',
  'study': 'Study',
};

String _sectionLabel(String section) =>
    platformOptions['DRAWING_SECTION']?.where((o) => o.value == section).firstOrNull?.label ??
    (section == 'MOOD_BOARD' ? 'Mood board' : '3D Design');

String _sqft(int n) => '${groupIndian(n)} sq ft';

Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
  padding: const EdgeInsets.only(right: 8),
  child: ChoiceChip(label: Text(label), selected: selected, showCheckmark: false, onSelected: (_) => onTap()),
);

Widget _chipRow(List<Widget> chips) => SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  clipBehavior: Clip.none,
  child: Row(children: chips),
);

/// Section header with an optional "View all" link.
Widget _sectionHead(String over, String title, {String? action, VoidCallback? onAction}) => Row(
  crossAxisAlignment: CrossAxisAlignment.end,
  children: [
    Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        MicroLabel(over, color: terraDeep),
        const SizedBox(height: 4),
        Text(title, style: display(22)),
      ]),
    ),
    if (onAction != null)
      TextButton(
        onPressed: onAction,
        style: TextButton.styleFrom(foregroundColor: terraDeep),
        child: Text(action ?? 'View all', style: bodyText(13, color: terraDeep, weight: FontWeight.w600)),
      ),
  ],
);

// ---- Active Project Board ---------------------------------------------------

/// Material Library section: the first few live projects, then "View all".
class ProjectBoardStrip extends StatefulWidget {
  final Future<Paged<ProjectCard>> Function()? load;
  const ProjectBoardStrip({super.key, this.load});
  @override
  State<ProjectBoardStrip> createState() => _ProjectBoardStripState();
}

class _ProjectBoardStripState extends State<ProjectBoardStrip> {
  late final _future = (widget.load ?? () => Api.projectBoard(size: 6))();

  @override
  Widget build(BuildContext context) => FutureBuilder<Paged<ProjectCard>>(
    future: _future,
    builder: (context, snap) {
      // Secondary to the library: hide on error or while empty.
      final page = snap.data;
      if (page == null || page.items.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _sectionHead(
            'LIVE ON BESPOKE',
            'Active Project Board',
            action: 'View all (${page.total})',
            onAction: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProjectBoardScreen())),
          ),
          const SizedBox(height: 12),
          // A Row sizes to the tallest card, whatever its finishes/materials wrap to;
          // the strip holds one small page, so no lazy list is needed.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (i, p) in page.items.indexed) ...[
                if (i > 0) const SizedBox(width: 12),
                SizedBox(width: 280, child: ProjectBoardCard(p, compact: true)),
              ],
            ]),
          ),
        ]),
      );
    },
  );
}

class ProjectBoardScreen extends StatefulWidget {
  final Future<Paged<ProjectCard>> Function({String? stage, int page})? load;
  const ProjectBoardScreen({super.key, this.load});
  @override
  State<ProjectBoardScreen> createState() => _ProjectBoardScreenState();
}

class _ProjectBoardScreenState extends State<ProjectBoardScreen> {
  String? _stage;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Active Project Board')),
    body: PagedFeed<ProjectCard>(
      key: ValueKey(_stage),
      load: (page) => widget.load != null
          ? widget.load!(stage: _stage, page: page)
          : Api.projectBoard(stage: _stage, page: page),
      header: [
        Text('Homes being designed and built with BeSpoke studios right now.', style: bodyText(14)),
        const SizedBox(height: 14),
        _chipRow([
          _chip('All stages', _stage == null, () => setState(() { _stage = null; })),
          for (final e in _stages.entries) _chip(e.value, _stage == e.key, () => setState(() { _stage = e.key; })),
        ]),
        const SizedBox(height: 16),
      ],
      itemBuilder: (_, p) => Padding(padding: const EdgeInsets.only(bottom: 14), child: ProjectBoardCard(p)),
      empty: const EmptyState(
        icon: Icons.construction_outlined,
        title: 'No live projects to show yet',
        message: 'Projects appear here once a studio takes them on.',
      ),
    ),
  );
}

class ProjectBoardCard extends StatelessWidget {
  final ProjectCard p;
  final bool compact;
  const ProjectBoardCard(this.p, {super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final where = [if (p.areaSqft != null) _sqft(p.areaSqft!), p.city, p.studio?.name]
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .join(' · ');
    return Material(
      color: surface,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(borderRadius: cardRadius, side: hairline),
      child: InkWell(
        onTap: p.designCount > 0
            ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CuratedSpacesScreen(projectId: p.id)))
            : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            height: compact ? 120 : 170,
            child: Stack(fit: StackFit.expand, children: [
              p.coverImageUrl == null
                  ? const ColoredBox(
                      color: surfaceTint,
                      child: Center(child: Icon(Icons.home_work_outlined, size: 34, color: terra)),
                    )
                  : netImage(p.coverImageUrl),
              Positioned(
                top: 4,
                right: 4,
                child: ShareButton(
                  'A BeSpoke home in progress: https://bespokedesign.in/projects/${p.id}',
                  overImage: true,
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              StatusPill('ACTIVE', label: p.stageLabel),
              const SizedBox(height: 8),
              Text(p.propertyType ?? 'BeSpoke home',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: display(17)),
              if (where.isNotEmpty)
                Text(where, maxLines: 2, overflow: TextOverflow.ellipsis, style: bodyText(12.5)),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: pillRadius,
                child: LinearProgressIndicator(value: p.progress, minHeight: 6, backgroundColor: line, color: terra),
              ),
              const SizedBox(height: 6),
              Text(
                [
                  p.progressPct != null ? '${p.progressPct}% built' : 'Stage ${p.stageIndex} of ${p.stageCount}',
                  if (p.targetDate != null) 'Target ${formatDate(p.targetDate)}',
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: bodyText(12, color: inkFaint),
              ),
              if (p.finishes.isNotEmpty || p.style != null) ...[
                const SizedBox(height: 10),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final (label, hex) in [if (p.style != null) (p.style!, null), ...p.finishes].take(compact ? 3 : 5))
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: const BoxDecoration(color: surfaceTint, borderRadius: pillRadius),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (hexArgb(hex) case final argb?) ...[
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(color: Color(argb), shape: BoxShape.circle, border: Border.all(color: line)),
                          ),
                          const SizedBox(width: 5),
                        ],
                        Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: bodyText(11.5, color: ink))),
                      ]),
                    ),
                ]),
              ],
              if (p.materials.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  for (final m in p.materials.take(compact ? 5 : 8)) _Swatch(m),
                  if (p.materials.length > (compact ? 5 : 8))
                    Text('+${p.materials.length - (compact ? 5 : 8)}', style: bodyText(12, color: inkFaint)),
                ]),
              ],
              if (!compact && p.designCount > 0) ...[
                const SizedBox(height: 10),
                Text('See designs (${p.designCount})', style: bodyText(13, color: terraDeep, weight: FontWeight.w600)),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  final BoardMaterial m;
  const _Swatch(this.m);

  Color? get _hex => switch (hexArgb(m.hex)) { final argb? => Color(argb), _ => null };

  @override
  Widget build(BuildContext context) => Tooltip(
    message: [m.brand, m.item].whereType<String>().join(' '),
    child: Container(
      width: 28,
      height: 28,
      margin: const EdgeInsets.only(right: 6),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _hex ?? surfaceTint,
        shape: BoxShape.circle,
        border: Border.all(color: line),
      ),
      child: _hex == null && m.imageUrl != null ? netImage(m.imageUrl) : null,
    ),
  );
}

// ---- Spaces We Curate -------------------------------------------------------

/// Home Center section: a strip of the latest designs, then "View all".
class CuratedStrip extends StatefulWidget {
  final Future<Paged<CuratedSpace>> Function()? load;
  const CuratedStrip({super.key, this.load});
  @override
  State<CuratedStrip> createState() => _CuratedStripState();
}

class _CuratedStripState extends State<CuratedStrip> {
  late final _future = (widget.load ?? () => Api.curatedSpaces(size: 8))();

  void _all() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CuratedSpacesScreen()));

  @override
  Widget build(BuildContext context) => FutureBuilder<Paged<CuratedSpace>>(
    future: _future,
    builder: (context, snap) {
      if (snap.hasError) return const SizedBox.shrink();
      final page = snap.data;
      return Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _sectionHead('FROM BESPOKE HOMES', 'Spaces we curate',
              action: page == null || page.total == 0 ? null : 'View all (${page.total})',
              onAction: page == null || page.total == 0 ? null : _all),
          const SizedBox(height: 12),
          if (page == null)
            const SizedBox(height: 150, child: ColoredBox(color: surfaceTint))
          else if (page.items.isEmpty)
            SectionCard(
              tinted: true,
              child: Row(children: [
                const Icon(Icons.auto_awesome_outlined, color: terra),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Curated spaces are on their way: designs from BeSpoke homes appear here once approved.',
                      style: bodyText(13.5)),
                ),
              ]),
            )
          else
            SizedBox(
              height: 190,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: page.items.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) => SizedBox(width: 150, child: CuratedTile(page.items[i])),
              ),
            ),
        ]),
      );
    },
  );
}

class CuratedSpacesScreen extends StatefulWidget {
  final String? city;

  /// One project's designs (Project Board "See designs").
  final int? projectId;

  /// One studio's designs (studio slug).
  final String? studio;
  final Future<Paged<CuratedSpace>> Function({String? section, String? space, bool? completed, String? city, int page})? load;
  const CuratedSpacesScreen({super.key, this.city, this.projectId, this.studio, this.load});
  @override
  State<CuratedSpacesScreen> createState() => _CuratedSpacesScreenState();
}

class _CuratedSpacesScreenState extends State<CuratedSpacesScreen> {
  String? _section;
  String? _space;
  bool _completed = false;

  @override
  Widget build(BuildContext context) {
    final completed = _completed ? true : null;
    return Scaffold(
      appBar: AppBar(title: const Text('Spaces we curate')),
      body: PagedFeed<CuratedSpace>(
        key: ValueKey('$_section|$_space|$_completed'),
        load: (page) => widget.load != null
            ? widget.load!(section: _section, space: _space, completed: completed, city: widget.city, page: page)
            : Api.curatedSpaces(
                section: _section,
                space: _space,
                completed: completed,
                city: widget.city,
                projectId: widget.projectId,
                studio: widget.studio,
                page: page,
              ),
        header: [
          Text(
            widget.projectId != null
                ? 'Designs shared on this project so far.'
                : widget.city == null
                    ? 'Approved 3D designs and mood boards from real BeSpoke homes.'
                    : 'Approved designs from BeSpoke homes in ${widget.city}.',
            style: bodyText(14),
          ),
          const SizedBox(height: 14),
          _chipRow([
            _chip('All', _section == null, () => setState(() { _section = null; })),
            _chip('3D renders', _section == 'DESIGN_3D', () => setState(() { _section = 'DESIGN_3D'; })),
            _chip('Mood boards', _section == 'MOOD_BOARD', () => setState(() { _section = 'MOOD_BOARD'; })),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: FilterChip(
                label: const Text('Completed homes'),
                selected: _completed,
                onSelected: (v) => setState(() { _completed = v; }),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          _chipRow([
            _chip('Any room', _space == null, () => setState(() { _space = null; })),
            for (final e in _spaces.entries) _chip(e.value, _space == e.key, () => setState(() { _space = e.key; })),
          ]),
          const SizedBox(height: 16),
        ],
        grid: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 240,
          mainAxisExtent: 250,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
        ),
        itemBuilder: (_, s) => CuratedTile(s),
        empty: const EmptyState(
          icon: Icons.auto_awesome_outlined,
          title: 'Curated spaces are on their way',
          message: 'Try another room or filter.',
        ),
      ),
    );
  }
}

class CuratedTile extends StatelessWidget {
  final CuratedSpace s;
  const CuratedTile(this.s, {super.key});

  String get _caption => [s.space, s.propertyType, s.city].whereType<String>().where((x) => x.isNotEmpty).join(' · ');

  @override
  Widget build(BuildContext context) => Material(
    color: surface,
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(borderRadius: cardRadius, side: hairline),
    child: InkWell(
      onTap: () => _openSpace(context, s),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Stack(fit: StackFit.expand, children: [
            netImage(s.imageUrl),
            if (s.projectCompleted || s.customerApproved)
              Positioned(
                left: 8,
                top: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: surface.withValues(alpha: 0.92), borderRadius: pillRadius),
                  child: Text(s.projectCompleted ? 'Completed home' : 'Customer approved',
                      style: bodyText(10.5, color: good, weight: FontWeight.w700)),
                ),
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_caption.isEmpty ? _sectionLabel(s.section) : _caption,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: bodyText(12.5, color: ink, weight: FontWeight.w600)),
            if (s.studio != null)
              Text(s.studio!.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: bodyText(11.5, color: inkFaint)),
          ]),
        ),
      ]),
    ),
  );
}

void _openSpace(BuildContext context, CuratedSpace s) => Navigator.of(context).push(
  MaterialPageRoute(
    builder: (_) => Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        // The theme's title colour is ink, unreadable on black.
        titleTextStyle: display(20, weight: FontWeight.w600).copyWith(color: Colors.white),
        title: Text(_sectionLabel(s.section)),
        actions: [
          Builder(
            builder: (c) => IconButton(
              tooltip: 'Share',
              icon: const Icon(Icons.ios_share_rounded),
              onPressed: () => shareText(c, 'A BeSpoke design: https://bespokedesign.in/spaces/${s.id}'),
            ),
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: InteractiveViewer(
            maxScale: 5,
            child: Center(child: netImage(s.imageUrl, fit: BoxFit.contain)),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                [s.space, s.floor, s.propertyType, s.city, s.style].whereType<String>().where((x) => x.isNotEmpty).join(' · '),
                style: bodyText(13.5, color: Colors.white70),
              ),
              if (s.studio?.slug != null) ...[
                const SizedBox(height: 12),
                _StudioLink(s.studio!),
              ],
            ]),
          ),
        ),
      ]),
    ),
  ),
);

/// "Designed by {studio}" → the studio's public page.
class _StudioLink extends StatefulWidget {
  final StudioRef studio;
  const _StudioLink(this.studio);
  @override
  State<_StudioLink> createState() => _StudioLinkState();
}

class _StudioLinkState extends State<_StudioLink> {
  bool _busy = false;

  Future<void> _open() async {
    setState(() { _busy = true; });
    await openStudio(context, widget.studio.slug!);
    if (mounted) setState(() { _busy = false; });
  }

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: _busy ? null : _open,
    style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
    child: Text(_busy ? 'Opening…' : 'Designed by ${widget.studio.name}'),
  );
}
