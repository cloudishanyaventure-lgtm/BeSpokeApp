import 'dart:async';

import 'package:bespoke_customer/api.dart';
import 'package:bespoke_customer/models.dart';
import 'package:bespoke_customer/screens/brief_wizard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

RequirementForm _form() => RequirementForm.fromJson({
  'status': 'DRAFT',
  'projectSegment': 'Residential',
  'scopeOfWork': 'Full home interiors',
  'rooms': [
    {
      'roomType': 'KITCHEN',
      'label': 'Kitchen',
      'lengthFt': 12.5,
      'widthFt': 9.0,
      'heightFt': 10.0,
      'depthFt': 2.0,
      'items': [],
    },
  ],
});

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    Api.configureForTesting(leadId: 412);
  });

  testWidgets('loading and failed prefill cannot save replacement payloads', (
    tester,
  ) async {
    final load = Completer<RequirementForm?>();
    var writes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: BriefWizardScreen(
          loadForm: () => load.future,
          saveScalars: (_) async {
            writes++;
          },
          saveRoomList: (_) async {
            writes++;
          },
        ),
      ),
    );
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Save & exit'))
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(writes, 0);
    load.completeError(ApiException('Cannot load', 0));
    await tester.pumpAndSettle();
    expect(find.textContaining('Cannot load'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Save & exit'))
          .onPressed,
      isNull,
    );
    expect(writes, 0);
  });

  testWidgets('step save finishes before exit and rooms retain dimensions', (
    tester,
  ) async {
    final pending = Completer<void>();
    var scalarWrites = 0;
    List<Map<String, dynamic>>? savedRooms;
    await tester.pumpWidget(
      MaterialApp(
        home: BriefWizardScreen(
          loadForm: () async => _form(),
          saveScalars: (_) async {
            scalarWrites++;
            if (scalarWrites == 1) await pending.future;
          },
          saveRoomList: (rooms) async {
            savedRooms = rooms;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(scalarWrites, 1);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Save & exit'))
          .onPressed,
      isNull,
    );
    expect(savedRooms, isNull);
    pending.complete();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save & exit'));
    await tester.pumpAndSettle();
    expect(scalarWrites, 2);
    expect(savedRooms!.single, containsPair('lengthFt', 12.5));
    expect(savedRooms!.single, containsPair('widthFt', 9.0));
    expect(savedRooms!.single, containsPair('heightFt', 10.0));
    expect(savedRooms!.single, containsPair('depthFt', 2.0));
  });

  testWidgets('failed save keeps edits and back asks to save or discard', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BriefWizardScreen(
          loadForm: () async => _form(),
          saveScalars: (_) async {
            throw ApiException('Offline', 0);
          },
          saveRoomList: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '1800');
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.textContaining("Couldn't save"), findsOneWidget);
    expect(find.text('1800'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Save your brief?'), findsOneWidget);
    expect(find.text('Discard changes'), findsOneWidget);
  });

  testWidgets('discard exits through PopScope without writing', (tester) async {
    var writes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => BriefWizardScreen(
                    loadForm: () async => _form(),
                    saveScalars: (_) async {
                      writes++;
                    },
                    saveRoomList: (_) async {
                      writes++;
                    },
                  ),
                ),
              ),
              child: const Text('Open brief'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open brief'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '2000');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Save your brief?'), findsOneWidget);
    await tester.tap(find.text('Discard changes'));
    await tester.pumpAndSettle();
    expect(find.text('Open brief'), findsOneWidget);
    expect(find.byType(BriefWizardScreen), findsNothing);
    expect(writes, 0);
  });

  test(
    'rooms replacement preserves known dimensions without server fields',
    () {
      final payload = roomsPayload([
        {
          'id': 2,
          'roomType': 'KITCHEN',
          'label': 'Kitchen',
          'lengthFt': 12.5,
          'widthFt': 9.0,
          'heightFt': 10.0,
          'depthFt': 2.0,
          'sortOrder': 8,
          'items': [
            {'category': 'Storage', 'item': 'Cabinet'},
            {'category': '', 'item': 'invalid'},
          ],
        },
      ]).single;
      expect(payload, containsPair('lengthFt', 12.5));
      expect(payload.containsKey('id'), false);
      expect(payload.containsKey('sortOrder'), false);
      expect(payload['items'], hasLength(1));
    },
  );
}
