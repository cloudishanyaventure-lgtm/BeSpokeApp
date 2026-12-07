import 'package:flutter/material.dart';

import '../api.dart';
import '../market.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/film.dart';
import '../widgets/native.dart';
import '../widgets/widgets.dart';
import 'designer_profile_screen.dart';
import 'discover_screens.dart';
import 'knowledge_screens.dart';

/// A past home from a designer's profile. This is portfolio, not the
/// customer's own project — that lives in the workspace.
class ShowcaseProjectScreen extends StatefulWidget {
  final ShowcaseProject project;
  final PublicDesigner? designer;
  final Future<ShowcaseProject> Function(int id)? load;
  const ShowcaseProjectScreen({
    super.key,
    required this.project,
    this.designer,
    this.load,
  });

  @override
  State<ShowcaseProjectScreen> createState() => _ShowcaseProjectScreenState();
}

class _ShowcaseProjectScreenState extends State<ShowcaseProjectScreen> {
  late final Future<ShowcaseProject> _full =
      (widget.load ?? Api.showcaseProject)(widget.project.id);
  int _photo = 0;

  @override
  Widget build(BuildContext context) => FutureBuilder<ShowcaseProject>(
    future: _full,
    builder: (context, snap) {
      // The card already holds most fields; a failed detail call just shows the card.
      final p = snap.data ?? widget.project;
      final d = widget.designer;
      final all = p.photos.where((x) => x.url.isNotEmpty).toList();
      // Before/after pairs share a room; the slider replaces both photos.
      final pairs = <(String?, String, String)>[
        for (final room in {for (final x in all) x.room})
          if (all.where((x) => x.room == room && x.isBefore).firstOrNull
              case final before?)
            if (all.where((x) => x.room == room && x.isAfter).firstOrNull
                case final after?)
              (room, before.url, after.url),
      ];
      // Both halves of a pair live in the slider; neither repeats below.
      final paired = {for (final pr in pairs) ...[pr.$2, pr.$3]};
      final photos = all
          .where((x) => !paired.contains(x.url) && !x.isBefore)
          .toList();
      final cost = market.range(p.costMin, p.costMax);
      final facts = <(String, String)>[
        if (p.homeType != null) ('Home', p.homeType!),
        if (p.area != null)
          (
            'Area',
            RegExp(r'^\d+$').hasMatch(p.area!)
                ? '${p.area} ${market.areaUnit}'
                : p.area!,
          ),
        if (cost.isNotEmpty) ('Cost', cost),
        if (p.durationDays != null) ('Time', '${p.durationDays} days'),
        if (p.packageName != null) ('Package', p.packageName!),
        if (p.style != null) ('Style', p.style!),
      ];
      final story = <(String, String)>[
        if (p.problem != null) ('The problem', p.problem!),
        if (p.did != null)
          ('What ${d?.firstName ?? 'the designer'} did', p.did!),
        if (p.result != null) ('The result', p.result!),
      ];
      return Scaffold(
        appBar: AppBar(
          leading: const FlowBack(),
          leadingWidth: 64,
          actions: [
            RoundIconButton(
              icon: Icons.ios_share_rounded,
              tooltip: 'Share',
              onPressed: () => shareText(
                context,
                '${p.title} on BeSpoke: https://bespokedesign.in/projects/${p.id}',
              ),
            ),
            const SizedBox(width: 16),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            if (pairs.isNotEmpty)
              BeforeAfter(
                before: pairs.first.$2,
                after: pairs.first.$3,
                room: pairs.first.$1,
                fullBleed: true,
              )
            else if (photos.isNotEmpty)
              AspectRatio(
                aspectRatio: 4 / 3,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PageView(
                      onPageChanged: (i) => setState(() {
                        _photo = i;
                      }),
                      children: [
                        for (final x in photos)
                          if (x.film case final film?)
                            FilmPoster(film)
                          else
                            GestureDetector(
                              onTap: () => openImage(context, x.url),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  netImage(x.url),
                                  if ((x.caption ?? x.room) != null)
                                    Positioned(
                                      left: 12,
                                      bottom: 12,
                                      child: PhotoBadge(x.caption ?? x.room!),
                                    ),
                                ],
                              ),
                            ),
                      ],
                    ),
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: PhotoBadge('${_photo + 1} / ${photos.length}'),
                    ),
                  ],
                ),
              )
            else if (p.cover != null)
              AspectRatio(aspectRatio: 4 / 3, child: netImage(p.cover)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  p.onPlatform
                      ? const FlowPill.good('✓ Handed over on BeSpoke')
                      : const _NoticePill(
                          'Shared by the studio. Not checked by BeSpoke.',
                        ),
                  const SizedBox(height: 14),
                  Text(p.title, style: display(26, height: 1.25)),
                  const SizedBox(height: 4),
                  Text(
                    [
                      p.society,
                      p.locality,
                      p.city,
                    ].whereType<String>().join(', '),
                    style: bodyText(15, color: inkFaint),
                  ),
                  if (facts.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final f in facts)
                          Container(
                            width: (MediaQuery.sizeOf(context).width - 56) / 3,
                            constraints: const BoxConstraints(minHeight: 76),
                            padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                            decoration: const BoxDecoration(
                              color: surface,
                              borderRadius: cardRadius,
                              border: Border.fromBorderSide(hairline),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                MicroLabel(f.$1),
                                const SizedBox(height: 4),
                                Text(
                                  f.$2,
                                  style: bodyText(
                                    15,
                                    color: ink,
                                    weight: FontWeight.w600,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (pairs.length > 1 ||
                      (pairs.isNotEmpty && photos.isNotEmpty)) ...[
                    const SizedBox(height: 22),
                    Text(
                      pairs.length > 1 ? 'Before and after' : 'More photos',
                      style: display(19),
                    ),
                    const SizedBox(height: 10),
                    for (final pr in pairs.skip(1))
                      BeforeAfter(before: pr.$2, after: pr.$3, room: pr.$1),
                    if (photos.isNotEmpty)
                      SizedBox(
                        height: 110,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final x in photos)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ClipRRect(
                                  borderRadius: cardRadius,
                                  child: SizedBox(
                                    width: 146,
                                    child: x.film != null
                                        ? FilmPoster(x.film!)
                                        : GestureDetector(
                                            onTap: () =>
                                                openImage(context, x.url),
                                            child: netImage(x.url),
                                          ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                  for (final s in story) ...[
                    const SizedBox(height: 22),
                    Kicker(s.$1),
                    const SizedBox(height: 6),
                    Text(s.$2, style: bodyText(16, color: ink, height: 1.5)),
                  ],
                  if (p.brands.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const Kicker('Brands used'),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [for (final b in p.brands) OutlineTag(b)],
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const KnowledgeCentreScreen(),
                        ),
                      ),
                      child: Text(
                        'Preferred brands · Knowledge Centre ›',
                        style: bodyText(
                          13.5,
                          color: terraDeep,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  if (d != null) ...[
                    const SizedBox(height: 22),
                    SectionCard(
                      // Opened from the profile, so going back is "See profile".
                      onTap: () => Navigator.of(context).pop(),
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        children: [
                          FlowAvatar(d.name, d.avatarUrl, radius: 26),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Designed by',
                                  style: bodyText(13.5, color: inkFaint),
                                ),
                                Text(
                                  d.name,
                                  style: bodyText(
                                    16,
                                    color: ink,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                                if ([d.companyName, d.city].nonNulls.isNotEmpty)
                                  Text(
                                    [d.companyName, d.city].nonNulls.join(' · '),
                                    style: bodyText(13.5, color: inkFaint),
                                  ),
                              ],
                            ),
                          ),
                          Text(
                            'See profile ›',
                            style: bodyText(
                              13.5,
                              color: terraDeep,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// White pill with a terracotta dot: a plain notice about where a photo came from.
class _NoticePill extends StatelessWidget {
  final String text;
  const _NoticePill(this.text);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: const BoxDecoration(
      color: surface,
      borderRadius: pillRadius,
      border: Border.fromBorderSide(hairline),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: const BoxDecoration(
            color: terra,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            text,
            style: bodyText(13.5, color: terraDeep, weight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
