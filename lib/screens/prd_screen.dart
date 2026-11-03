import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/native.dart';
import '../widgets/widgets.dart';
import 'brief_screen.dart' show prettyValue;

DateTime? _instant(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;

/// Requirements & specifications (PRD). Approval is its own endpoint —
/// never the brief's `/approve`.
class PrdScreen extends StatefulWidget {
  final int leadId;
  const PrdScreen({super.key, required this.leadId});

  @override
  State<PrdScreen> createState() => _PrdScreenState();
}

class _PrdScreenState extends State<PrdScreen> {
  late Future<RequirementForm?> _future = Api.requirementForm(leadId: widget.leadId);
  bool _busy = false;

  Future<void> _approve() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Approve the PRD?'),
        content: const Text(
          'This confirms the specifications document is correct. '
          'Your studio will use it as the basis for drawings and quotes.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Not yet')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Approve')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() { _busy = true; });
    try {
      await Api.approvePrd(leadId: widget.leadId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PRD approved')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(userMessage(e))));
    } finally {
      // Always reload canonical state — 409 means someone already decided.
      if (mounted) {
        setState(() {
          _busy = false;
          _future = Api.requirementForm(leadId: widget.leadId);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My PRD')),
    body: FutureBuilder<RequirementForm?>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const LoadingView(message: 'Loading PRD');
        }
        if (snap.hasError) {
          return ErrorView(userMessage(snap.error), onRetry: () => setState(() {
            _future = Api.requirementForm(leadId: widget.leadId);
          }));
        }
        final form = snap.data;
        final sent = _instant(form?.raw['prdSentForReviewAt']);
        final approved = _instant(form?.raw['prdApprovedAt']);
        if (form == null || sent == null) {
          return const EmptyState(
            icon: Icons.fact_check_outlined,
            title: 'PRD not shared yet',
            message: 'Your studio prepares the specifications document after your brief is approved.',
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            SectionCard(
              tinted: approved == null,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          approved == null ? 'Awaiting your approval' : 'Approved',
                          style: display(18),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          approved == null
                              ? 'Shared ${formatDate(sent)}'
                              : 'You approved this on ${formatDate(approved)}',
                          style: bodyText(13),
                        ),
                      ],
                    ),
                  ),
                  StatusPill(approved == null ? 'PENDING_APPROVAL' : 'APPROVED',
                      label: approved == null ? 'Review' : 'Approved'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SectionCard(
              onTap: () => openPrivatePdf(context, 'PRD', '/api/my/requirement-form/pdf'),
              child: Row(
                children: [
                  const Icon(Icons.picture_as_pdf_outlined, color: terra),
                  const SizedBox(width: 14),
                  Expanded(child: Text('Read the full PRD', style: display(15.5))),
                  const Icon(Icons.chevron_right_rounded, color: inkFaint),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SectionCard(
              title: 'Key specs',
              child: Column(
                children: [
                  for (final (label, value) in [
                    ('Space', form.spaceType),
                    ('Project type', form.projectType),
                    ('Area', form.totalAreaSqft == null ? null : '${form.totalAreaSqft} sq ft'),
                    ('Scope', form.scopeOfWork),
                    ('Style', form.preferredStyle),
                    ('Rooms', form.rooms.isEmpty ? null : '${form.rooms.length}'),
                  ])
                    if (value != null && value.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(width: 110, child: Text(label, style: bodyText(13))),
                            Expanded(
                              child: Text(prettyValue(value),
                                  style: bodyText(13.5, color: ink, weight: FontWeight.w500)),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
            if (approved == null) ...[
              const SizedBox(height: 24),
              PrimaryButton(
                label: 'Approve PRD',
                busy: _busy,
                onPressed: _approve,
              ),
            ],
          ],
        );
      },
    ),
  );
}
