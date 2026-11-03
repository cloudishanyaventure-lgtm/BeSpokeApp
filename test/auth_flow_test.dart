import 'dart:convert';

import 'package:bespoke_customer/api.dart';
import 'package:bespoke_customer/screens/login_screen.dart';
import 'package:bespoke_customer/screens/signup_screen.dart';
import 'package:bespoke_customer/widgets/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    Api.configureForTesting();
  });
  tearDown(() => Api.configureForTesting());

  testWidgets(
    'phone OTP is first and new accounts go to details only after verification',
    (tester) async {
      final calls = <List<Object?>>[];
      Api.configureForTesting(
        client: MockClient((request) async {
          calls.add([request.url.path, jsonDecode(request.body)]);
          return request.url.path.endsWith('/start')
              ? http.Response('', 200)
              : http.Response('{"newAccount":true}', 200);
        }),
      );
      await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
      await tester.enterText(find.byType(TextField).first, '+91 99999 99999');
      await tester.tap(find.text('Send verification code'));
      await tester.pumpAndSettle();
      // The 6th digit verifies on its own; no second tap, no second request.
      await tester.enterText(find.byType(TextField).last, '123456');
      await tester.pumpAndSettle();
      expect(find.byType(SignupScreen), findsOneWidget);
      expect(find.text('Your details'), findsOneWidget);
      expect(calls, [
        ['/api/auth/otp/phone/start', {'phone': '9999999999', 'countryCode': '+91'}],
        ['/api/auth/otp/phone/confirm', {'phone': '9999999999', 'countryCode': '+91', 'code': '123456'}],
      ]);
      expect(Api.isSignedIn, isFalse);
    },
  );

  testWidgets('switching to email clears phone verification state', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.enterText(find.byType(TextField), '9999999999');
    await tester.tap(find.text('Use email instead'));
    await tester.pumpAndSettle();
    expect(find.text('EMAIL ADDRESS'), findsOneWidget);
    expect(find.text('9999999999'), findsNothing);
    expect(find.text('Send verification code'), findsOneWidget);
  });

  testWidgets('number is normalised, bad numbers never reach the server', (
    tester,
  ) async {
    final bodies = <Object?>[];
    Api.configureForTesting(
      client: MockClient((request) async {
        bodies.add(jsonDecode(request.body));
        return http.Response('', 200);
      }),
    );
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.enterText(find.byType(TextField), '12345 67890');
    await tester.tap(find.text('Send verification code'));
    await tester.pump();
    expect(find.text('Enter a valid 10-digit mobile number for India.'), findsOneWidget);
    expect(bodies, isEmpty);

    await tester.enterText(find.byType(TextField), '098765 43210');
    await tester.tap(find.text('Send verification code'));
    await tester.pumpAndSettle();
    expect(bodies, [
      {'phone': '9876543210', 'countryCode': '+91'},
    ]);
    // Resend is locked for 30 s, then unlocks.
    expect(find.text('Resend code in 30s'), findsOneWidget);
    await tester.tap(find.text('Resend code in 30s'));
    await tester.pump();
    expect(bodies, hasLength(1));
    await tester.pump(const Duration(seconds: 31));
    expect(find.text('Resend code'), findsOneWidget);

    // System back on the code step returns to the number step, not out.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Send verification code'), findsOneWidget);
    expect(find.text('098765 43210'), findsOneWidget);
  });

  testWidgets('server field errors show without the field prefix; wrong code', (
    tester,
  ) async {
    Api.configureForTesting(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/start')) return http.Response('', 200);
        return http.Response(
          '{"status":400,"message":"Invalid or expired code"}',
          400,
        );
      }),
    );
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.enterText(find.byType(TextField), '9876543210');
    await tester.tap(find.text('Send verification code'));
    await tester.pumpAndSettle();
    // Typing the 6th digit verifies without tapping the button.
    await tester.enterText(find.byType(TextField).last, '111111');
    await tester.pumpAndSettle();
    expect(find.text('Invalid or expired code'), findsOneWidget);
    expect(Api.isSignedIn, isFalse);

    Api.configureForTesting(
      client: MockClient(
        (_) async => http.Response(
          '{"message":"phone: Enter your 10-digit WhatsApp number","fieldErrors":{"phone":"Enter your 10-digit WhatsApp number"}}',
          400,
        ),
      ),
    );
    await tester.tap(find.text('Use a different number'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send verification code'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your 10-digit WhatsApp number'), findsOneWidget);
  });

  testWidgets('expired code during signup sends the user back to resend', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 4200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    Api.configureForTesting(
      client: MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/start')) return http.Response('', 200);
        if (path.endsWith('/confirm')) {
          return http.Response('{"newAccount":true}', 200);
        }
        return http.Response(
          '{"status":400,"message":"Invalid or expired code"}',
          400,
        );
      }),
    );
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.enterText(find.byType(TextField), '9876543210');
    await tester.tap(find.text('Send verification code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '123456');
    await tester.pumpAndSettle();
    expect(find.byType(SignupScreen), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Ananya Rao');
    await tester.enterText(find.byType(TextFormField).at(1), 'a@b.co');
    await tester.tap(find.text('Choose your city'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownMenuItem<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose your property type'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownMenuItem<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create my account'));
    await tester.pumpAndSettle();
    expect(find.byType(SignupScreen), findsNothing);
    expect(
      find.text('That code has expired. Tap Resend code to get a new one.'),
      findsOneWidget,
    );
  });

  testWidgets('signup shows server field errors under the input', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 4200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    Api.configureForTesting(
      client: MockClient(
        (_) async => http.Response(
          '{"message":"An account with this email already exists","fieldErrors":{"email":"already registered"}}',
          400,
        ),
      ),
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: SignupScreen(verifiedIdentifier: '9876543210', verifiedCode: '123456'),
      ),
    );
    await tester.enterText(find.byType(TextFormField).at(0), 'Ananya Rao');
    await tester.enterText(find.byType(TextFormField).at(1), 'a@b.co');
    await tester.tap(find.text('Choose your city'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownMenuItem<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose your property type'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownMenuItem<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create my account'));
    await tester.pumpAndSettle();
    expect(find.text('already registered'), findsOneWidget);
    expect(find.byType(SignupScreen), findsOneWidget);
    // Editing the field clears the server error.
    await tester.enterText(find.byType(TextFormField).at(1), 'c@d.co');
    await tester.pump();
    expect(find.text('already registered'), findsNothing);
  });

  testWidgets('country picker: other countries send +E.164, OTP stops at 6 digits', (
    tester,
  ) async {
    final bodies = <Object?>[];
    Api.configureForTesting(
      client: MockClient((request) async {
        bodies.add(jsonDecode(request.body));
        return http.Response('', 200);
      }),
    );
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    expect(find.text('+91'), findsOneWidget);

    await tester.tap(find.text('+91'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'emir');
    await tester.pumpAndSettle();
    await tester.tap(find.text('United Arab Emirates'));
    await tester.pumpAndSettle();
    expect(find.text('+971'), findsOneWidget);

    // UAE numbers are 9 digits: a 10-digit Indian-style number is refused locally.
    await tester.enterText(find.byType(TextField), '98765 43210');
    await tester.tap(find.text('Send verification code'));
    await tester.pump();
    expect(find.textContaining('9-digit mobile number for United Arab Emirates'), findsOneWidget);
    expect(bodies, isEmpty);

    // A pasted +971 / trunk 0 is stripped; the API gets the national number + code.
    await tester.enterText(find.byType(TextField), '+971 050 123 4567');
    await tester.tap(find.text('Send verification code'));
    await tester.pumpAndSettle();
    expect(bodies, [
      {'phone': '501234567', 'countryCode': '+971'},
    ]);
    expect(find.textContaining('+971 501234567'), findsOneWidget);

    // Typing or pasting more than 6 digits keeps only 6.
    await tester.enterText(find.byType(TextField).last, '12345678');
    await tester.pump();
    final code = tester.widget<TextField>(find.byType(TextField).last);
    expect(code.controller!.text, '123456');
  });

  testWidgets('phone number hint fills the number and its country once', (
    tester,
  ) async {
    var asked = 0;
    const channel = MethodChannel('bespoke/native');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'phoneHint') return null;
      asked++;
      return '+971501234567';
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.text('501234567'), findsOneWidget);
    expect(find.text('+971'), findsOneWidget);

    // Cleared and tapped again: the sheet isn't forced on the user twice.
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(asked, 1);
  });

  testWidgets('SMS code is read and verified; listening starts before each send', (
    tester,
  ) async {
    final events = <String>[];
    Api.configureForTesting(
      client: MockClient((request) async {
        events.add(request.url.path);
        return request.url.path.endsWith('/start')
            ? http.Response('', 200)
            : http.Response('{"newAccount":true}', 200);
      }),
    );
    const channel = MethodChannel('sms_autofill');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      events.add(call.method);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    Future<void> sms(String code) async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'sms_autofill',
        const StandardMethodCodec().encodeMethodCall(MethodCall('smscode', code)),
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await sms('111111'); // before a code was requested: ignored
    expect(events, isEmpty);

    await tester.enterText(find.byType(TextField).first, '9999999999');
    await tester.tap(find.text('Send verification code'));
    await tester.pumpAndSettle();
    expect(events, ['listenForCode', '/api/auth/otp/phone/start']);

    await sms('123456');
    expect(events.last, '/api/auth/otp/phone/confirm');
    expect(find.byType(SignupScreen), findsOneWidget);
  });

  test('register sends +E.164 for non-Indian numbers, bare 10 digits for India', () {
    final uae = countries.firstWhere((c) => c.dial == '971');
    expect(uae.registerPhone('501234567'), '+971501234567');
    expect(countries.first.registerPhone('9876543210'), '9876543210');
  });
}
