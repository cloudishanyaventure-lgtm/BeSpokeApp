import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});
  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  late Future<List<Map<String, dynamic>>> orders = Api.orders();
  Future<void> refresh() async {
    setState(() {
      orders = Api.orders();
    });
    try {
      await orders;
    } catch (_) {
      /* FutureBuilder shows retry. */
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
                Card(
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
                        const SizedBox(height: 8),
                        Text(
                          (order['status'] ?? '').toString().replaceAll(
                            '_',
                            ' ',
                          ),
                          style: const TextStyle(
                            color: terra,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Divider(height: 24),
                        for (final item in order['items'] as List? ?? [])
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Text(
                              '${item['qty']} × ${item['name']} · ${formatMoney(item['price'] as num?)} each',
                            ),
                          ),
                        const SizedBox(height: 12),
                        Text(
                          'Total ${formatMoney(order['total'] as num?)}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Deliver to: ${order['shippingAddress']}',
                          style: bodyText(12),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}
