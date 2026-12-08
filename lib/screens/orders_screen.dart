import 'package:flutter/material.dart';
import '../api.dart';
import '../models.dart';
import '../shop_payment.dart';
import '../theme.dart';
import '../widgets/native.dart';
import '../widgets/widgets.dart';

const _steps = ['NEW', 'CONFIRMED', 'SHIPPED', 'DELIVERED'];
const _stepLabels = ['Placed', 'Confirmed', 'Shipped', 'Delivered'];

class OrdersScreen extends StatefulWidget {
  final Future<List<Map<String, dynamic>>> Function()? load;
  final Future<PayResult> Function(List<int> orderIds) pay;
  const OrdersScreen({super.key, this.load, this.pay = payShopOrders});
  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  late Future<List<Map<String, dynamic>>> orders = (widget.load ?? Api.orders)();
  int? paying;

  Future<void> refresh() async {
    setState(() {
      orders = (widget.load ?? Api.orders)();
    });
    try {
      await orders;
    } catch (_) {
      /* FutureBuilder shows retry. */
    }
  }

  /// Pay now: a new payment for the same order, never a new order.
  Future<void> pay(int id) async {
    if (paying != null) return;
    setState(() => paying = id);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await widget.pay([id]);
      messenger.showSnackBar(SnackBar(
        content: Text(switch (result) {
          PayResult.paid => 'Payment received. Your invoice is on its way to your email.',
          PayResult.pending => 'Waiting for your bank. It shows here as paid within a few minutes.',
          PayResult.failed => 'Payment not completed. Nothing was taken.',
        }),
      ));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(userMessage(e))));
    } finally {
      if (mounted) setState(() => paying = null);
      await refresh();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My orders')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: orders,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorView(userMessage(snapshot.error), onRetry: refresh);
        }
        if (!snapshot.hasData) {
          return const LoadingView(message: 'Loading your orders');
        }
        return RefreshIndicator(
          onRefresh: refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            children: [
              Text('Coming home to you.', style: display(28)),
              const SizedBox(height: 8),
              Text(
                'Follow each delivery from confirmation to your doorstep.',
                style: bodyText(13),
              ),
              if (snapshot.data!.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: EmptyState(
                    icon: Icons.local_shipping_outlined,
                    title: 'No orders yet',
                    message: 'Your orders will appear here once placed.',
                  ),
                ),
              for (final order in snapshot.data!)
                _OrderCard(
                  order,
                  paying: paying == (order['id'] as num?)?.toInt(),
                  onPay: paying == null ? () => pay((order['id'] as num).toInt()) : null,
                ),
            ],
          ),
        );
      },
    ),
  );
}

class _OrderCard extends StatelessWidget {
  final Map<String, dynamic> order;
  final bool paying;
  final VoidCallback? onPay;
  const _OrderCard(this.order, {required this.paying, required this.onPay});

  @override
  Widget build(BuildContext context) {
    final items = (order['items'] as List? ?? const []).cast<Map<String, dynamic>>();
    final status = (order['status'] ?? '').toString();
    final cancelled = status == 'CANCELLED';
    final invoice = order['invoiceNumber'] as String?;
    final paidAt = order['paidAt'] as String?;
    // Online payment is for Modular orders; vendor orders are settled with the vendor.
    final payable = paidAt == null && !cancelled && items.any((i) => i['shopCategory'] == 'Modular');
    final step = _steps.indexOf(status);
    return Card(
      margin: const EdgeInsets.only(top: 18),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Order #${order['id']}${order['vendorName'] is String ? ' · ${order['vendorName']}' : ''}',
              style: display(18),
            ),
            const SizedBox(height: 10),
            if (cancelled)
              Text('Cancelled', style: bodyText(13.5, color: bad, weight: FontWeight.w600))
            else if (step >= 0)
              _Steps(step)
            else
              Text(status.replaceAll('_', ' '), style: bodyText(13.5, color: terra, weight: FontWeight.w600)),
            const Divider(height: 24),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${item['qty']} × ${item['name']} · ${formatMoney(item['price'] as num?)} each'),
                    if (item['size'] is Map)
                      Text(
                        '${ModularSize.fromJson(item['size'] as Map<String, dynamic>).label}'
                        '${item['customSize'] == true ? ' · Custom size' : ' · Listed size'}',
                        style: bodyText(12.5, color: inkFaint),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Text(
              'Total ${formatMoney(order['total'] as num?)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if (paidAt != null)
              Text(
                ['Paid', ?invoice].join(' · '),
                style: bodyText(13, color: good, weight: FontWeight.w600),
              )
            else if (payable)
              Text('Not paid yet', style: bodyText(13, color: warn, weight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(
              'Deliver to: ${[order['shippingAddress'], order['city'], order['pincode']].whereType<String>().where((s) => s.isNotEmpty).join(', ')}',
              style: bodyText(12),
            ),
            if (payable || invoice != null) const SizedBox(height: 14),
            if (payable)
              PrimaryButton(
                label: 'Pay now · ${formatMoney(order['total'] as num?)}',
                busy: paying,
                onPressed: onPay,
              ),
            if (invoice != null)
              OutlineButton(
                label: 'Invoice $invoice',
                icon: Icons.receipt_long_outlined,
                onPressed: () => openPrivatePdf(context, 'Invoice $invoice', '/api/my/orders/${order['id']}/invoice'),
              ),
          ],
        ),
      ),
    );
  }
}

/// Placed → Confirmed → Shipped → Delivered, done steps in green.
class _Steps extends StatelessWidget {
  final int at;
  const _Steps(this.at);

  @override
  Widget build(BuildContext context) {
    Widget bar(bool show, bool done) =>
        Expanded(child: Container(height: 2, color: !show ? Colors.transparent : done ? good : line));
    // Four equal columns: a label never pushes the row wider than the card.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < _steps.length; i++)
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    bar(i > 0, i <= at),
                    Icon(
                      i <= at ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                      size: 18,
                      color: i <= at ? good : inkFaint,
                    ),
                    bar(i < _steps.length - 1, i + 1 <= at),
                  ],
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _stepLabels[i],
                    style: bodyText(11, color: i <= at ? ink : inkFaint, weight: i == at ? FontWeight.w700 : FontWeight.w400),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
