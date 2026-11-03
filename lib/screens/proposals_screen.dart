import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'proposal_detail_screen.dart';

/// Proposal list — MOBILE_APP.md §3j. Pushed, not a tab.
class ProposalsScreen extends StatefulWidget {
  const ProposalsScreen({super.key});

  @override
  State<ProposalsScreen> createState() => _ProposalsScreenState();
}

class _ProposalsScreenState extends State<ProposalsScreen> {
  late Future<List<Quote>> _future = Api.quotes();

  void _reload() => setState(() { _future = Api.quotes(); });

  Future<void> _open(Quote quote) async {
    final decided = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ProposalDetailScreen(quote)),
    );
    if (decided == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('BOQ / Quotation')),
      body: RefreshIndicator(
        color: terra,
        onRefresh: () async {
          _reload();
          try {
            await _future;
          } catch (_) {
            // the FutureBuilder renders the error
          }
        },
        child: FutureBuilder<List<Quote>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return _scroll(const [SizedBox(height: 380, child: LoadingView())]);
            }
            if (snap.hasError) {
              return _scroll([
                SizedBox(height: 380, child: ErrorView(userMessage(snap.error), onRetry: _reload)),
              ]);
            }
            final quotes = snap.data ?? const <Quote>[];
            if (quotes.isEmpty) {
              return _scroll(const [
                SizedBox(
                  height: 420,
                  child: EmptyState(
                    icon: Icons.description_outlined,
                    title: 'No proposals yet',
                    message:
                        'Your designer sends a line-item proposal once the brief is settled.',
                  ),
                ),
              ]);
            }
            return _scroll([
              for (final quote in quotes) ...[
                _QuoteCard(quote, onTap: () => _open(quote)),
                const SizedBox(height: 12),
              ],
            ]);
          },
        ),
      ),
    );
  }

  Widget _scroll(List<Widget> children) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: children,
      );
}

class _QuoteCard extends StatelessWidget {
  final Quote quote;
  final VoidCallback onTap;
  const _QuoteCard(this.quote, {required this.onTap});

  @override
  Widget build(BuildContext context) => SectionCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(quote.title, style: display(17, height: 1.25))),
                const SizedBox(width: 10),
                StatusPill(quote.status, label: quoteStatusLabel(quote.status)),
              ],
            ),
            const SizedBox(height: 7),
            Text(quoteMeta(quote), style: bodyText(12.5)),
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(child: MicroLabel('Total')),
                MoneyText(quote.total, size: 19),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right_rounded, size: 20, color: inkFaint),
              ],
            ),
          ],
        ),
      );
}
