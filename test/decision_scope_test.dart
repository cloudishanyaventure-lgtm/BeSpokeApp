import 'package:bespoke_customer/api.dart';
import 'package:bespoke_customer/models.dart';
import 'package:bespoke_customer/screens/design_detail_screen.dart';
import 'package:bespoke_customer/screens/proposal_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  int writes = 0;
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    writes = 0;
    Api.configureForTesting(
      token: 'test',
      leadId: 412,
      client: MockClient((r) async {
        writes++;
        return http.Response('{}', 200);
      }),
    );
    Api.contexts.value = [
      ProjectContext.fromJson({'leadId': 500}),
    ];
  });
  tearDown(() => Api.configureForTesting());

  testWidgets('drawing approval cannot dispatch after entry project changes', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: DesignDetailScreen(
          Drawing.fromJson({
            'id': 7,
            'leadId': 412,
            'title': 'Kitchen',
            'status': 'APPROVED',
          }),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await Api.selectProject(Api.contexts.value.single);
    await tester.tap(find.text('Approve design'));
    await tester.pumpAndSettle();
    expect(writes, 0);
    expect(find.textContaining('Your project changed.'), findsOneWidget);
  });

  testWidgets('quote approval rechecks project after its confirmation dialog', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: ProposalDetailScreen(
          Quote.fromJson({
            'id': 3,
            'title': 'Kitchen quote',
            'status': 'SENT',
            'total': 12000,
          }),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Approve proposal'));
    await tester.tap(find.text('Approve proposal'));
    await tester.pumpAndSettle();
    await Api.selectProject(Api.contexts.value.single);
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(writes, 0);
    expect(find.textContaining('Your project changed.'), findsOneWidget);
  });
}
