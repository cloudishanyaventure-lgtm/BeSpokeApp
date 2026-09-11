import 'package:bespoke_customer/models.dart';
import 'package:bespoke_customer/screens/design_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  testWidgets('Superseded versions retain their identity and offer no decision buttons', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final design = Drawing.fromJson({
      'id': 7, 'title': 'Kitchen', 'status': 'APPROVED', 'revisionNumber': 2,
      'previousRevisionId': 4, 'supersededAt': '2026-09-11T00:00:00Z',
    });
    await tester.pumpWidget(MaterialApp(home: DesignDetailScreen(design)));
    await tester.pumpAndSettle();
    expect(find.text('Kitchen · V2'), findsOneWidget);
    expect(find.textContaining('Previous version'), findsOneWidget);
    expect(find.text('Approve design'), findsNothing);
    expect(find.text('Request changes'), findsNothing);
  });
  testWidgets('Customer revision feedback remains visible on its original version', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: DesignDetailScreen(Drawing.fromJson({
      'id': 4, 'title': 'Kitchen', 'status': 'CHANGES_REQUESTED', 'revisionNumber': 1,
      'rejectionReason': 'Use lighter oak',
    }))));
    await tester.pumpAndSettle();
    expect(find.text('Use lighter oak'), findsOneWidget);
    expect(find.text('Approve design'), findsNothing);
  });
}
