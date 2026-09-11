import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'design_detail_screen.dart';

/// Shared versions only. APPROVED means the customer can now decide.
const _filters =
    <({String label, String? status, String emptyTitle, String emptyBody})>[
      (
        label: 'All',
        status: null,
        emptyTitle: 'No designs yet',
        emptyBody:
            'Your designer will share concepts here as soon as they are ready.',
      ),
      (
        label: 'Awaiting your approval',
        status: 'APPROVED',
        emptyTitle: 'Nothing awaiting your approval',
        emptyBody: 'No drawings need your sign-off right now.',
      ),
      (
        label: 'Changes requested',
        status: 'CHANGES_REQUESTED',
        emptyTitle: 'No changes requested',
        emptyBody:
            'Drawings you send back for rework are collected here.',
      ),
      (
        label: 'Final',
        status: 'FINAL',
        emptyTitle: 'No final drawings yet',
        emptyBody:
            'Drawings you approve are locked as final and collected here.',
      ),
    ];

class DesignsScreen extends StatefulWidget {
  const DesignsScreen({super.key});

  @override
  State<DesignsScreen> createState() => _DesignsScreenState();
}

class _DesignsScreenState extends State<DesignsScreen> {
  late Future<List<Drawing>> _future = Api.drawings();
  int _filter = 0;

  Future<void> _refresh() async {
    final future = Api.drawings();
    setState(() {
      _future = future;
    });
    try {
      await future;
    } catch (_) {
      // The FutureBuilder renders the failure; this just stops the spinner.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Text('Designs', style: display(26)),
        ),
        SizedBox(
          height: 62,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
            itemCount: _filters.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) => ChoiceChip(
              label: Text(_filters[i].label),
              selected: _filter == i,
              onSelected: (_) => setState(() => _filter = i),
            ),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Drawing>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const LoadingView(message: 'Loading your designs');
              }
              if (snap.hasError || !snap.hasData) {
                return ErrorView(
                  snap.error?.toString() ?? "Couldn't load your designs",
                  onRetry: _refresh,
                );
              }
              final filter = _filters[_filter];
              final drawings = filter.status == null
                  ? snap.data!
                  : snap.data!.where((d) => d.status == filter.status).toList();

              return RefreshIndicator(
                onRefresh: _refresh,
                color: terra,
                child: drawings.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          const SizedBox(height: 40),
                          EmptyState(
                            icon: Icons.image_outlined,
                            title: filter.emptyTitle,
                            message: filter.emptyBody,
                          ),
                        ],
                      )
                    : GridView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 14,
                              crossAxisSpacing: 14,
                              childAspectRatio: 0.68,
                            ),
                        itemCount: drawings.length,
                        itemBuilder: (context, i) => _DrawingCard(
                          drawing: drawings[i],
                          onReturn: _refresh,
                        ),
                      ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _DrawingCard extends StatelessWidget {
  final Drawing drawing;
  final Future<void> Function() onReturn;
  const _DrawingCard({required this.drawing, required this.onReturn});

  @override
  Widget build(BuildContext context) {
    // Material rejects shape and borderRadius together; shape carries both here
    // because the card needs the hairline border as well as the rounded corners.
    return Material(
      color: surface,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: cardRadius,
        side: hairline,
      ),
      child: InkWell(
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => DesignDetailScreen(drawing)),
          );
          if (context.mounted) await onReturn();
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DrawingImage(drawing.fileUrl),
                  if ((drawing.spaceLabel ?? '').isNotEmpty)
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: const BoxDecoration(
                          color: surface,
                          borderRadius: pillRadius,
                        ),
                        child: Text(
                          drawing.spaceLabel!,
                          style: microStyle(
                            color: ink,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 11, 12, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${drawing.title} · V${drawing.revisionNumber}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: display(14.5),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    statusLabel(drawing.status),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: bodyText(
                      12,
                      color: statusColor(drawing.status),
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    formatDate(drawing.sharedAt),
                    style: bodyText(11.5, color: inkFaint),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
