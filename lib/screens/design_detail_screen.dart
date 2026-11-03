import 'dart:math';

import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

/// Drawing preview with a graceful fallback: uploads can be PDFs or missing
/// altogether, and neither should leave a broken-image box on the screen.
class DrawingImage extends StatelessWidget {
  final String? path;
  const DrawingImage(this.path, {super.key});

  static Widget _placeholder([IconData icon = Icons.architecture_rounded]) =>
      Container(
        color: surfaceTint,
        alignment: Alignment.center,
        child: Icon(icon, size: 30, color: terra.withValues(alpha: 0.45)),
      );

  @override
  Widget build(BuildContext context) {
    if ((path ?? '').startsWith('/api/documents/')) {
      return PrivateDrawingImage(path!);
    }
    final url = fileUrl(path);
    if (url.isEmpty) return _placeholder();
    return Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) =>
          _placeholder(Icons.image_not_supported_outlined),
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : Container(color: surfaceTint),
    );
  }
}

class DesignDetailScreen extends StatefulWidget {
  final Drawing drawing;
  const DesignDetailScreen(this.drawing, {super.key});

  @override
  State<DesignDetailScreen> createState() => _DesignDetailScreenState();
}

class _DesignDetailScreenState extends State<DesignDetailScreen> {
  final int? _leadId = Api.selectedLeadId.value;
  final int _session = Api.sessionVersion;
  final int _generation = Api.projectGeneration;

  void _ensureScope() {
    if (_leadId != Api.selectedLeadId.value ||
        _session != Api.sessionVersion ||
        _generation != Api.projectGeneration) {
      throw ApiException(
        'Your project changed. Reopen this document to continue.',
        0,
      );
    }
  }

  late Drawing _drawing = widget.drawing;
  bool _busy = false;

  /// Runs the real approval endpoints and re-renders with the returned
  /// drawing, so the new status (FINAL / WIP) shows immediately.
  Future<void> _decide(Future<Drawing> Function() action, String toast) async {
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      _ensureScope();
      if (_drawing.leadId != null && _drawing.leadId != _leadId) {
        throw ApiException('This drawing belongs to a different project.', 404);
      }
      setState(() {
        _busy = true;
      });
      final updated = await action();
      if (!mounted) return;
      setState(() {
        _drawing = updated;
        _busy = false;
      });
      messenger.showSnackBar(SnackBar(content: Text(toast)));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
      });
      messenger.showSnackBar(SnackBar(content: Text(userMessage(e))));
    }
  }

  Future<void> _requestChanges() async {
    final note = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => NoteSheet(
        heading: 'Request changes',
        prompt: 'Tell your designer what to rework on “${_drawing.title}”.',
        hint: 'The wardrobe wall feels heavy — could we lighten it?',
      ),
    );
    if (note == null || note.isEmpty) return;
    await _decide(
      () => Api.requestDrawingChanges(_drawing.id, note),
      'Sent back to the studio for rework.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _drawing;
    final chips = [
      if ((d.spaceLabel ?? '').isNotEmpty) d.spaceLabel!,
      if ((d.floorLabel ?? '').isNotEmpty) d.floorLabel!,
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text('Design', style: display(18)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          ClipRRect(
            borderRadius: cardRadius,
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: DrawingImage(d.fileUrl),
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final chip in chips)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: const BoxDecoration(
                    color: surfaceTint,
                    borderRadius: pillRadius,
                  ),
                  child: Text(
                    chip,
                    style: microStyle(color: terra, weight: FontWeight.w700),
                  ),
                ),
              if (d.sharedAt != null)
                Text(
                  'shared ${formatDate(d.sharedAt)}',
                  style: bodyText(12.5, color: inkFaint),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '${d.title} · V${d.revisionNumber}',
            style: display(24, height: 1.2),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              StatusPill(d.status),
              if (d.status == 'FINAL' && d.customerApprovedAt != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Approved by you on ${formatDate(d.customerApprovedAt)}',
                    style: bodyText(12.5, color: good, weight: FontWeight.w600),
                  ),
                ),
              ] else if (d.approvedAt != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Approved ${formatDate(d.approvedAt)}'
                    '${d.approvedByName == null ? '' : ' by ${d.approvedByName}'}',
                    style: bodyText(12.5, color: inkFaint),
                  ),
                ),
              ],
            ],
          ),
          if ((d.notes ?? '').isNotEmpty) ...[
            const SizedBox(height: 20),
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      InitialsAvatar(d.uploadedByName ?? 'BeSpoke', radius: 17),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              d.uploadedByName ?? 'Your studio',
                              style: display(15),
                            ),
                            const SizedBox(height: 3),
                            const MicroLabel("Designer's note"),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    d.notes!,
                    style: bodyText(14, style: FontStyle.italic, color: ink),
                  ),
                ],
              ),
            ),
          ],
          if ((d.rejectionReason ?? '').isNotEmpty) ...[
            const SizedBox(height: 16),
            SectionCard(
              background: warnSoft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MicroLabel('Changes requested', color: warn),
                  const SizedBox(height: 8),
                  Text(d.rejectionReason!, style: bodyText(13.5, color: ink)),
                ],
              ),
            ),
          ],
          // APPROVED = through studio review, now awaiting the customer.
          if (d.supersededAt != null) ...[
            const SizedBox(height: 16),
            Text(
              'Previous version — your feedback and approval are preserved.',
              style: bodyText(13, color: inkFaint),
            ),
          ],
          if (d.status == 'APPROVED' && d.supersededAt == null) ...[
            const SizedBox(height: 24),
            DecisionButtons(
              secondary: OutlineButton(
                label: 'Request changes',
                onPressed: _busy ? null : _requestChanges,
              ),
              primary: PrimaryButton(
                label: 'Approve design',
                busy: _busy,
                onPressed: () => _decide(
                  () => Api.approveDrawing(d.id),
                  'Design approved — it is now final.',
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Approving locks this drawing as final.',
              textAlign: TextAlign.center,
              style: bodyText(12, color: inkFaint),
            ),
          ],
        ],
      ),
    );
  }
}

/// Bottom sheet asking for one free-text note — pops with the trimmed text.
/// Shared with the brief screen's "Raise a request".
class NoteSheet extends StatefulWidget {
  final String heading;
  final String prompt;
  final String hint;
  final String cta;
  const NoteSheet({
    super.key,
    required this.heading,
    required this.prompt,
    required this.hint,
    this.cta = 'Send request',
  });

  @override
  State<NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<NoteSheet> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        22,
        20,
        22 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.heading, style: display(20)),
          const SizedBox(height: 8),
          Text(widget.prompt, style: bodyText(14)),
          const SizedBox(height: 18),
          TextField(
            controller: _note,
            autofocus: true,
            maxLines: 4,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(hintText: widget.hint),
          ),
          const SizedBox(height: 18),
          ListenableBuilder(
            listenable: _note,
            builder: (context, _) => PrimaryButton(
              label: widget.cta,
              onPressed: _note.text.trim().isEmpty
                  ? null
                  : () => Navigator.of(context).pop(_note.text.trim()),
            ),
          ),
        ],
      ),
    );
  }
}

class PrivateDrawingImage extends StatefulWidget {
  final String path;
  final BoxFit fit;
  const PrivateDrawingImage(this.path, {super.key, this.fit = BoxFit.cover});
  @override
  State<PrivateDrawingImage> createState() => _PrivateDrawingImageState();
}

class _PrivateDrawingImageState extends State<PrivateDrawingImage> {
  late var future = Api.privateFile(widget.path);
  @override
  void didUpdateWidget(covariant PrivateDrawingImage old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) future = Api.privateFile(widget.path);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Center(
          child: IconButton(
            tooltip: 'Retry preview',
            onPressed: () => setState(() {
              future = Api.privateFile(widget.path);
            }),
            icon: const Icon(Icons.refresh_rounded, color: terra),
          ),
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      // Decode near display size so a 56px thumbnail never holds a full-res scan.
      // ponytail: longest box side; very wide panoramas in a cover box go slightly soft.
      return LayoutBuilder(
        builder: (context, box) {
          final side = [
            box.maxWidth,
            box.maxHeight,
          ].where((v) => v.isFinite).fold(0.0, max);
          return Image.memory(
            snapshot.data!,
            fit: widget.fit,
            cacheWidth: side > 0
                ? (side * MediaQuery.devicePixelRatioOf(context)).round()
                : null,
          );
        },
      );
    },
  );
}
