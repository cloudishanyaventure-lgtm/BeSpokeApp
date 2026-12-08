import 'dart:convert';

import 'package:bespoke_customer/api.dart';
import 'package:bespoke_customer/models.dart';
import 'package:bespoke_customer/screens/checkout_screen.dart';
import 'package:bespoke_customer/screens/modular_screens.dart';
import 'package:bespoke_customer/screens/orders_screen.dart';
import 'package:bespoke_customer/shop_payment.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Product modular({Map<String, dynamic>? size = const {'lengthCm': 160, 'breadthCm': 48, 'heightCm': 36}}) =>
    Product.fromJson({
      'id': 563,
      'name': 'Anatdol TV Unit',
      'price': 4099.0,
      'category': 'FURNITURE',
      'shopCategory': 'Modular',
      'orderable': true,
      'madeToSize': true,
      'defaultSize': ?size,
    });

Map<String, dynamic> order({
  String status = 'NEW',
  String? paidAt,
  String? invoice,
  String category = 'Modular',
  bool custom = false,
}) => {
  'id': 1,
  'vendorName': 'BeSpoke Modular',
  'status': status,
  'total': 4099.0,
  'shippingAddress': 'Flat 4, Palm Grove',
  'city': 'Pune',
  'pincode': '411001',
  'paidAt': paidAt,
  'invoiceNumber': invoice,
  'items': [
    {
      'id': 1,
      'productId': 563,
      'name': 'Anatdol TV Unit',
      'price': 4099.0,
      'qty': 1,
      'shopCategory': category,
      'size': category == 'Modular' ? {'lengthCm': 180, 'breadthCm': 45, 'heightCm': 40} : null,
      'customSize': custom,
    },
  ],
};

Future<void> pump(WidgetTester tester, Widget w) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  tester.view.physicalSize = const Size(1080, 5000);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: w)));
  await tester.pumpAndSettle();
}

Future<void> fillAddress(WidgetTester tester, {int first = 0}) async {
  final f = find.byType(TextFormField);
  await tester.enterText(f.at(first), 'Flat 4, Palm Grove, Koregaon Park');
  await tester.enterText(f.at(first + 1), 'Pune');
  await tester.enterText(f.at(first + 2), '411001');
  await tester.enterText(f.at(first + 3), '9811122233');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (_) async => null,
    );
    Api.configureForTesting();
  });
  tearDown(() => Api.configureForTesting());

  group('size', () {
    test('each side is 10 to 400 cm with up to 2 decimals', () {
      expect(sizeError('160'), isNull);
      expect(sizeError('29.97'), isNull);
      expect(sizeError('10'), isNull);
      expect(sizeError('400'), isNull);
      expect(sizeError(''), 'Required');
      expect(sizeError('9.99'), '10–400 cm');
      expect(sizeError('900'), '10–400 cm');
      expect(sizeError('12.345'), 'Up to 2 decimals');
      expect(sizeError('1.2.3'), 'Up to 2 decimals');
    });

    test('product reads madeToSize and a partial listed size', () {
      final p = modular(size: {'lengthCm': 160, 'breadthCm': null, 'heightCm': 36.5});
      expect(p.madeToSize, isTrue);
      expect(p.defaultSize!.complete, isFalse);
      expect(p.defaultSize!.label, '160 × – × 36.5 cm');
      expect(modular(size: null).defaultSize, isNull);
      expect(Product.fromJson({'id': 1, 'name': 'Chair', 'price': 1, 'category': 'FURNITURE'}).madeToSize, isFalse);
    });
  });

  group('product', () {
    testWidgets('listed size pre-fills; editing makes it a custom size', (tester) async {
      await pump(tester, ModularActions(modular(), loadCall: () async => null));
      expect(find.text('160'), findsOneWidget);
      expect(find.text('48'), findsOneWidget);
      expect(find.text('36'), findsOneWidget);
      expect(find.text('LISTED SIZE'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, '180');
      await tester.pump();
      expect(find.text('CUSTOM SIZE'), findsOneWidget);
      expect(find.text('Not sure about the size? Arrange a call'), findsOneWidget);
    });

    testWidgets('no listed size: empty boxes, Buy now blocked until filled', (tester) async {
      var opened = false;
      await pump(
        tester,
        ModularActions(modular(size: null), loadCall: () async => null, reload: (_) async {
          opened = true;
          return modular(size: null);
        }),
      );
      expect(find.text('YOUR SIZE'), findsOneWidget);
      await tester.tap(find.text('Buy now'));
      await tester.pumpAndSettle();
      expect(find.text('Required'), findsNWidgets(3));
      await tester.enterText(find.byType(TextFormField).at(0), '900');
      await tester.tap(find.text('Buy now'));
      await tester.pumpAndSettle();
      expect(find.text('10–400 cm'), findsOneWidget);
      expect(opened, isFalse);
    });

    testWidgets('an arranged call replaces the link', (tester) async {
      await pump(
        tester,
        ModularActions(
          modular(),
          loadCall: () async => SizeCall.fromJson({
            'id': 1,
            'productId': 563,
            'productName': 'Anatdol TV Unit',
            'phone': '9811122233',
            'status': 'ARRANGED',
          }),
        ),
      );
      expect(find.text('Not sure about the size? Arrange a call'), findsNothing);
      expect(find.text('Call arranged — we’ll call you on 9811122233 about Anatdol TV Unit.'), findsOneWidget);
    });
  });

  group('size call', () {
    testWidgets('sends the details; a short phone is caught first', (tester) async {
      Map<String, Object?>? sent;
      await pump(
        tester,
        SizeCallSheet(
          product: modular(),
          submit: ({required productId, phone, preferredTime, note}) async {
            sent = {'productId': productId, 'phone': phone, 'preferredTime': preferredTime, 'note': note};
            return SizeCall.fromJson({'id': 1, 'productName': 'Anatdol TV Unit'});
          },
        ),
      );
      await tester.enterText(find.byType(TextFormField).at(0), '98111');
      await tester.tap(find.text('Arrange the call'));
      await tester.pumpAndSettle();
      expect(find.text('At least 10 digits'), findsOneWidget);
      expect(sent, isNull);
      await tester.enterText(find.byType(TextFormField).at(0), '');
      await tester.enterText(find.byType(TextFormField).at(1), 'Evenings after 6');
      await tester.enterText(find.byType(TextFormField).at(2), 'Wall is 170 cm wide');
      await tester.tap(find.text('Arrange the call'));
      await tester.pumpAndSettle();
      // An empty phone is left out: the server uses the account's number.
      expect(sent, {'productId': 563, 'phone': null, 'preferredTime': 'Evenings after 6', 'note': 'Wall is 170 cm wide'});
    });

    testWidgets('409: the message is shown and the sheet closes', (tester) async {
      bool? result;
      GoogleFonts.config.allowRuntimeFetching = false;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showModalBottomSheet<bool>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => SizeCallSheet(
                    product: modular(),
                    submit: ({required productId, phone, preferredTime, note}) async =>
                        throw ApiException('You already have a call arranged about Shoe Rack.', 409),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Arrange the call'));
      await tester.pumpAndSettle();
      expect(result, isTrue);
      expect(find.text('You already have a call arranged about Shoe Rack.'), findsOneWidget);
    });
  });

  group('checkout', () {
    testWidgets('listed size is left out; the order is paid straight away', (tester) async {
      final requests = <Map<String, dynamic>>[];
      final paid = <List<int>>[];
      await pump(
        tester,
        CheckoutScreen(
          product: modular(),
          size: const ModularSize(160, 48, 36),
          place: (r) async {
            requests.add(r);
            return [order()];
          },
          pay: (ids) async {
            paid.add(ids);
            return PayResult.paid;
          },
        ),
      );
      expect(find.text('160 × 48 × 36 cm'), findsOneWidget);
      expect(find.text('Listed size'), findsOneWidget);
      await fillAddress(tester);
      await tester.tap(find.text('Pay ₹4,099'));
      await tester.pumpAndSettle();
      final item = (requests.single['items'] as List).single as Map;
      expect(item.containsKey('size'), isFalse);
      expect(requests.single['pincode'], '411001');
      expect(requests.single['city'], 'Pune');
      expect(requests.single['expectedTotal'], 4099);
      expect(paid, [
        [1],
      ]);
      expect(find.text('Payment received'), findsOneWidget);
    });

    testWidgets('a custom size is sent; a failed payment retries the same order', (tester) async {
      final requests = <Map<String, dynamic>>[];
      final results = [PayResult.failed, PayResult.paid];
      final paid = <List<int>>[];
      await pump(
        tester,
        CheckoutScreen(
          product: modular(),
          size: const ModularSize(180, 45, 40),
          place: (r) async {
            requests.add(r);
            return [order(custom: true)];
          },
          pay: (ids) async {
            paid.add(ids);
            return results.removeAt(0);
          },
        ),
      );
      expect(find.text('Custom size · checked before it’s made'), findsOneWidget);
      await fillAddress(tester);
      await tester.tap(find.text('Pay ₹4,099'));
      await tester.pumpAndSettle();
      expect((requests.single['items'] as List).single['size'], {'lengthCm': 180.0, 'breadthCm': 45.0, 'heightCm': 40.0});
      expect(find.text('Payment not completed'), findsOneWidget);
      await tester.tap(find.text('Pay ₹4,099'));
      await tester.pumpAndSettle();
      expect(requests, hasLength(1)); // never a second order
      expect(paid, [
        [1],
        [1],
      ]);
      expect(find.text('Payment received'), findsOneWidget);
    });

    testWidgets('pincode must be 6 digits', (tester) async {
      var placed = false;
      await pump(
        tester,
        CheckoutScreen(
          product: modular(),
          size: const ModularSize(160, 48, 36),
          place: (r) async {
            placed = true;
            return [order()];
          },
          pay: (_) async => PayResult.paid,
        ),
      );
      await fillAddress(tester);
      await tester.enterText(find.byType(TextFormField).at(2), '4110');
      await tester.tap(find.text('Pay ₹4,099'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a 6-digit pincode'), findsOneWidget);
      expect(placed, isFalse);
    });
  });

  group('payment', () {
    test('polls while the bank works, then reports what the server says', () async {
      Future<PayResult> run(List<String> statuses, {String mode = 'production', String? error}) {
        final left = [...statuses];
        return payShopOrders(
          [1],
          every: Duration.zero,
          createSession: (ids) async => {'orderId': 'BSP1', 'paymentSessionId': 'session_x', 'mode': mode},
          checkout: ({required orderId, required sessionId, required sandbox}) async {
            expect(orderId, 'BSP1');
            expect(sessionId, 'session_x');
            expect(sandbox, mode == 'sandbox');
            return error;
          },
          verify: (id) async {
            expect(id, 'BSP1');
            return left.removeAt(0);
          },
        );
      }

      expect(await run(['CREATED', 'CREATED', 'PAID']), PayResult.paid);
      expect(await run(['FAILED']), PayResult.failed);
      expect(await run(List.filled(5, 'CREATED'), mode: 'sandbox'), PayResult.pending);
      // Cancelled in checkout: one check, then "not completed" (not "waiting").
      expect(await run(['CREATED'], error: 'action_cancelled'), PayResult.failed);
      expect(await run(['PAID'], error: 'action_cancelled'), PayResult.paid);
      // Checkout never opened: say so instead of waiting on the bank.
      await expectLater(run(['CREATED'], error: notOpened), throwsA(isA<ApiException>()));
    });
  });

  group('orders', () {
    testWidgets('unpaid Modular shows Pay now; paying refreshes the list', (tester) async {
      var loads = 0;
      final paid = <List<int>>[];
      await pump(
        tester,
        OrdersScreen(
          load: () async => [++loads == 1 ? order() : order(status: 'NEW', paidAt: '2026-12-08T10:00:00Z', invoice: 'BS-SHOP-00001')],
          pay: (ids) async {
            paid.add(ids);
            return PayResult.paid;
          },
        ),
      );
      expect(find.text('Not paid yet'), findsOneWidget);
      expect(find.text('180 × 45 × 40 cm · Listed size'), findsOneWidget);
      await tester.tap(find.text('Pay now · ₹4,099'));
      await tester.pumpAndSettle();
      expect(paid, [
        [1],
      ]);
      expect(find.text('Paid · BS-SHOP-00001'), findsOneWidget);
      expect(find.text('Invoice BS-SHOP-00001'), findsOneWidget);
      expect(find.textContaining('Pay now'), findsNothing);
    });

    testWidgets('vendor and cancelled orders never ask for payment', (tester) async {
      await pump(
        tester,
        OrdersScreen(
          load: () async => [
            order(category: 'Furniture'),
            {...order(status: 'CANCELLED'), 'id': 2},
          ],
        ),
      );
      expect(find.textContaining('Pay now'), findsNothing);
      expect(find.text('Cancelled'), findsOneWidget);
    });
  });

  group('api', () {
    test('payment, verify and size-call calls match the contract', () async {
      final seen = <String>[];
      Api.configureForTesting(
        token: 't',
        client: MockClient((r) async {
          seen.add('${r.method} ${r.url.path}');
          return switch ('${r.method} ${r.url.path}') {
            'POST /api/my/payments/shop' => () {
              expect(jsonDecode(r.body), {
                'orderIds': [1],
              });
              return http.Response(jsonEncode({'orderId': 'BSP1', 'paymentSessionId': 's', 'mode': 'production', 'amount': 4099}), 200);
            }(),
            'GET /api/public/pay/verify/BSP1' => http.Response(jsonEncode({'orderId': 'BSP1', 'status': 'PAID'}), 200),
            'GET /api/my/shop/size-call' => http.Response('', 204),
            'POST /api/my/shop/size-call' => () {
              expect(jsonDecode(r.body), {'productId': 563, 'preferredTime': 'Evenings'});
              return http.Response(jsonEncode({'id': 3, 'productName': 'Anatdol TV Unit', 'phone': '9811122233'}), 201);
            }(),
            _ => http.Response('{}', 404),
          };
        }),
      );
      expect((await Api.payShopOrders([1]))['paymentSessionId'], 's');
      expect(await Api.verifyPayment('BSP1'), 'PAID');
      expect(await Api.sizeCall(), isNull);
      expect((await Api.arrangeSizeCall(productId: 563, preferredTime: 'Evenings')).phone, '9811122233');
      expect(seen, hasLength(4));
    });

    test('the invoice PDF is an allowed private file', () async {
      Api.configureForTesting(
        token: 't',
        client: MockClient((r) async {
          expect(r.url.path, '/api/my/orders/1/invoice');
          expect(r.headers['Authorization'], 'Bearer t');
          return http.Response.bytes(utf8.encode('%PDF'), 200, headers: {'content-type': 'application/pdf'});
        }),
      );
      expect(utf8.decode(await Api.privateFile('/api/my/orders/1/invoice')), '%PDF');
    });
  });
}
