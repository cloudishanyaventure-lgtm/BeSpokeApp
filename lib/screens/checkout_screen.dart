import 'dart:math';
import 'package:flutter/material.dart';
import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'orders_screen.dart';

/// One product per native checkout; the server owns price and vendor eligibility.
class CheckoutScreen extends StatefulWidget {
  final Product product;
  final Future<List<Map<String, dynamic>>> Function(Map<String, dynamic>) place;
  const CheckoutScreen({
    super.key,
    required this.product,
    this.place = Api.placeOrder,
  });
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final form = GlobalKey<FormState>();
  final address = TextEditingController(), phone = TextEditingController();
  int qty = 1;
  bool busy = false;
  String? error, key, fingerprint;
  List<Map<String, dynamic>>? placed;
  @override
  void dispose() {
    address.dispose();
    phone.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    final next =
        '${widget.product.id}|$qty|${address.text.trim()}|${phone.text.trim()}';
    if (fingerprint != next) {
      fingerprint = next;
      final random = Random.secure();
      key = List.generate(
        24,
        (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.place({
        'items': [
          {'productId': widget.product.id, 'qty': qty},
        ],
        'shippingAddress': address.text.trim(),
        'phone': phone.text.trim(),
        'checkoutKey': key,
        'expectedTotal': double.parse(
          (widget.product.price * qty).toStringAsFixed(2),
        ),
      });
      if (mounted) setState(() => placed = result);
    } catch (e) {
      if (mounted) setState(() => error = userMessage(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Checkout')),
    body: placed != null ? _placed() : _form(),
  );

  Widget _placed() => SafeArea(
    child: ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: const BoxDecoration(
            color: goodSoft,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.check_rounded, color: good, size: 32),
        ),
        const SizedBox(height: 20),
        Text('Nearly home.', style: display(30)),
        const SizedBox(height: 6),
        Text(
          'Your order is with the vendor. You can follow it from My orders.',
          style: bodyText(14, color: inkMuted),
        ),
        const SizedBox(height: 20),
        for (final order in placed!)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SectionCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Order #${order['id']}', style: display(16)),
                        if (order['vendorName'] is String)
                          Text(
                            order['vendorName'] as String,
                            style: bodyText(13, color: inkMuted),
                          ),
                      ],
                    ),
                  ),
                  Text(formatMoney(order['total'] as num?), style: display(17)),
                ],
              ),
            ),
          ),
        const SizedBox(height: 14),
        PrimaryButton(
          label: 'Track my orders',
          onPressed: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const OrdersScreen()),
          ),
        ),
      ],
    ),
  );

  Widget _form() => Form(
    key: form,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Text(widget.product.name, style: display(26)),
        const SizedBox(height: 4),
        Text(
          widget.product.vendor?.name ?? 'Vendor order',
          style: bodyText(13, color: inkMuted),
        ),
        const SizedBox(height: 20),
        SectionCard(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Quantity', style: bodyText(14.5, color: ink)),
                  ),
                  IconButton(
                    tooltip: 'Decrease quantity',
                    onPressed: busy || qty <= 1
                        ? null
                        : () => setState(() => qty--),
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  SizedBox(
                    width: 28,
                    child: Text(
                      '$qty',
                      textAlign: TextAlign.center,
                      style: display(18),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Increase quantity',
                    onPressed: busy || qty >= 99
                        ? null
                        : () => setState(() => qty++),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
              const Divider(height: 20),
              Row(
                children: [
                  Expanded(
                    child: Text('Total', style: bodyText(14.5, color: ink)),
                  ),
                  Text(
                    formatMoney(widget.product.price * qty),
                    style: display(22),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        LabeledField(
          'DELIVERY ADDRESS',
          child: TextFormField(
            controller: address,
            enabled: !busy,
            maxLength: 500,
            minLines: 3,
            maxLines: 5,
            validator: (v) => v == null || v.trim().isEmpty
                ? 'Enter your delivery address'
                : null,
          ),
        ),
        const SizedBox(height: 12),
        LabeledField(
          'CONTACT PHONE',
          child: TextFormField(
            controller: phone,
            enabled: !busy,
            maxLength: 30,
            keyboardType: TextInputType.phone,
            validator: (v) => v == null || v.trim().length < 7
                ? 'Enter a contact number'
                : null,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'This places an order with the vendor. No online payment is collected here.',
          style: bodyText(13, color: inkMuted),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(error!, style: bodyText(13.5, color: bad)),
          ),
        const SizedBox(height: 22),
        PrimaryButton(label: 'Place order', busy: busy, onPressed: submit),
      ],
    ),
  );
}
