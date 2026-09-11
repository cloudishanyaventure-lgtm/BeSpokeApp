import 'package:bespoke_customer/models.dart';
import 'package:bespoke_customer/screens/checkout_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  testWidgets('Checkout retains its request key after network failure and shows server order confirmation', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    final requests = <Map<String, dynamic>>[];
    await tester.pumpWidget(MaterialApp(home: CheckoutScreen(product: Product.fromJson({'id': 4, 'name': 'Oak chair', 'price': 2500, 'category': 'FURNITURE'}), place: (request) async {
      requests.add(request);
      if (requests.length == 1) throw Exception('Connection interrupted');
      return [{'id': 9, 'vendorName': 'Oak works', 'total': 2500}];
    })));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Test address, Delhi');
    await tester.enterText(find.byType(TextFormField).last, '9999999999');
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
