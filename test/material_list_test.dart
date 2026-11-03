import 'dart:convert';

import 'package:bespoke_customer/api.dart';
import 'package:bespoke_customer/models.dart';
import 'package:bespoke_customer/screens/discover_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets('material grid tiles lay out without errors', (tester) async {
    Api.configureForTesting(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode([
            {'id': 1, 'name': 'Statuario Marble', 'finish': 'Polished', 'priceMin': 450, 'priceMax': 900, 'priceUnit': 'SQFT'},
            {'id': 2, 'name': 'Teak Veneer', 'priceMin': 120},
          ]),
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );
    await tester.pumpWidget(const MaterialApp(home: MaterialListScreen(slug: 'stone', name: 'Stone')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Statuario Marble'), findsOneWidget);
    expect(find.text('Teak Veneer'), findsOneWidget);
  });

  testWidgets('library shows categories, totals and searches', (tester) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final queries = <Uri>[];
    Api.configureForTesting(
      client: MockClient((req) async {
        queries.add(req.url);
        return http.Response(jsonEncode([{'id': 9, 'name': 'Marble countertop'}]), 200,
            headers: {'content-type': 'application/json'});
      }),
    );
    await tester.pumpWidget(MaterialApp(
      home: MaterialLibraryScreen(
        loadBoard: () async => const Paged([], 0),
        load: () async => [
          {'slug': 'plyboards-laminates', 'name': 'Plyboards & Laminates', 'tagline': 'The carcass', 'materialCount': 57, 'sortOrder': 1},
          {'slug': 'paint-polish', 'name': 'Paint & Polish', 'tagline': 'Film, not colour', 'materialCount': 15, 'sortOrder': 2},
          {'slug': 'hidden', 'name': 'Hidden', 'active': false, 'materialCount': 99},
        ],
      ),
    ));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('72 Materials'), findsOneWidget);
    expect(find.text('2 Categories'), findsOneWidget);
    expect(find.text('57 items'), findsOneWidget);
    expect(find.text('Hidden'), findsNothing);
    expect(find.text('How It Works'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'marble');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Marble countertop'), findsOneWidget);
    expect(queries.single.queryParameters['q'], 'marble');
  });
}
