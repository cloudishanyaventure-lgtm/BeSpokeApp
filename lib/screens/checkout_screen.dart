import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../api.dart';
import '../models.dart';
import '../shop_payment.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'orders_screen.dart';

/// One product per native checkout; the server owns price and vendor eligibility.
/// Modular pieces ([Product.madeToSize]) carry the customer's size and are
/// paid online straight after the order is placed.
class CheckoutScreen extends StatefulWidget {
  final Product product;

  /// The size the customer chose (Modular only).
  final ModularSize? size;
  final Future<List<Map<String, dynamic>>> Function(Map<String, dynamic>) place;
  final Future<PayResult> Function(List<int> orderIds) pay;
  const CheckoutScreen({
    super.key,
    required this.product,
    this.size,
    this.place = Api.placeOrder,
    this.pay = payShopOrders,
  });
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final form = GlobalKey<FormState>();
  final address = TextEditingController(),
      phone = TextEditingController(),
      city = TextEditingController(),
      pincode = TextEditingController();
  int qty = 1;
  bool busy = false, paying = false;
  String? error, key, fingerprint;
  List<Map<String, dynamic>>? placed;
  PayResult? paid;

  bool get modular => widget.product.madeToSize;

  /// Left out when it is the listed size: the server then takes defaultSize.
  ModularSize? get sentSize {
    final s = widget.size;
    if (!modular || s == null) return null;
    final listed = widget.product.defaultSize;
    return listed != null && listed.complete && listed == s ? null : s;
  }

  bool get customSize => sentSize != null && (widget.product.defaultSize?.complete ?? false);

  @override
  void dispose() {
    address.dispose();
    phone.dispose();
    city.dispose();
    pincode.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    final body = <String, dynamic>{
      'items': [
        {'productId': widget.product.id, 'qty': qty, 'size': ?sentSize?.toJson()},
      ],
      'shippingAddress': address.text.trim(),
      'phone': phone.text.trim(),
      if (city.text.trim().isNotEmpty) 'city': city.text.trim(),
      'pincode': pincode.text.trim(),
    };
    // A retry of the same order reuses the key, so the server returns the
    // first order instead of placing a second one.
    final next = '${body['items']}|${body['shippingAddress']}|${body['phone']}|${body['city']}|${body['pincode']}';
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
        ...body,
        'checkoutKey': key,
        'expectedTotal': double.parse(
          (widget.product.price * qty).toStringAsFixed(2),
        ),
      });
      if (!mounted) return;
      setState(() => placed = result);
      if (modular) await pay();
    } catch (e) {
      if (mounted) setState(() => error = userMessage(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// Pays the placed orders. A failed or abandoned payment pays the same
  /// orders again: never a second order.
  Future<void> pay() async {
    if (paying) return;
    setState(() {
      paying = true;
      error = null;
    });
    try {
      final result = await widget.pay([
        for (final o in placed!) (o['id'] as num).toInt(),
      ]);
      if (mounted) setState(() => paid = result);
    } catch (e) {
      if (mounted) setState(() => error = userMessage(e));
    } finally {
      if (mounted) setState(() => paying = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Leaving mid-payment would hide the result; the order is safe either way.
    canPop: !paying,
    child: Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: placed == null
          ? _form()
          : modular
          ? _payment()
          : _placed(),
    ),
  );

  void _orders() => Navigator.of(context).pushReplacement(
    MaterialPageRoute(builder: (_) => const OrdersScreen()),
  );

  Widget _status(IconData icon, Color color, Color tint, String title, String body) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
        child: Icon(icon, color: color, size: 32),
      ),
      const SizedBox(height: 20),
      Text(title, style: display(28, height: 1.2)),
      const SizedBox(height: 6),
      Text(body, style: bodyText(14, color: inkMuted)),
      const SizedBox(height: 22),
    ],
  );

  Widget _payment() => SafeArea(
    child: ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        if (paying)
          _status(
            Icons.lock_outline_rounded,
            terraDeep,
            surfaceTint,
            'Confirming your payment',
            'This takes a few seconds. Please keep the app open.',
          )
        else if (paid == PayResult.paid)
          _status(
            Icons.check_rounded,
            good,
            goodSoft,
            'Payment received',
            'Your invoice is on its way to your email. You can also open it from My orders. '
                'We’ll make ${widget.product.name} to your size and keep you posted.',
          )
        else if (paid == PayResult.pending)
          _status(
            Icons.hourglass_top_rounded,
            warn,
            warnSoft,
            'Waiting for your bank',
            'If money left your account, the order shows as paid in My orders within a few minutes. '
                'Please don’t pay again.',
          )
        else
          _status(
            Icons.info_outline_rounded,
            inkMuted,
            surfaceTint,
            'Payment not completed',
            'Nothing was taken. Your order is saved: pay when you’re ready, here or from My orders.',
          ),
        if (error != null) ...[
          Text(error!, style: bodyText(13.5, color: bad)),
          const SizedBox(height: 14),
        ],
        if (!paying && paid != PayResult.paid && paid != PayResult.pending) ...[
          PrimaryButton(
            label: 'Pay ${formatMoney(_total)}',
            onPressed: pay,
          ),
          const SizedBox(height: 10),
          OutlineButton(label: 'Pay later from My orders', onPressed: _orders),
        ] else if (!paying)
          PrimaryButton(label: 'Track my orders', onPressed: _orders),
      ],
    ),
  );

  num get _total => placed?.fold<num>(0, (a, o) => a + ((o['total'] as num?) ?? 0)) ?? 0;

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
        PrimaryButton(label: 'Track my orders', onPressed: _orders),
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
          modular ? 'BeSpoke Modular · made to your size' : widget.product.vendor?.name ?? 'Vendor order',
          style: bodyText(13, color: inkMuted),
        ),
        const SizedBox(height: 20),
        SectionCard(
          child: Column(
            children: [
              if (modular && widget.size != null) ...[
                Row(
                  children: [
                    Text('Size', style: bodyText(14.5, color: ink)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(widget.size!.label, style: bodyText(14.5, color: ink, weight: FontWeight.w600)),
                        Text(
                          !(widget.product.defaultSize?.complete ?? false)
                              ? 'Your size · checked before it’s made'
                              : customSize
                              ? 'Custom size · checked before it’s made'
                              : 'Listed size',
                          textAlign: TextAlign.right,
                          style: bodyText(12, color: inkFaint),
                        ),
                      ],
                    ),
                    ),
                  ],
                ),
                const Divider(height: 20),
              ],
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
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: LabeledField(
                'CITY',
                child: TextFormField(
                  controller: city,
                  enabled: !busy,
                  maxLength: 80,
                  textCapitalization: TextCapitalization.words,
                  validator: (v) => v == null || v.trim().isEmpty ? 'Enter your city' : null,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: LabeledField(
                'PINCODE',
                child: TextFormField(
                  controller: pincode,
                  enabled: !busy,
                  maxLength: 6,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) => RegExp(r'^\d{6}$').hasMatch(v?.trim() ?? '') ? null : 'Enter a 6-digit pincode',
                ),
              ),
            ),
          ],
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
          modular
              ? 'You pay securely online with Cashfree. Your invoice is emailed once the payment lands.'
              : 'This places an order with the vendor. No online payment is collected here.',
          style: bodyText(13, color: inkMuted),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(error!, style: bodyText(13.5, color: bad)),
          ),
        const SizedBox(height: 22),
        PrimaryButton(
          label: modular ? 'Pay ${formatMoney(widget.product.price * qty)}' : 'Place order',
          busy: busy,
          onPressed: submit,
        ),
      ],
    ),
  );
}
