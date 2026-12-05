import 'package:flutter/material.dart';

import '../api.dart';
import '../market.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

/// Proposal detail — MOBILE_APP.md §3j.

const _categoryLabels = {
  'DESIGN_FEES': 'Design fees',
  'MATERIALS': 'Materials & finishes',
  'LABOUR': 'Labour',
  'PROJECT_MANAGEMENT': 'Execution & management',
};

const _approvalNote =
    'Approving this proposal locks your design brief and moves your project toward '
    'procurement and kickoff. Any subsequent changes may affect timelines.';

/// Quote pill wording — shared with the list. `APPROVED` stays "Approved"
/// here; the drawing-flavoured `statusLabel` reads it as awaiting the customer.
String quoteStatusLabel(String status) => switch (status.toUpperCase()) {
  'SENT' => 'Awaiting review',
  'APPROVED' => 'Approved',
  _ => statusLabel(status),
};

/// "Version 2 · sent 12 Mar 2026" — shared with the list.
String quoteMeta(Quote quote) {
  final at = quote.sentAt ?? quote.createdAt;
  return 'Version ${quote.version}${at == null ? '' : ' · sent ${formatDate(at)}'}';
}

String _qty(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : '$value';

/// Fixed category order first, then anything the backend adds later.
Map<String, List<QuoteItem>> _grouped(List<QuoteItem> items) {
  final out = <String, List<QuoteItem>>{};
  for (final key in _categoryLabels.keys) {
    final matched = items.where((i) => i.category == key).toList();
    if (matched.isNotEmpty) out[key] = matched;
  }
  for (final item in items) {
    if (!_categoryLabels.containsKey(item.category)) {
      out.putIfAbsent(item.category, () => []).add(item);
    }
  }
  return out;
}

class ProposalDetailScreen extends StatefulWidget {
  final Quote quote;
  const ProposalDetailScreen(this.quote, {super.key});

  @override
  State<ProposalDetailScreen> createState() => _ProposalDetailScreenState();
}

class _ProposalDetailScreenState extends State<ProposalDetailScreen> {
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

  late Quote _quote = widget.quote;
  bool _busy = false;

  Future<void> _decide(String decision, [String? comment, bool? earlyStart]) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    if (_busy) return;
    try {
      _ensureScope();
      setState(() { _busy = true; });
      final updated = await Api.decideQuote(_quote.id, decision, comment, earlyStart);
      if (!mounted) return;
      setState(() {
        _quote = updated;
        _busy = false;
      });
      navigator.pop(true);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            decision == 'APPROVED'
                ? 'Proposal approved — your designer has been notified.'
                : 'Change request sent to your designer.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() { _busy = false; });
      messenger.showSnackBar(SnackBar(content: Text(userMessage(e))));
    }
  }

  Future<void> _requestChanges() async {
    final note = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
        ),
        child: const _ChangesSheet(),
      ),
    );
    if (note == null || !mounted) return;
    await _decide('CHANGES_REQUESTED', note);
  }

  Future<void> _approve() async {
    // Where the market gives a right to cancel, say so before approving and
    // record whether work may start inside that window.
    final window = market.canCancel;
    var earlyStart = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          title: const Text('Approve this proposal?'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              'You are approving “${_quote.title}” at ${market.money(_quote.total)}. '
              'Your designer is notified straight away and the project moves toward procurement.',
            ),
            if (window) ...[
              const SizedBox(height: 12),
              Text('You can cancel for ${market.cancelDays} days after approving.',
                  style: bodyText(14, color: ink, weight: FontWeight.w600)),
              CheckboxListTile(
                value: earlyStart,
                onChanged: (v) => setDialog(() { earlyStart = v ?? false; }),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text('Start work now, before the ${market.cancelDays} days end', style: bodyText(14, color: ink)),
                subtitle: Text('If you then cancel, you pay only for work already done.', style: bodyText(12.5)),
              ),
            ],
          ]),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                'Cancel',
                style: bodyText(15, color: inkMuted, weight: FontWeight.w600),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Approve'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    await _decide('APPROVED', null, window ? earlyStart : null);
  }

  @override
  Widget build(BuildContext context) {
    final groups = _grouped(_quote.items);
    final sent = _quote.status.toUpperCase() == 'SENT';

    return Scaffold(
      appBar: AppBar(title: const Text('Proposal')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Text(_quote.title, style: display(26, height: 1.18)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: Text(quoteMeta(_quote), style: bodyText(13))),
              const SizedBox(width: 10),
              StatusPill(_quote.status, label: quoteStatusLabel(_quote.status)),
            ],
          ),
          if (_quote.validUntil != null) ...[
            const SizedBox(height: 6),
            Text(
              'Valid until ${formatDate(_quote.validUntil)}',
              style: bodyText(12.5, color: inkFaint),
            ),
          ],
          const SizedBox(height: 22),
          if (groups.isEmpty)
            SectionCard(
              child: Text(
                'No line items on this proposal yet.',
                style: bodyText(14),
              ),
            ),
          for (final entry in groups.entries) ...[
            _ItemGroup(
              label: _categoryLabels[entry.key] ?? statusLabel(entry.key),
              items: entry.value,
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 8),
          SectionCard(
            tinted: true,
            child: Column(
              children: [
                _TotalRow('Subtotal', _quote.subtotal),
                const SizedBox(height: 10),
                _TotalRow('Applicable GST', _quote.gst),
                const SizedBox(height: 14),
                const Divider(height: 1, color: Color(0xFFF0D9CE)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Grand total',
                        style: bodyText(
                          14,
                          color: ink,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                    MoneyText(_quote.total, size: 26),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: inkFaint,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _approvalNote,
                  style: bodyText(12.5, color: inkFaint),
                ),
              ),
            ],
          ),
          if (!sent) ...[const SizedBox(height: 20), _DecisionCard(_quote)],
        ],
      ),
      bottomNavigationBar: sent
          ? Container(
              decoration: const BoxDecoration(
                color: surface,
                border: Border(top: hairline),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: DecisionButtons(
                    secondary: OutlineButton(
                      label: 'Request changes',
                      onPressed: _busy ? null : _requestChanges,
                    ),
                    primary: PrimaryButton(
                      label: 'Approve proposal',
                      busy: _busy,
                      onPressed: _approve,
                    ),
                  ),
                ),
              ),
            )
          : null,
    );
  }
}

class _ItemGroup extends StatelessWidget {
  final String label;
  final List<QuoteItem> items;
  const _ItemGroup({required this.label, required this.items});

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MicroLabel(label),
        const SizedBox(height: 14),
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      items[i].description,
                      style: bodyText(14, color: ink, weight: FontWeight.w500),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_qty(items[i].qty)} × ${formatMoney(items[i].rate)} · '
                      'GST ${items[i].gstPct}%',
                      style: bodyText(12, color: inkFaint),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              MoneyText(items[i].lineTotal, size: 14.5),
            ],
          ),
        ],
      ],
    ),
  );
}

class _TotalRow extends StatelessWidget {
  final String label;
  final double amount;
  const _TotalRow(this.label, this.amount);

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(label, style: bodyText(13.5))),
      Text(
        formatMoney(amount),
        style: bodyText(14, color: ink, weight: FontWeight.w600),
      ),
    ],
  );
}

class _DecisionCard extends StatelessWidget {
  final Quote quote;
  const _DecisionCard(this.quote);

  @override
  Widget build(BuildContext context) {
    final status = quote.status.toUpperCase();
    final on = quote.decidedAt == null
        ? ''
        : ' on ${formatDate(quote.decidedAt)}';
    final (icon, headline) = switch (status) {
      'APPROVED' => (
        Icons.check_circle_rounded,
        'You approved this proposal$on.',
      ),
      'CHANGES_REQUESTED' => (
        Icons.edit_note_rounded,
        'You requested changes$on.',
      ),
      _ => (Icons.drafts_outlined, 'This proposal has not been sent yet.'),
    };
    final comment = quote.customerComment;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: statusColor(status)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  headline,
                  style: bodyText(14, color: ink, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
          if (comment != null && comment.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('“$comment”', style: bodyText(13.5, style: FontStyle.italic)),
          ],
        ],
      ),
    );
  }
}

class _ChangesSheet extends StatefulWidget {
  const _ChangesSheet();

  @override
  State<_ChangesSheet> createState() => _ChangesSheetState();
}

class _ChangesSheetState extends State<_ChangesSheet> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Request changes', style: display(21)),
          const SizedBox(height: 8),
          Text(
            'Tell your designer what needs to move — scope, quantities or pricing.',
            style: bodyText(13.5),
          ),
          const SizedBox(height: 18),
          LabeledField(
            'Your note',
            child: TextField(
              controller: _note,
              autofocus: true,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'e.g. Can we drop the false ceiling in the study?',
              ),
            ),
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            label: 'Send request',
            onPressed: _note.text.trim().isEmpty
                ? null
                : () => Navigator.of(context).pop(_note.text.trim()),
          ),
        ],
      ),
    ),
  );
}
