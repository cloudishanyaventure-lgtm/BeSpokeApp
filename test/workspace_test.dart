import 'dart:convert';

import 'package:bespoke_customer/api.dart';
import 'package:bespoke_customer/models.dart';
import 'package:bespoke_customer/screens/schedule_screen.dart';
import 'package:bespoke_customer/screens/site_visits_screen.dart';
import 'package:bespoke_customer/screens/workspace_screen.dart';
import 'package:bespoke_customer/theme.dart';
import 'package:bespoke_customer/widgets/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

// Shapes copied from MOBILE_API_CONTRACT.md §2–§4.
final _fixtures = <String, Object>{
  '/api/my/journey': {
    'lead': {'id': 412, 'status': 'PROPOSAL_SENT'},
    'company': {'name': 'Studio Malabar', 'city': 'Bengaluru', 'phone': '9876543210', 'rating': 4.6, 'ratingCount': 12},
    'designer': {'name': 'Asha Menon', 'title': 'Principal Architect', 'registrationNo': 'CA/2012/58914'},
    'transferState': 'ACCEPTED',
  },
  '/api/my/requirement-form': {
    'id': 1, 'status': 'LOCKED', 'totalAreaSqft': 2400, 'spaceType': 'DUPLEX',
    'colourPalette': 'Warm neutrals', 'woodTone': 'WALNUT', 'metalFinish': '',
    'prdSentForReviewAt': '2026-10-20T10:00:00Z', 'prdApprovedAt': null,
  },
  '/api/my/quotes': [
    {'id': 1, 'title': 'Interiors', 'status': 'SENT', 'total': 1000, 'items': []},
  ],
  '/api/my/invoices': [
    {'id': 1, 'status': 'PAID', 'total': 100, 'paid': 100, 'balance': 0, 'payments': []},
    {'id': 2, 'status': 'SENT', 'total': 24800, 'paid': 0, 'balance': 24800, 'dueDate': '2026-11-02', 'payments': []},
  ],
  '/api/my/drawings': [
    {'id': 88, 'leadId': 412, 'title': 'Kitchen', 'status': 'APPROVED'},
    {'id': 89, 'leadId': 412, 'title': 'Living', 'status': 'FINAL'},
    {'id': 90, 'leadId': 500, 'title': 'Other project', 'status': 'APPROVED'},
  ],
  '/api/my/execution-schedule': {
    'id': 7, 'leadId': 412, 'status': 'APPROVED', 'endDate': '2027-05-28',
    'items': [{'id': 1, 'label': 'Civil', 'status': 'COMPLETED', 'orderIndex': 0}],
  },
};

void main() {
  final seen = <String, String?>{};
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    seen.clear();
    Api.configureForTesting(
      token: 't',
      leadId: 412,
      client: MockClient((r) async {
        seen[r.url.path] = r.headers['X-Project-Lead'];
        if (r.url.path == '/api/site-visits') return http.Response('{"message":"boom"}', 500);
        if (r.url.path == '/api/my/drawing-schedule') return http.Response('{"message":"none"}', 404);
        final body = _fixtures[r.url.path];
        return body == null ? http.Response('{}', 404) : http.Response(jsonEncode(body), 200);
      }),
    );
    Api.contexts.value = [
      ProjectContext.fromJson({'leadId': 412, 'name': 'Ananya Rao · 4BHK Duplex', 'city': 'Bengaluru'}),
    ];
  });
  tearDown(() => Api.configureForTesting());

  testWidgets('workspace renders contract data with partial failures', (tester) async {
    tester.view.physicalSize = const Size(1080, 12000);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: const MediaQuery(
        data: MediaQueryData(disableAnimations: true, size: Size(415, 4600)),
        child: Scaffold(body: ProjectsScreen()),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Ananya Rao · 4BHK Duplex'), findsOneWidget);
    expect(find.text('#BSP-412'), findsOneWidget);
    expect(find.text('PROPOSAL SENT'), findsOneWidget); // phase pill
    expect(find.text('Bengaluru · 2,400 sq.ft Duplex'), findsOneWidget);
    // Studio & custodians.
    expect(find.text('Studio Malabar'), findsOneWidget);
    expect(find.text('Asha Menon'), findsOneWidget);
    expect(find.text('COA #CA/2012/58914'), findsOneWidget);
    expect(find.text('Direct Hotline · 9876543210'), findsOneWidget);
    // Binders: real status pills and footers.
    expect(find.textContaining(RegExp(r'^\d Active Binders?$')), findsOneWidget);
    expect(find.text('Locked & Approved'), findsOneWidget);
    expect(find.text('Review'), findsOneWidget); // PRD awaiting
    expect(find.text('Next due: ₹24,800'), findsOneWidget);
    // Only this project's drawings (lead 500 filtered out).
    expect(find.text('1 Awaiting You'), findsOneWidget);
    expect(find.text('Kitchen waiting'), findsOneWidget);
    expect(find.text('1 Approved GFC'), findsOneWidget);
    // Failed request is not "0 visits"; 404 schedule is "Coming soon".
    expect(find.text("Couldn't load · pull to retry"), findsOneWidget);
    expect(find.text('Coming soon'), findsOneWidget);
    expect(find.text('Handover: 28 May 2027'), findsOneWidget);
    // Palette: empty values omitted; the old brief nudge is gone.
    expect(find.text('Walnut'), findsOneWidget);
    expect(find.text('Warm neutrals'), findsOneWidget);
    expect(find.text('Complete your profile'), findsNothing);
    // Every scoped call carried the selected project.
    expect(seen['/api/my/journey'], '412');
    expect(seen['/api/site-visits'], '412');
  });

  testWidgets('the review sheet asks before a review is shown publicly', (tester) async {
    Map<String, dynamic>? sent;
    Api.configureForTesting(
      token: 't',
      leadId: 412,
      client: MockClient((r) async {
        if (r.method == 'POST' && r.url.path == '/api/my/review') {
          sent = jsonDecode(r.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({'stars': 5, 'publicOk': true}), 200);
        }
        if (r.url.path == '/api/site-visits') return http.Response('{"message":"boom"}', 500);
        final body = _fixtures[r.url.path];
        return body == null ? http.Response('{}', 404) : http.Response(jsonEncode(body), 200);
      }),
    );
    tester.view.physicalSize = const Size(1080, 12000);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: const MediaQuery(
        data: MediaQueryData(disableAnimations: true, size: Size(415, 4600)),
        child: Scaffold(body: ProjectsScreen()),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('4.6'));
    await tester.pumpAndSettle();
    expect(find.text('BeSpoke may show this review on the designer’s page'), findsOneWidget);
    await tester.tap(find.byTooltip('5 stars'));
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save review'));
    await tester.pumpAndSettle();
    expect(sent, {'stars': 5, 'publicOk': true});
  });

  test('visit completion ignores cancelled and guards zero', () {
    SiteVisit v(String s) => SiteVisit.fromJson({'id': 1, 'status': s});
    expect(visitCompletionPct([]), isNull);
    expect(visitCompletionPct([v('CANCELLED')]), isNull);
    expect(visitCompletionPct([v('COMPLETED'), v('SCHEDULED'), v('CANCELLED')]), 50);
  });

  test('date-only values stay calendar dates', () {
    expect(calendarDate('2026-05-28'), DateTime(2026, 5, 28));
    expect(calendarDate(null), isNull);
    expect(calendarDate('bad'), isNull);
  });

  test('compact money', () {
    expect(compactMoney(2480000), '₹24.8L');
    expect(compactMoney(620000), '₹6.2L');
    expect(compactMoney(500000), '₹5L');
    expect(compactMoney(12000000), '₹1.2Cr');
    expect(compactMoney(24800), '₹24,800');
  });

  test('palette swatch guesses from finish names', () {
    expect(swatchFor('Brushed Brass'), const Color(0xFFC9A54A));
    expect(swatchFor('Basalt Slate'), const Color(0xFF3A3533));
    expect(swatchFor('Something new'), terra);
  });

  test('contact links', () {
    expect(whatsAppUrl('98765 43210'), 'https://wa.me/919876543210');
    expect(whatsAppUrl('+44 7700 900123'), 'https://wa.me/447700900123');
    expect(telUrl('+91 98765-43210'), 'tel:+919876543210');
  });
}
