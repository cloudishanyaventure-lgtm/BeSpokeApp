import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

/// Payment ledger — MOBILE_APP.md §3g. Read-only: there is no gateway, the
/// team records payments, so there is deliberately no "Pay outstanding" button.

const _ledgerNote = 'Payments are recorded by our team — this ledger updates as '
    "they're received. Please allow 24–48 hours for bank transfers to reflect.";

/// The pill wording the designs use (invoice `SENT` reads "Unpaid").
String _invoiceLabel(String status) => switch (status.toUpperCase()) {
      'SENT' => 'Unpaid',
      'PARTIALLY_PAID' => 'Partially paid',
      'PAID' => 'Paid',
      'OVERDUE' => 'Overdue',
      _ => statusLabel(status),
    };

/// PaymentMode.java — acronyms keep their case.
String _modeLabel(String mode) => switch (mode.toUpperCase()) {
      'UPI' => 'UPI',
      'NEFT' => 'NEFT',
      'RTGS' => 'RTGS',
      'CHEQUE' => 'Cheque',
      'CASH' => 'Cash',
      _ => statusLabel(mode),
    };

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  late Future<List<Invoice>> _future = Api.invoices();

  void _reload() => setState(() { _future = Api.invoices(); });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: terra,
      onRefresh: () async {
        _reload();
        try {
          await _future;
        } catch (_) {
          // the FutureBuilder renders the error
        }
      },
      child: FutureBuilder<List<Invoice>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return _scroll(const [SizedBox(height: 320, child: LoadingView())]);
          }
          if (snap.hasError) {
            return _scroll([
              SizedBox(
                height: 320,
                child: ErrorView(userMessage(snap.error), onRetry: _reload),
              ),
            ]);
          }
          final invoices = snap.data ?? const <Invoice>[];
          if (invoices.isEmpty) {
            return _scroll(const [
              SizedBox(
                height: 380,
                child: EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'No invoices yet',
                  message: 'Your ledger opens once the first milestone is billed.',
                ),
              ),
              _LedgerNote(),
            ]);
          }

          var total = 0.0, paid = 0.0, balance = 0.0;
          for (final inv in invoices) {
            total += inv.total;
            paid += inv.paid;
            balance += inv.balance;
          }

          return _scroll([
            Row(
              children: [
                Expanded(child: _Tile('Total', total)),
                const SizedBox(width: 10),
                Expanded(child: _Tile('Paid', paid, color: good)),
                const SizedBox(width: 10),
                Expanded(
                  child: _Tile('Balance', balance, color: balance.round() > 0 ? terra : ink),
                ),
              ],
            ),
            const SizedBox(height: 26),
            const MicroLabel('Active invoices'),
            const SizedBox(height: 12),
            for (final invoice in invoices) ...[
              _InvoiceCard(invoice),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 8),
            const _LedgerNote(),
          ]);
        },
      ),
    );
  }

  Widget _scroll(List<Widget> children) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
        children: children,
      );
}

class _Tile extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;
  const _Tile(this.label, this.amount, {this.color = ink});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(13, 14, 13, 15),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: cardRadius,
          border: Border.all(color: line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MicroLabel(label),
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: MoneyText(amount, size: 17, color: color),
            ),
          ],
        ),
      );
}

class _InvoiceCard extends StatefulWidget {
  final Invoice invoice;
  const _InvoiceCard(this.invoice);

  @override
  State<_InvoiceCard> createState() => _InvoiceCardState();
}

class _InvoiceCardState extends State<_InvoiceCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final inv = widget.invoice;
    final subtitle = [
      if (inv.number != null && inv.number!.isNotEmpty) inv.number!,
      if ((inv.milestoneTitle ?? inv.projectName)?.isNotEmpty ?? false)
        (inv.milestoneTitle ?? inv.projectName)!,
    ].join(' · ');
    final dueColor = inv.overdue ? bad : inkMuted;

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (subtitle.isNotEmpty) ...[
                      MicroLabel(subtitle),
                      const SizedBox(height: 7),
                    ],
                    Text(inv.title, style: display(17, height: 1.25)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              StatusPill(inv.status, label: _invoiceLabel(inv.status)),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: pillRadius,
            child: LinearProgressIndicator(
              value: inv.progress,
              minHeight: 7,
              backgroundColor: line,
              color: inv.balance.round() <= 0 ? good : (inv.overdue ? bad : terra),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              MoneyText(inv.paid, size: 14),
              Expanded(
                child: Text(
                  ' / ${formatMoney(inv.total)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: bodyText(13, color: inkFaint),
                ),
              ),
              const SizedBox(width: 8),
              if (inv.balance.round() > 0)
                Text(
                  '${formatMoney(inv.balance)} due',
                  style: bodyText(12.5, color: dueColor, weight: FontWeight.w600),
                ),
            ],
          ),
          if (inv.dueDate != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.event_outlined, size: 15, color: dueColor),
                const SizedBox(width: 7),
                Text(
                  'Due ${formatDate(inv.dueDate)}${inv.overdue ? ' (Overdue)' : ''}',
                  style: bodyText(
                    12.5,
                    color: dueColor,
                    weight: inv.overdue ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ],
          if (inv.payments.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Divider(height: 1),
            InkWell(
              onTap: () => setState(() { _open = !_open; }),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Row(
                  children: [
                    Text(
                      'Payment history',
                      style: bodyText(13.5, color: ink, weight: FontWeight.w600),
                    ),
                    const SizedBox(width: 6),
                    Text('(${inv.payments.length})',
                        style: bodyText(13, color: inkFaint)),
                    const Spacer(),
                    Icon(
                      _open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                      size: 20,
                      color: inkMuted,
                    ),
                  ],
                ),
              ),
            ),
            if (_open)
              for (final payment in inv.payments) _PaymentRow(payment),
          ],
        ],
      ),
    );
  }
}

class _PaymentRow extends StatelessWidget {
  final Payment payment;
  const _PaymentRow(this.payment);

  @override
  Widget build(BuildContext context) {
    final detail = [
      _modeLabel(payment.mode),
      if (payment.reference != null && payment.reference!.isNotEmpty)
        payment.reference!,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.check_circle_rounded, size: 15, color: good),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(detail, style: bodyText(12.5, color: inkMuted)),
                if (payment.paidAt != null)
                  Text(formatDate(payment.paidAt), style: bodyText(11.5, color: inkFaint)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          MoneyText(payment.amount, size: 14),
        ],
      ),
    );
  }
}

class _LedgerNote extends StatelessWidget {
  const _LedgerNote();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(Icons.shield_outlined, size: 16, color: inkFaint),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(_ledgerNote, style: bodyText(12, color: inkFaint))),
          ],
        ),
      );
}
