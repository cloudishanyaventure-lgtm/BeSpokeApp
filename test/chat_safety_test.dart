import 'dart:async';

import 'package:bespoke_customer/api.dart';
import 'package:bespoke_customer/models.dart';
import 'package:bespoke_customer/screens/chat_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

Message _message(int id, String body) =>
    Message.fromJson({'id': id, 'senderRole': 'CUSTOMER', 'body': body});

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    Api.configureForTesting(leadId: 412);
  });

  testWidgets('send success keeps a newly typed composer draft', (
    tester,
  ) async {
    final send = Completer<Message>();
    await tester.pumpWidget(
      MaterialApp(
        home: ChatScreen(
          loadMessages: () async => [],
          loadJourney: () async => Journey.fromJson({}),
          sendMessage: (_) => send.future,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Hello');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'A second question');
    send.complete(_message(1, 'Hello'));
    await tester.pumpAndSettle();
    expect(find.text('Hello'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'A second question',
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('older poll cannot remove a successfully sent message', (
    tester,
  ) async {
    final poll = Completer<List<Message>>();
    var reads = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ChatScreen(
          loadMessages: () {
            reads++;
            return reads == 1 ? Future.value([]) : poll.future;
          },
          loadJourney: () async => Journey.fromJson({}),
          sendMessage: (_) async => _message(1, 'Keep this message'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    expect(reads, 2);
    await tester.enterText(find.byType(TextField), 'Keep this message');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();
    poll.complete([]);
    await tester.pumpAndSettle();
    expect(find.text('Keep this message'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
