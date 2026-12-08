import 'package:bespoke_customer/api.dart';
import 'package:bespoke_customer/models.dart';
import 'package:bespoke_customer/screens/checkout_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  testWidgets('Checkout retains its request key after network failure and shows server order confirmation', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final requests = <Map<String, dynamic>>[];
    await tester.pumpWidget(MaterialApp(home: CheckoutScreen(product: Product.fromJson({'id': 4, 'name': 'Oak chair', 'price': 2500, 'category': 'FURNITURE'}), place: (request) async {
      requests.add(request);
      if (requests.length == 1) throw ApiException('Connection interrupted', 0);
      return [{'id': 9, 'vendorName': 'Oak works', 'total': 2500}];
    })));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Test address, Delhi');
    await tester.enterText(find.byType(TextFormField).at(1), 'Delhi');
    await tester.enterText(find.byType(TextFormField).at(2), '110001');
    await tester.enterText(find.byType(TextFormField).at(3), '9999999999');
    await tester.ensureVisible(find.text('Place order'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Place order'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Connection interrupted'), findsOneWidget);
    await tester.ensureVisible(find.text('Place order'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Place order'));
    await tester.pumpAndSettle();
    expect(requests[0]['checkoutKey'], requests[1]['checkoutKey']);
    expect(requests[0]['expectedTotal'], 2500);
    expect(find.textContaining('Order #9'), findsOneWidget);
  });
}
