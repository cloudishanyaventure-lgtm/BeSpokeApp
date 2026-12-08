import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:flutter_cashfree_pg_sdk/api/cfpayment/cfwebcheckoutpayment.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfpaymentgateway/cfpaymentgatewayservice.dart';
import 'package:flutter_cashfree_pg_sdk/api/cfsession/cfsession.dart';
import 'package:flutter_cashfree_pg_sdk/utils/cfenums.dart';

import 'api.dart';

/// How a shop payment ended, as the server sees it.
enum PayResult {
  /// The server confirmed it; the invoice is emailed.
  paid,

  /// The bank hasn't confirmed yet (UPI can take a while). Check My orders.
  pending,

  /// Nothing was taken. The same orders can be paid again.
  failed,
}

/// Opens Cashfree's checkout for a session and completes when control comes
/// back: null after the SDK's success callback, else an error code
/// ([notOpened] when the checkout never appeared). Only the server decides
/// whether money moved.
typedef CashfreeCheckout = Future<String?> Function({
  required String orderId,
  required String sessionId,
  required bool sandbox,
});

const notOpened = 'not_opened';

Future<String?> cashfreeCheckout({
  required String orderId,
  required String sessionId,
  required bool sandbox,
}) {
  final done = Completer<String?>();
  void finish(String? error) {
    if (!done.isCompleted) done.complete(error);
  }

  // The SDK's callbacks can't be trusted alone: a malformed native error
  // (e.g. Cashfree refusing an app not installed from Play) throws inside
  // the SDK and never calls back. So the app's own lifecycle also ends it:
  // checkout opens as another screen, and coming back means it's over.
  var left = false;
  final lifecycle = AppLifecycleListener(
    onHide: () => left = true,
    onResume: () {
      if (left) Timer(const Duration(seconds: 2), () => finish(null));
    },
  );
  Timer(const Duration(seconds: 10), () {
    if (!left) finish(notOpened);
  });

  final service = CFPaymentGatewayService();
  // The SDK also replays a response left over from a payment the app was
  // killed during; only this order's answer counts.
  service.setCallback(
    (id) {
      if (id == orderId) finish(null);
    },
    (e, id) {
      if (id == orderId || id == 'order_id_not_found') finish(e.getCode() ?? 'failed');
    },
  );
  try {
    final session = CFSessionBuilder()
        .setEnvironment(sandbox ? CFEnvironment.SANDBOX : CFEnvironment.PRODUCTION)
        .setOrderId(orderId)
        .setPaymentSessionId(sessionId)
        .build();
    service.doPayment(CFWebCheckoutPaymentBuilder().setSession(session).build());
  } catch (_) {
    finish(notOpened);
  }
  return done.future.whenComplete(lifecycle.dispose);
}

/// Pays unpaid shop orders: a fresh Cashfree session every time (never a new
/// order), then asks the server, polling while the bank is still working.
Future<PayResult> payShopOrders(
  List<int> orderIds, {
  CashfreeCheckout checkout = cashfreeCheckout,
  Future<Map<String, dynamic>> Function(List<int>)? createSession,
  Future<String> Function(String)? verify,
  Duration every = const Duration(seconds: 3),
}) async {
  final s = await (createSession ?? Api.payShopOrders)(orderIds);
  final orderId = s['orderId'] as String;
  final error = await checkout(
    orderId: orderId,
    sessionId: s['paymentSessionId'] as String,
    sandbox: s['mode'] == 'sandbox',
  );
  final check = verify ?? Api.verifyPayment;
  if (error != null) {
    // Cancelled or failed in checkout: one look, in case money moved anyway.
    if (await check(orderId) == 'PAID') return PayResult.paid;
    if (error == notOpened || error == 'installer_package_not_approved') {
      throw ApiException('The payment screen didn’t open. Nothing was taken. Please try again.', 0);
    }
    return PayResult.failed;
  }
  // Contract §4: every 3 s, up to 5 times, while it is still CREATED.
  for (var i = 0; i < 5; i++) {
    final status = await check(orderId);
    if (status == 'PAID') return PayResult.paid;
    if (status == 'FAILED') return PayResult.failed;
    if (i < 4) await Future<void>.delayed(every);
  }
  return PayResult.pending;
}
