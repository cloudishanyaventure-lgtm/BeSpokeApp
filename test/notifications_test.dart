import 'package:bespoke_customer/api.dart';
import 'package:bespoke_customer/models.dart';
import 'package:bespoke_customer/screens/notifications_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  testWidgets('Opening and dismissing notifications never marks them read', (
    tester,
  ) async {
    var writes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationsScreen(
          loadNotifications: () async => [
            AppNotification.fromJson({
              'id': 1,
              'title': 'Design ready',
              'body': 'Review your living room',
              'link': '/my/designs',
            }),
          ],
          readAll: () async {
            writes++;
          },
          readNotification: (_) async {
            writes++;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Design ready'), findsOneWidget);
    expect(writes, 0);
    await tester.pumpWidget(const SizedBox());
    expect(writes, 0);
  });
  testWidgets('Failed mark-all keeps notifications unread and allows retry', (
    tester,
  ) async {
    var attempts = 0;
    var read = false;
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationsScreen(
          loadNotifications: () async => [
            AppNotification.fromJson({
              'id': 1,
              'title': 'Design ready',
              'body': 'Review your room',
              'readAt': read ? '2026-09-08T10:00:00Z' : null,
            }),
          ],
          readAll: () async {
            attempts++;
            if (attempts == 1) throw ApiException('Try again', 0);
            read = true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark all read'));
    await tester.pumpAndSettle();
    expect(read, false);
    expect(find.textContaining('Try again'), findsOneWidget);
    await tester.tap(find.text('Mark all read'));
    await tester.pumpAndSettle();
    expect(read, true);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Mark all read'))
          .onPressed,
      isNull,
    );
  });
}
