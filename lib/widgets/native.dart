import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sms_autofill/sms_autofill.dart';

import '../api.dart';
import '../theme.dart';
import 'widgets.dart';

const _channel = MethodChannel('bespoke/native');

/// Opens tel:, mailto: or https: in the OS. Shows a snackbar if nothing can.
Future<void> openExternal(BuildContext context, String url) async {
  var opened = false;
  try {
    opened = await _channel.invokeMethod<bool>('openUrl', {'url': url}) ?? false;
  } catch (_) {}
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("Couldn't open that link.")));
  }
}

/// OS share sheet for plain text.
Future<void> shareText(BuildContext context, String text) async {
  try {
    await _channel.invokeMethod('share', {'text': text});
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Couldn't open sharing.")));
    }
  }
}

/// The device's own number (E.164, e.g. `+919876543210`) picked from the
/// Android Phone Number Hint sheet; null if dismissed, unsupported or iOS.
Future<String?> phoneNumberHint() async {
  try {
    return await _channel.invokeMethod<String>('phoneHint');
  } catch (_) {
    return null;
  }
}

/// Android SMS Retriever (same as Univest): no SMS permission, but Android only
/// hands over an SMS that ends with this app's 11-character hash — see README.
/// Listens for 5 minutes; no-op on iOS, where the field's oneTimeCode hint
/// offers the code from Messages instead.
Future<void> listenForSmsCode() async {
  try {
    await SmsAutoFill().listenForCode(smsCodeRegexPattern: r'\b\d{6}\b');
  } catch (_) {}
}

Future<void> stopSmsCode() async {
  try {
    await SmsAutoFill().unregisterListener();
  } catch (_) {}
}

Stream<String> get smsCodes => SmsAutoFill().code;

String telUrl(String phone) => 'tel:${phone.replaceAll(RegExp(r'[^\d+]'), '')}';

/// wa.me needs the country code; bare 10-digit Indian numbers get +91.
String whatsAppUrl(String phone) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  return 'https://wa.me/${digits.length == 10 ? '91$digits' : digits}';
}

/// Renders a private PDF (Bearer-fetched, never handed to an external viewer)
/// as page images via Android PdfRenderer / iOS PDFKit.
class PrivatePdfView extends StatefulWidget {
  final String path;
  const PrivatePdfView(this.path, {super.key});

  @override
  State<PrivatePdfView> createState() => _PrivatePdfViewState();
}

class _PrivatePdfViewState extends State<PrivatePdfView> {
  late Future<List<Uint8List>> _pages = _load();

  @override
  void didUpdateWidget(PrivatePdfView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) _pages = _load();
  }

  Future<List<Uint8List>> _load() async {
    final bytes = await Api.privateFile(widget.path);
    final pages = await _channel.invokeListMethod<Uint8List>('renderPdf', {
      'bytes': bytes,
      'width': 1400,
    });
    return pages ?? const [];
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Uint8List>>(
    future: _pages,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const LoadingView(message: 'Opening document');
      }
      if (snap.hasError) {
        final e = snap.error;
        return ErrorView(
          e is ApiException ? e.message : "Couldn't open this document.",
          onRetry: () => setState(() { _pages = _load(); }),
        );
      }
      final pages = snap.data!;
      if (pages.isEmpty) {
        return const EmptyState(
          icon: Icons.picture_as_pdf_outlined,
          title: 'Empty document',
          message: 'This PDF has no pages.',
        );
      }
      return InteractiveViewer(
        maxScale: 5,
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: pages.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (_, i) => DecoratedBox(
            decoration: BoxDecoration(border: Border.all(color: line)),
            child: Semantics(
              label: 'Page ${i + 1} of ${pages.length}',
              image: true,
              child: Image.memory(pages[i], gaplessPlayback: true),
            ),
          ),
        ),
      );
    },
  );
}

/// Full-screen route for [PrivatePdfView].
void openPrivatePdf(BuildContext context, String title, String path) =>
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: PrivatePdfView(path),
        ),
      ),
    );
