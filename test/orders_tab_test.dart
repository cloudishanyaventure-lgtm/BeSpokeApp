import 'package:bespoke_customer/models.dart';
import 'package:bespoke_customer/screens/discover_screens.dart';
import 'package:bespoke_customer/screens/orders_tab.dart';
import 'package:bespoke_customer/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

// Shape observed on staging /api/public/designers (26 Oct 2026).
PublicDesigner _d(int id, String name, String? city, List<String> styles, {bool online = false}) =>
    PublicDesigner.fromJson({
      'id': id, 'name': name, 'title': 'Director', 'city': city, 'styles': styles,
      'companyName': 'Studio $id', 'yearsExperience': 9, 'portfolioUrls': [], 'online': online,
    });

// Shape observed on staging /api/public/studios (26 Oct 2026).
PublicStudio _s(int id, String name, String city, List<String> styles, {List<String> ops = const []}) =>
    PublicStudio.fromJson({
      'id': id, 'name': name, 'slug': 's$id', 'city': city, 'operationalCities': ops, 'type': 'DESIGN',
      'styles': styles, 'leadName': 'Lead $id', 'leadTitle': 'Director', 'yearsExperience': 9,
      'portfolioUrls': [], 'portfolioSections': {},
    });

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    exploreCity.value = null;
  });

  test('material price formatting', () {
    expect(materialPrice({}), isNull);
    expect(materialPrice({'priceMin': 85, 'priceMax': 140, 'priceUnit': 'sq ft'}), '₹85–140 / sq ft');
    expect(materialPrice({'priceMin': 1200}), '₹1,200');
    expect(prettyKey('sheetSize'), 'Sheet size');
  });

  Future<void> pump(WidgetTester tester, List<PublicDesigner> list, [List<PublicStudio>? studios, Journey? journey]) async {
    tester.view.physicalSize = const Size(1080, 12000);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true, size: Size(415, 4600)),
        child: Scaffold(
          body: OrdersTab(
            loadDesigners: () async => list,
            loadStudios: () async => studios ?? [_s(1, 'Studio Vayu', 'Gurugram', [])],
            loadJourney: journey == null ? null : () async => journey,
            loadRooms: () async => [
              ShopRoom.fromJson({'roomType': 'LIVING_ROOM', 'label': 'Living room', 'productCount': 1644, 'projectCount': 3}),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('renders every design section', (tester) async {
    await pump(tester, [_d(1, 'Payal K', 'Gurugram', [], online: true)]);
    for (final text in [
      'CURATED ARCHITECTURAL NETWORK', 'Start your 2-min project brief', '2 Min', '1:1 Designer', 'Dedicated Designer', '100% On Time', 'Delivery', 'Wardrobes & Kitchen',
      'QUICK BROWSE', 'Live Designers', 'Material Library', 'Modular', 'Home Center',
      'SPACES WE CURATE', 'Living room', '1,644 pieces · 3 homes in progress', 'VERIFIED BY BESPOKE', 'METHODOLOGY',
      'Drop your requirement', 'ZERO PRESSURE GUIDANCE', 'Schedule Free Consultation', 'View Portfolio',
    ]) {
      expect(find.text(text), findsWidgets, reason: text);
    }
    expect(find.text('Live'), findsOneWidget); // driven by `online`
    expect(find.text('Studio Vayu'), findsOneWidget);
    expect(find.text('Lead 1 • Director (9 yrs)'), findsOneWidget);
    expect(exploreCities.value, ['Gurugram']);
  });

  testWidgets('brief tile turns into "talk to a designer" once the brief is in', (tester) async {
    final journey = Journey.fromJson({
      'lead': {'id': 412, 'status': 'NEW_INQUIRY', 'createdAt': '2026-10-06T10:00:00Z', 'stageHistory': []},
      'hasForm': true,
    });
    await pump(tester, [], null, journey);
    expect(find.text('Your brief is in'), findsOneWidget);
    expect(find.text('Start your 2-min project brief'), findsNothing);
  });

  testWidgets('Live badge hidden when nobody is online', (tester) async {
    await pump(tester, [_d(1, 'Payal K', null, [])]);
    expect(find.text('Live'), findsNothing);
  });

  testWidgets('city (incl. operational cities) and style filters narrow studios', (tester) async {
    await pump(tester, [], [
      _s(1, 'Studio 1', 'Gurugram', ['Modern minimal']),
      _s(2, 'Studio 2', 'Delhi', ['Traditional Indian'], ops: ['Gurugram']),
      _s(3, 'Studio 3', 'Mumbai', ['Modern minimal']),
    ]);
    expect(find.text('All (3)'), findsOneWidget);
    expect(exploreCities.value, ['Delhi', 'Gurugram', 'Mumbai']);
    exploreCity.value = 'Gurugram';
    await tester.pumpAndSettle();
    expect(find.text('All (2)'), findsOneWidget);
    await tester.ensureVisible(find.text('Traditional Indian').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Traditional Indian').first);
    await tester.pumpAndSettle();
    expect(find.text('Studio 2'), findsOneWidget);
    expect(find.text('Studio 1'), findsNothing);
    expect(find.text('Studio 3'), findsNothing);
  });

  testWidgets('methodology shows static steps without a project', (tester) async {
    await pump(tester, []);
    expect(find.text('Drop your requirement'), findsOneWidget);
    expect(find.text('01'), findsOneWidget);
  });

  testWidgets('methodology shows the real journey in the same style', (tester) async {
    // Same state as the old "Your design journey" card: accepted by PK Architect.
    final journey = Journey.fromJson({
      'lead': {'id': 412, 'status': 'NEW_INQUIRY', 'createdAt': '2026-10-06T10:00:00Z', 'stageHistory': []},
      'company': {'name': 'PK Architect'},
      'transferState': 'ACCEPTED',
      'routeHistory': [
        {'state': 'POOL', 'at': '2026-10-06T10:00:00Z'},
        {'state': 'TRANSFERRED', 'at': '2026-10-17T10:00:00Z'},
        {'state': 'ACCEPTED', 'at': '2026-10-17T11:00:00Z'},
      ],
    });
    await pump(tester, [], null, journey);
    expect(find.text('Drop your requirement'), findsNothing);
    expect(find.text('Matched with PK Architect'), findsOneWidget);
    expect(find.text('Studio accepted'), findsOneWidget);
    expect(find.text('PK Architect has taken your project on.'), findsOneWidget); // current only
    expect(find.text('Project confirmed'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(3)); // done steps
    expect(find.text('04'), findsOneWidget); // current step number
  });
}
