import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'design_detail_screen.dart';

/// Project documents — contracts, site photos, warranties, handover records.
/// Mirror of the web workspace's Documents tab: contracts and handover
/// records shared with the customer can be accepted or sent back.
class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({super.key});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  late Future<List<ProjectDocument>> _future = _load();
  int? _busyId;

  Future<List<ProjectDocument>> _load() async {
    final journey = await Api.journey();
    final lead = journey.lead;
    return lead == null ? const [] : Api.projectDocuments(lead.id);
  }

  Future<void> _refresh() async {
    final future = _load();
    setState(() { _future = future; });
    try {
      await future;
    } catch (_) {
      // the FutureBuilder renders the error
    }
  }

  Future<void> _decide(
    List<ProjectDocument> docs,
    ProjectDocument doc,
    String decision, [
    String? feedback,
  ]) async {
    setState(() => _busyId = doc.id);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final updated = await Api.decideDocument(doc.id, decision, feedback);
      if (!mounted) return;
      setState(() {
        _busyId = null;
        _future = Future.value([
          for (final d in docs) d.id == updated.id ? updated : d,
        ]);
      });
      messenger.showSnackBar(SnackBar(
        content: Text(decision == 'ACCEPTED'
            ? 'Accepted — your studio has been told.'
            : 'Sent back with your feedback.'),
      ));
    } catch (e) {
      if (!mounted) return;
      setState(() => _busyId = null);
      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _accept(List<ProjectDocument> docs, ProjectDocument doc) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Accept this version?'),
        content: Text(
          'I have reviewed ${doc.name} V${doc.revisionNumber} and accept this version.',
          style: bodyText(14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('Cancel',
                style: bodyText(15, color: inkMuted, weight: FontWeight.w600)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Accept'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _decide(docs, doc, 'ACCEPTED');
  }

  Future<void> _requestChanges(List<ProjectDocument> docs, ProjectDocument doc) async {
    final note = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => NoteSheet(
        heading: 'Request changes',
        prompt: 'Tell your studio what needs to change in “${doc.name}”.',
        hint: 'Clause 4 mentions the wrong handover date.',
      ),
    );
    if (note == null || note.isEmpty || !mounted) return;
    await _decide(docs, doc, 'CHANGES_REQUESTED', note);
  }

  void _preview(ProjectDocument doc) {
    if (!doc.isImage || (doc.fileUrl ?? '').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('This file type can be viewed on the web portal.'),
      ));
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => _DocumentViewer(title: doc.name, path: doc.fileUrl!),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text('Documents', style: display(18)),
      ),
      body: FutureBuilder<List<ProjectDocument>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const LoadingView(message: 'Loading your documents');
          }
          if (snap.hasError || !snap.hasData) {
            return ErrorView(
              snap.error?.toString() ?? "Couldn't load your documents",
              onRetry: _refresh,
            );
          }
          final docs = snap.data!;
          return RefreshIndicator(
            onRefresh: _refresh,
            color: terra,
            child: docs.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 60),
                      EmptyState(
                        icon: Icons.folder_open_outlined,
                        title: 'No documents yet',
                        message: 'Project files, agreements and handover '
                            'records will appear here.',
                      ),
                    ],
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    itemCount: docs.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 14),
                    itemBuilder: (context, i) => _DocumentCard(
                      doc: docs[i],
                      busy: _busyId == docs[i].id,
                      onPreview: () => _preview(docs[i]),
                      onAccept: () => _accept(docs, docs[i]),
                      onRequestChanges: () => _requestChanges(docs, docs[i]),
                    ),
                  ),
          );
        },
      ),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  final ProjectDocument doc;
  final bool busy;
  final VoidCallback onPreview;
  final VoidCallback onAccept;
  final VoidCallback onRequestChanges;

  const _DocumentCard({
    required this.doc,
    required this.busy,
    required this.onPreview,
    required this.onAccept,
    required this.onRequestChanges,
  });

  @override
  Widget build(BuildContext context) {
    final meta = [
      statusLabel(doc.type),
      if (doc.createdAt != null) formatDate(doc.createdAt),
    ].join(' · ');

    return SectionCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: onPreview,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    height: 56,
                    width: 56,
                    child: doc.isImage && (doc.fileUrl ?? '').isNotEmpty
                        ? PrivateDrawingImage(doc.fileUrl!)
                        : Container(
                            color: surfaceTint,
                            child: const Icon(Icons.description_outlined,
                                size: 24, color: terra),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${doc.name} · V${doc.revisionNumber}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: display(15),
                    ),
                    const SizedBox(height: 4),
                    Text(meta, style: bodyText(12.5, color: inkFaint)),
                    const SizedBox(height: 8),
                    StatusPill(
                      doc.status,
                      label: doc.status == 'SHARED' && doc.needsDecision
                          ? 'Awaiting your review'
                          : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (doc.supersededAt != null) ...[
            const SizedBox(height: 10),
            Text('Previous version — a newer one has been shared.',
                style: bodyText(12.5, color: inkFaint)),
          ],
          if (doc.decidedAt != null) ...[
            const SizedBox(height: 10),
            Text(
              '${statusLabel(doc.status)}'
              '${doc.decidedByName == null ? '' : ' by ${doc.decidedByName}'}'
              ' on ${formatDate(doc.decidedAt)}',
              style: bodyText(12.5, color: inkMuted),
            ),
          ],
          if ((doc.feedback ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(doc.feedback!, style: bodyText(13, color: ink)),
          ],
          if (doc.needsDecision) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlineButton(
                    label: 'Request changes',
                    onPressed: busy ? null : onRequestChanges,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PrimaryButton(
                    label: 'Accept',
                    busy: busy,
                    onPressed: onAccept,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Full-screen zoomable preview for image documents.
class _DocumentViewer extends StatelessWidget {
  final String title;
  final String path;
  const _DocumentViewer({required this.title, required this.path});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: bg,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: Text(title, style: display(16), overflow: TextOverflow.ellipsis),
        ),
        body: InteractiveViewer(
          maxScale: 5,
          child: Center(child: PrivateDrawingImage(path, fit: BoxFit.contain)),
        ),
      );
}
