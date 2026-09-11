import 'dart:math';
import 'package:flutter/material.dart';
import '../api.dart';
import '../models.dart';
import '../theme.dart';
import 'orders_screen.dart';

/// One product per native checkout; the server owns price and vendor eligibility.
class CheckoutScreen extends StatefulWidget {
  final Product product;
  final Future<List<Map<String, dynamic>>> Function(Map<String, dynamic>) place;
  const CheckoutScreen({super.key, required this.product, this.place = Api.placeOrder});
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
  void dispose() { address.dispose(); phone.dispose(); super.dispose(); }
  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    final next = '${widget.product.id}|$qty|${address.text.trim()}|${phone.text.trim()}';
    if (fingerprint != next) {
      fingerprint = next;
      final random = Random.secure();
      key = List.generate(24, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    }
    setState(() { busy = true; error = null; });
    try {
      final result = await widget.place({'items': [{'productId': widget.product.id, 'qty': qty}], 'shippingAddress': address.text.trim(), 'phone': phone.text.trim(), 'checkoutKey': key, 'expectedTotal': double.parse((widget.product.price * qty).toStringAsFixed(2))});
      if (mounted) setState(() => placed = result);
    } catch (e) { if (mounted) setState(() => error = e.toString()); }
    finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Checkout')), body: placed != null
    ? Padding(padding: const EdgeInsets.all(26), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.check_circle_outline, color: terra, size: 48), const SizedBox(height: 20), Text('Nearly home.', style: display(32)),
      const SizedBox(height: 14), for (final order in placed!) Text('Order #${order['id']} · ${order['vendorName']} · ₹${order['total']}'),
      const SizedBox(height: 22), FilledButton(onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const OrdersScreen())), child: const Text('Track my orders')),
    ]))
    : Form(key: form, child: ListView(padding: const EdgeInsets.all(24), children: [
      Text(widget.product.name, style: display(28)), const SizedBox(height: 8), Text(widget.product.vendor?.name ?? 'Vendor order', style: bodyText(13)),
      const SizedBox(height: 18), Row(children: [const Text('Quantity'), const Spacer(), IconButton(tooltip: 'Decrease quantity', onPressed: busy || qty <= 1 ? null : () => setState(() => qty--), icon: const Icon(Icons.remove)), Text('$qty'), IconButton(tooltip: 'Increase quantity', onPressed: busy || qty >= 99 ? null : () => setState(() => qty++), icon: const Icon(Icons.add))]),
      const SizedBox(height: 12), Text('Total ₹${(widget.product.price * qty).toStringAsFixed(2)}', style: display(23)),
      const SizedBox(height: 24), TextFormField(controller: address, enabled: !busy, maxLength: 500, minLines: 3, maxLines: 5, decoration: const InputDecoration(labelText: 'Delivery address'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter your delivery address' : null),
      const SizedBox(height: 16), TextFormField(controller: phone, enabled: !busy, maxLength: 30, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Contact phone'), validator: (v) => v == null || v.trim().length < 7 ? 'Enter a contact number' : null),
      const SizedBox(height: 16), const Text('This places an order with the vendor. No online payment is collected here.'),
      if (error != null) Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(error!, style: const TextStyle(color: Colors.red))),
      const SizedBox(height: 20), FilledButton(onPressed: busy ? null : submit, child: Text(busy ? 'Placing order…' : 'Place order')),
    ])),
  );
}
