import 'dart:convert';

import 'package:bespoke_customer/api.dart';
import 'package:bespoke_customer/models.dart';
import 'package:bespoke_customer/screens/shell.dart';
import 'package:bespoke_customer/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    Api.configureForTesting(
      token: 'test',
      leadId: 412,
      client: MockClient((r) async {
        if (r.url.path == '/api/me') {
          return http.Response(
            jsonEncode({'id': 1, 'role': 'CUSTOMER', 'name': 'Test Customer'}),
            200,
          );
        }
        return http.Response('{"count":0}', 200);
      }),
    );
    Api.contexts.value = [
      ProjectContext.fromJson({'leadId': 412, 'name': 'First home'}),
      ProjectContext.fromJson({'leadId': 500, 'name': 'Second home'}),
    ];
  });
  tearDown(() => Api.configureForTesting());

  Widget shell({bool reduceMotion = false}) => MaterialApp(
    theme: buildTheme(),
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: const Shell(
        ordersBody: _Counter('Orders'),
        designsBody: _Counter('Design'),
      ),
    ),
  );

  testWidgets(
    'four tabs retain each tab state and start on Home',
    (tester) async {
      await tester.pumpWidget(shell());
      await tester.pumpAndSettle();
      expect(find.text('Orders count 0'), findsOneWidget);
      expect(find.text('My Projects'), findsNothing);
      for (final tab in ['HOME', 'MY DESIGNS', 'SITE VISIT', 'SUPPORT']) {
        expect(find.text(tab), findsWidgets);
      }
      await tester.tap(find.text('MY DESIGNS'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Design count 0'));
      await tester.pump();
      await tester.tap(find.text('HOME'));
      await tester.pumpAndSettle();
      expect(find.text('Orders count 0'), findsOneWidget);
      expect(find.text('Switch'), findsNothing); // orders are account-wide
      await tester.tap(find.text('SUPPORT'));
      await tester.pumpAndSettle();
      expect(find.text('Email us'), findsOneWidget);
      await tester.tap(find.text('MY DESIGNS'));
      await tester.pumpAndSettle();
      expect(find.text('Design count 1'), findsOneWidget);
      expect(find.byTooltip('Your account'), findsOneWidget);
    },
  );

  testWidgets('switching projects recreates project-bound tab state', (
    tester,
  ) async {
    await tester.pumpWidget(shell());
    await tester.pumpAndSettle();
    await tester.tap(find.text('MY DESIGNS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Design count 0'));
    await tester.pump();
    // My Designs owns its SWITCH; the shell strip remains on Site Visit.
    expect(find.text('Switch'), findsNothing);
    await tester.tap(find.text('SITE VISIT'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Switch'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Second home'));
    await tester.pumpAndSettle();
    expect(Api.selectedLeadId.value, 500);
    expect(find.text('Second home'), findsOneWidget);
    await tester.tap(find.text('MY DESIGNS'));
    await tester.pumpAndSettle();
    expect(find.text('Design count 0'), findsOneWidget);
    expect(find.text('Design count 1'), findsNothing);
  });

  testWidgets('profile is a secondary route and returns to the same tab', (
    tester,
  ) async {
    await tester.pumpWidget(shell());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Your account'));
    await tester.pumpAndSettle();
    expect(find.text('Your account'), findsOneWidget);
    expect(find.text('Test Customer'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Orders count 0'), findsOneWidget);
  });

  testWidgets('reduced motion disables the added tab fades', (tester) async {
    await tester.pumpWidget(shell(reduceMotion: true));
    await tester.pumpAndSettle();
    for (final fade in tester.widgetList<AnimatedOpacity>(
      find.byType(AnimatedOpacity, skipOffstage: false),
    )) {
      expect(fade.duration, Duration.zero);
    }
  });
}

class _Counter extends StatefulWidget {
  final String name;
  const _Counter(this.name);
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int count = 0;
  @override
  Widget build(BuildContext context) => Center(
    child: TextButton(
      onPressed: () => setState(() => count++),
      child: Text('${widget.name} count $count'),
    ),
  );
}
