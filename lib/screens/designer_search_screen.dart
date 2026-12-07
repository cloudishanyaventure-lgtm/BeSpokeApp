import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'brief_wizard_screen.dart';
import 'designer_profile_screen.dart';
import 'discover_screens.dart';
import 'live_connect.dart';
import 'shortlist_screen.dart';

/// "Designers for your home": one card per designer, led by the shared home
/// most like the customer's, ordered by fit to the brief (the server sorts).
class DesignerSearchScreen extends StatefulWidget {
  final Future<DesignerSearch> Function()? load;
  final Future<Shortlist?> Function()? loadShortlist;
  final Future<void> Function(int designerId)? save;
  const DesignerSearchScreen({super.key, this.load, this.loadShortlist, this.save});

  @override
  State<DesignerSearchScreen> createState() => _DesignerSearchScreenState();
}

class _DesignerSearchScreenState extends State<DesignerSearchScreen> {
  late Future<DesignerSearch> _future = _load();
  Shortlist? _shortlist;

  Future<DesignerSearch> _load() => (widget.load ?? Api.searchDesigners)();

  @override
  void initState() {
    super.initState();
    _loadShortlist();
    briefVersion.addListener(_reload);
  }

  @override
  void dispose() {
    briefVersion.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (!mounted) return;
    setState(() { _future = _load(); });
    _loadShortlist();
  }

  Future<void> _loadShortlist() async {
    Shortlist? list;
    try {
      list = await (widget.loadShortlist ?? Api.shortlist)();
    } catch (_) {}
    if (mounted) setState(() { _shortlist = list; });
  }

  Future<void> _toggle(PublicDesigner d) async {
    final list = _shortlist;
    if (list == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      list.has(d.id) ? await Api.unsaveDesigner(d.id) : await (widget.save ?? Api.saveDesigner)(d.id);
    } catch (e) {
      // Includes the fourth save: the server's message says the list is full.
      messenger.showSnackBar(SnackBar(content: Text(userMessage(e))));
    }
    await _loadShortlist();
  }

  void _push(Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen)).then((_) {
    if (mounted) _loadShortlist();
  });

  @override
  Widget build(BuildContext context) {
    final list = _shortlist;
    return Scaffold(
      appBar: AppBar(
        leading: const FlowBack(),
        leadingWidth: 64,
        actions: [
          if (list != null && list.entries.isNotEmpty)
            TextButton.icon(
              onPressed: () => _push(const ShortlistScreen()),
              icon: const Icon(Icons.favorite_rounded, size: 18, color: terra),
              label: Text('Shortlist ${list.entries.length}/${list.max}'),
            ),
        ],
      ),
      body: FutureBuilder<DesignerSearch>(
        future: _future,
        builder: (context, snap) {
          final loading = snap.connectionState != ConnectionState.done;
          final result = snap.data;
          return RefreshIndicator(
            color: terra,
            onRefresh: () async {
              _reload();
              try {
                await _future;
              } catch (_) {}
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              children: [
                Text('Designers for your home', style: display(24, height: 1.2)),
                const SizedBox(height: 10),
                if (result != null && !result.legacy) _briefRow(result),
                const SizedBox(height: 16),
                if (loading)
                  for (var i = 0; i < 3; i++) ...const [
                    Skeleton(height: 170),
                    Skeleton(height: 16, width: 200),
                    Skeleton(height: 14, width: 260),
                    SizedBox(height: 14),
                  ]
                else if (snap.hasError)
                  ErrorView(userMessage(snap.error), onRetry: _reload)
                else if (result!.designers.isEmpty)
                  const EmptyState(
                    icon: Icons.person_search_outlined,
                    title: 'No designers here yet',
                    message: 'We’re adding studios in your area. Check back soon.',
                  )
                else
                  for (final d in result.designers)
                    _DesignerCard(
                      d,
                      noBrief: !result.legacy && result.brief == null,
                      saved: list?.has(d.id),
                      onSave: list == null || list.decided ? null : () => _toggle(d),
                      onOpen: () => _push(DesignerProfileScreen(designer: d)),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _briefRow(DesignerSearch result) => result.brief != null
      ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: const BoxDecoration(color: surface, borderRadius: pillRadius, border: Border.fromBorderSide(hairline)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 8, height: 8, decoration: const BoxDecoration(color: terra, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Flexible(child: Text(result.brief!, style: bodyText(14, color: ink, weight: FontWeight.w500))),
            ]),
          ),
          const SizedBox(height: 10),
          Text('Sorted by fit to your brief. BeSpoke doesn’t rank designers for payment.',
              style: bodyText(13, color: inkFaint)),
        ])
      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(
            onTap: () => Api.selectedLeadId.value == null ? needsProject(context) : openBriefWizard(context),
            child: const FlowPill('No brief yet · Start (2 min) ›', color: terraDeep),
          ),
          const SizedBox(height: 6),
          Text('Add your brief to see who fits your home.', style: bodyText(12.5, color: inkFaint)),
        ]);
}

class _DesignerCard extends StatelessWidget {
  final PublicDesigner d;
  final bool noBrief;

  /// Null hides the heart (signed out, no project, or an older server).
  final bool? saved;
  final VoidCallback? onSave;
  final VoidCallback onOpen;
  const _DesignerCard(this.d, {required this.noBrief, required this.saved, required this.onSave, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    // Only the designer's own work: a studio-wide photo repeated on every card says nothing.
    final photo = d.cardPhotoUrl ?? d.page?.coverUrl;
    final line = fitLine(d);
    final verified = d.verified;
    final start = d.page?.availableFrom;
    final heart = saved != null && onSave != null
        ? RoundIconButton(
            icon: saved! ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: saved! ? terra : ink,
            tooltip: saved! ? 'Remove from shortlist' : 'Save to compare',
            flat: photo == null,
            onPressed: onSave,
          )
        : null;
    final avatar = DecoratedBox(
      decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: surface, spreadRadius: 3)]),
      child: FlowAvatar(d.name, d.avatarUrl, radius: 32),
    );
    final names = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(17, height: 1.25)),
      Text(
        [d.companyName, d.city].whereType<String>().join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: bodyText(13, color: inkFaint),
      ),
    ]);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SectionCard(
        onTap: onOpen,
        padding: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (photo != null)
            // The portrait sits half on the photo, the name beside it.
            Stack(clipBehavior: Clip.none, children: [
              Column(children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                  child: SizedBox(
                    height: 150,
                    width: double.infinity,
                    child: Stack(fit: StackFit.expand, children: [
                      netImage(photo),
                      if (d.sharedHomes > 0 && d.homesOnPlatform == 0)
                        const Positioned(left: 10, top: 10, child: PhotoBadge('Shared by studio')),
                      ?heart == null ? null : Positioned(top: 10, right: 10, child: heart),
                    ]),
                  ),
                ),
                Padding(padding: const EdgeInsets.fromLTRB(90, 8, 14, 0), child: names),
              ]),
              Positioned(left: 14, top: 120, child: avatar),
            ])
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 10, 0),
              child: Row(children: [avatar, const SizedBox(width: 12), Expanded(child: names), ?heart]),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (line != null)
                Text(
                  '${line.good ? '✓' : '•'} ${line.text}',
                  style: bodyText(14, color: line.good ? good : const Color(0xFF7A4E0E), weight: FontWeight.w600),
                )
              else if (noBrief)
                Text('→ Add your brief to see the fit', style: bodyText(14, color: ink, weight: FontWeight.w600)),
              if (verified) ...[
                const SizedBox(height: 6),
                Text('✓ Checked by BeSpoke', style: bodyText(13, color: good, weight: FontWeight.w600)),
              ],
              const SizedBox(height: 6),
              Wrap(spacing: 14, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (d.rating == null)
                  Text('New on BeSpoke', style: bodyText(13.5, color: terraDeep, weight: FontWeight.w600))
                else
                  BespokeRating(d),
                if (start != null) Text('Can start ${formatMonth(start)}', style: bodyText(13.5)),
                if (presenceLine(d) case final presence?)
                  Text(presence, style: bodyText(13.5, color: d.online ? good : inkMuted)),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
