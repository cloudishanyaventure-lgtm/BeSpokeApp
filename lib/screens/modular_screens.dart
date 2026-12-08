import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'checkout_screen.dart';

/// One side of a Modular piece, as typed: 10 to 400 cm, up to 2 decimals.
/// Null when it's fine.
String? sizeError(String? text) {
  final t = (text ?? '').trim();
  if (t.isEmpty) return 'Required';
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(t)) return 'Up to 2 decimals';
  final v = double.parse(t);
  if (v < 10 || v > 400) return '10–400 cm';
  return null;
}

/// Modular pieces are made to the customer's size and bought one at a time:
/// the size (pre-filled from the listing), Buy now, and help with measuring.
class ModularActions extends StatefulWidget {
  final Product product;
  final Future<Product> Function(int id)? reload;
  final Future<SizeCall?> Function()? loadCall;
  const ModularActions(this.product, {super.key, this.reload, this.loadCall});

  @override
  State<ModularActions> createState() => _ModularActionsState();
}

class _ModularActionsState extends State<ModularActions> {
  final _form = GlobalKey<FormState>();
  late final List<TextEditingController> _sides = [
    for (final v in widget.product.defaultSize?.sides ?? const [null, null, null])
      TextEditingController(text: v == null ? '' : cmText(v)),
  ];
  late Future<SizeCall?> _call = (widget.loadCall ?? Api.sizeCall)();
  bool _busy = false;

  @override
  void dispose() {
    for (final c in _sides) {
      c.dispose();
    }
    super.dispose();
  }

  ModularSize? get _typed {
    final v = [for (final c in _sides) double.tryParse(c.text.trim())];
    return ModularSize(v[0], v[1], v[2]);
  }

  bool get _listed {
    final d = widget.product.defaultSize;
    return d != null && d.complete && _typed == d;
  }

  Future<void> _buy() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() { _busy = true; });
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      // Checkout uses the server's current price.
      final latest = await (widget.reload ?? Api.shopProduct)(widget.product.id);
      await nav.push(MaterialPageRoute(builder: (_) => CheckoutScreen(product: latest, size: _typed)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(userMessage(e))));
    } finally {
      if (mounted) setState(() { _busy = false; });
    }
  }

  Future<void> _arrange() async {
    final arranged = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SizeCallSheet(product: widget.product),
    );
    if (arranged != null && mounted) setState(() { _call = (widget.loadCall ?? Api.sizeCall)(); });
  }

  @override
  Widget build(BuildContext context) {
    final hasListed = widget.product.defaultSize?.complete ?? false;
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionCard(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('Made to your size', style: display(17))),
              MicroLabel(!hasListed ? 'Your size' : _listed ? 'Listed size' : 'Custom size', color: terraDeep),
            ]),
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (i, label) in const ['Length', 'Breadth', 'Height'].indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _sides[i],
                    enabled: !_busy,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))],
                    textInputAction: i < 2 ? TextInputAction.next : TextInputAction.done,
                    onChanged: (_) => setState(() {}),
                    validator: sizeError,
                    decoration: InputDecoration(labelText: label, suffixText: 'cm', errorMaxLines: 2),
                  ),
                ),
              ],
            ]),
            const SizedBox(height: 8),
            Text(
              hasListed
                  ? 'Change any side to have it made to your size. The price stays the same.'
                  : 'Enter the size you need. The price stays the same.',
              style: bodyText(12.5, color: inkFaint),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        PrimaryButton(label: 'Buy now', busy: _busy, onPressed: _buy),
        const SizedBox(height: 6),
        FutureBuilder<SizeCall?>(
          future: _call,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const SizedBox(height: 44);
            final call = snap.data;
            if (call != null) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.check_circle_rounded, size: 18, color: good),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Call arranged — we’ll call you${call.phone == null ? '' : ' on ${call.phone}'} '
                      'about ${call.productName}.',
                      style: bodyText(13.5, color: ink),
                    ),
                  ),
                ]),
              );
            }
            // A failed check only hides the link; buying still works.
            if (snap.hasError) return const SizedBox.shrink();
            return TextButton(
              onPressed: _arrange,
              style: TextButton.styleFrom(padding: EdgeInsets.zero, foregroundColor: terraDeep),
              child: const Text('Not sure about the size? Arrange a call'),
            );
          },
        ),
      ]),
    );
  }
}

/// Ask BeSpoke to call and help measure. Pops true once arranged (or when
/// one was already arranged, so the product shows that state).
class SizeCallSheet extends StatefulWidget {
  final Product product;
  final Future<SizeCall> Function({required int productId, String? phone, String? preferredTime, String? note})? submit;
  const SizeCallSheet({super.key, required this.product, this.submit});

  @override
  State<SizeCallSheet> createState() => _SizeCallSheetState();
}

class _SizeCallSheetState extends State<SizeCallSheet> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _time = TextEditingController();
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _time.dispose();
    _note.dispose();
    super.dispose();
  }

  String? _t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _send() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() { _busy = true; _error = null; });
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await (widget.submit ?? Api.arrangeSizeCall)(
        productId: widget.product.id,
        phone: _t(_phone),
        preferredTime: _t(_time),
        note: _t(_note),
      );
      nav.pop(true);
      messenger.showSnackBar(const SnackBar(content: Text('Call arranged. We’ll call you soon.')));
    } on ApiException catch (e) {
      if (e.status == 409) {
        // One call at a time: show why, then the arranged state.
        nav.pop(true);
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
      } else if (mounted) {
        setState(() { _error = e.message; _busy = false; });
      }
    } catch (e) {
      if (mounted) setState(() { _error = userMessage(e); _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Arrange a size call', style: display(22)),
            const SizedBox(height: 6),
            Text(
              'Our team calls to help you measure for ${widget.product.name}. Free, and nothing to pay until you order.',
              style: bodyText(14),
            ),
            const SizedBox(height: 18),
            LabeledField(
              'PHONE (OPTIONAL)',
              child: TextFormField(
                controller: _phone,
                enabled: !_busy,
                keyboardType: TextInputType.phone,
                maxLength: 30,
                decoration: const InputDecoration(hintText: 'Your account number if left empty'),
                validator: (v) {
                  final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                  return digits.isEmpty || digits.length >= 10 ? null : 'At least 10 digits';
                },
              ),
            ),
            LabeledField(
              'BEST TIME TO CALL (OPTIONAL)',
              child: TextFormField(
                controller: _time,
                enabled: !_busy,
                maxLength: 80,
                decoration: const InputDecoration(hintText: 'e.g. Evenings after 6'),
              ),
            ),
            LabeledField(
              'NOTE (OPTIONAL)',
              child: TextFormField(
                controller: _note,
                enabled: !_busy,
                maxLength: 500,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(hintText: 'e.g. The wall is 170 cm wide'),
              ),
            ),
            if (_error != null) ...[
              Text(_error!, style: bodyText(13.5, color: bad)),
              const SizedBox(height: 10),
            ],
            PrimaryButton(label: 'Arrange the call', busy: _busy, onPressed: _send),
          ]),
        ),
      ),
    ),
  );
}
