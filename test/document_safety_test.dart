import 'dart:async';

import 'package:bespoke_customer/api.dart';
import 'package:bespoke_customer/models.dart';
import 'package:bespoke_customer/screens/documents_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

ProjectDocument _doc(int id, String status) => ProjectDocument.fromJson({
  'id': id,
  'name': 'Contract $id',
  'type': 'CONTRACT',
  'status': status,
});

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    Api.configureForTesting(leadId: 412);
  });
  testWidgets('one pending document decision disables every decision button', (
    tester,
  ) async {
    final pending = Completer<ProjectDocument>();
    var decisions = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: DocumentsScreen(
          loadDocuments: () async => [_doc(1, 'SHARED'), _doc(2, 'SHARED')],
          decideDocument: (id, decision, feedback) {
            decisions++;
            return pending.future;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Accept').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Accept'));
    await tester.pump();
    expect(decisions, 1);
    final acceptButtons = tester.widgetList<FilledButton>(
      find.byType(FilledButton),
    );
    final changeButtons = tester.widgetList<OutlinedButton>(
      find.byType(OutlinedButton),
    );
    expect(acceptButtons, hasLength(2));
    expect(changeButtons, hasLength(2));
    expect(acceptButtons.every((b) => b.onPressed == null), true);
    expect(changeButtons.every((b) => b.onPressed == null), true);
    pending.complete(_doc(1, 'ACCEPTED'));
    await tester.pumpAndSettle();
    expect(find.text('ACCEPTED'), findsOneWidget);
    expect(find.text('AWAITING YOUR REVIEW'), findsOneWidget);
  });
}
