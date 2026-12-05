import 'dart:async';
import 'dart:convert';

import 'package:bespoke_customer/api.dart';
import 'package:bespoke_customer/models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _user = {
  'id': 7,
  'name': 'Test Customer',
  'email': 'test@example.com',
  'role': 'CUSTOMER',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (_) async => null,
        );
    Api.configureForTesting();
  });
  tearDown(() => Api.configureForTesting());

  test(
    'phone OTP start accepts a bodyless success without customer credentials',
    () async {
      Api.configureForTesting(
        token: 'existing',
        client: MockClient((request) async {
          expect(request.url.path, '/api/auth/otp/phone/start');
          expect(jsonDecode(request.body), {'phone': '9999999999', 'countryCode': '+91'});
          expect(request.headers['Authorization'], isNull);
          return http.Response('', 200);
        }),
      );
      expect(
        await Api.otpRequest('9999999999', phone: true),
        contains('SMS'),
      );
    },
  );

  test(
    'new-account OTP outcome never requires or persists missing token/user',
    () async {
      Api.configureForTesting(
        client: MockClient((request) async {
          expect(request.url.path, '/api/auth/otp/confirm');
          return http.Response('{"newAccount":true}', 200);
        }),
      );
      final result = await Api.otpVerify('test@example.com', '123456');
      expect(result.newAccount, isTrue);
      expect(result.user, isNull);
      expect(Api.isSignedIn, isFalse);
    },
  );

  test(
    'existing customer receives a session; partner response is rejected',
    () async {
      Api.configureForTesting(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({'token': 'test-token', 'user': _user}),
            200,
          ),
        ),
      );
      final result = await Api.otpVerify('9999999999', '123456', phone: true);
      expect(result.user?.id, 7);
      expect(Api.isSignedIn, isTrue);
      Api.configureForTesting(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'token': 'partner-token',
              'user': {..._user, 'role': 'DESIGNER'},
            }),
            200,
          ),
        ),
      );
      await expectLater(
        Api.otpVerify('test@example.com', '123456'),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 403)),
      );
      expect(Api.isSignedIn, isFalse);
    },
  );

  test(
    'drawings are filtered by selected lead and internal work stays hidden',
    () async {
      Api.configureForTesting(
        token: 'test',
        leadId: 412,
        client: MockClient((request) async {
          expect(request.headers['X-Project-Lead'], '412');
          return http.Response(
            jsonEncode([
              {
                'id': 1,
                'leadId': 412,
                'status': 'APPROVED',
                'section': 'ELECTRIC',
              },
              {'id': 2, 'leadId': 500, 'status': 'FINAL'},
              {'id': 3, 'leadId': 412, 'status': 'WIP'},
              {'id': 4, 'status': 'APPROVED'},
            ]),
            200,
          );
        }),
      );
      final drawings = await Api.drawings();
      expect(drawings.map((d) => d.id), [1]);
      expect(drawings.single.section, 'ELECTRIC');
    },
  );

  test(
    'project restoration validates the saved lead against current membership',
    () async {
      SharedPreferences.setMockInitialValues({
        'customer_project_7': 999,
        'customer_project_8': 412,
      });
      Api.configureForTesting(
        token: 'test',
        client: MockClient((request) async {
          if (request.url.path == '/api/me') {
            return http.Response(jsonEncode(_user), 200);
          }
          expect(request.url.path, '/api/my/project-contexts');
          return http.Response(
            '[{"leadId":412,"name":"First home"},{"leadId":500,"name":"Second home"}]',
            200,
          );
        }),
      );
      await Api.initializeProjects();
      expect(Api.selectedLeadId.value, 412);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('customer_project_7'), 412);
      await Api.selectProject(Api.contexts.value.last);
      expect(Api.selectedLeadId.value, 500);
      expect(prefs.getInt('customer_project_7'), 500);
      await expectLater(
        Api.selectProject(ProjectContext.fromJson({'leadId': 999})),
        throwsA(isA<ApiException>()),
      );
    },
  );

  test(
    'late project response is rejected after switching; request retained old header',
    () async {
      final response = Completer<http.Response>();
      Api.configureForTesting(
        token: 'test',
        leadId: 412,
        client: MockClient((request) {
          expect(request.headers['X-Project-Lead'], '412');
          return response.future;
        }),
      );
      Api.contexts.value = [
        ProjectContext.fromJson({'leadId': 500}),
      ];
      final oldRead = Api.journey();
      final expectation = expectLater(
        oldRead,
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 0)),
      );
      await Api.selectProject(Api.contexts.value.single);
      response.complete(http.Response('{}', 200));
      await expectation;
    },
  );

  test(
    'no selected project prevents scoped writes but orders remain account-wide',
    () async {
      var calls = 0;
      Api.configureForTesting(
        token: 'test',
        client: MockClient((request) async {
          calls++;
          expect(request.url.path, '/api/my/orders');
          return http.Response('[{"id":1},{"id":2}]', 200);
        }),
      );
      await expectLater(Api.saveRooms([]), throwsA(isA<ApiException>()));
      expect(calls, 0);
      expect((await Api.orders()).length, 2);
    },
  );

  test(
    'private files reject external references and preserve Bearer/project headers',
    () async {
      var calls = 0;
      Api.configureForTesting(
        token: 'test',
        leadId: 412,
        client: MockClient((request) async {
          calls++;
          expect(request.url.path, '/api/site-visits/photos/9');
          expect(request.headers['Authorization'], 'Bearer test');
          expect(request.headers['X-Project-Lead'], '412');
          expect(request.followRedirects, isFalse);
          return http.Response.bytes([1, 2, 3], 200);
        }),
      );
      await expectLater(
        Api.privateFile('https://example.com/api/documents/1/content'),
        throwsA(isA<ApiException>()),
      );
      expect(calls, 0);
      expect(await Api.privateFile('/api/site-visits/photos/9'), [1, 2, 3]);
    },
  );

  test('late old-session 401 cannot log out the current session', () async {
    final response = Completer<http.Response>();
    Api.configureForTesting(
      token: 'old',
      leadId: 412,
      client: MockClient((_) => response.future),
    );
    final request = Api.me();
    final expectation = expectLater(request, throwsA(isA<ApiException>()));
    Api.configureForTesting(token: 'new', leadId: 500);
    response.complete(http.Response('{"message":"Expired"}', 401));
    await expectation;
    expect(Api.isSignedIn, isTrue);
    expect(Api.selectedLeadId.value, 500);
  });

  test(
    'drawing discussion uses exact query/body fields and schedule 404 is unavailable',
    () async {
      var calls = 0;
      Api.configureForTesting(
        token: 'test',
        leadId: 412,
        client: MockClient((request) async {
          calls++;
          if (calls == 1) {
            expect(request.url.queryParameters, {'drawingId': '88'});
            return http.Response('[]', 200);
          }
          if (calls == 2) {
            expect(jsonDecode(request.body), {
              'body': 'Move island',
              'drawingId': 88,
            });
            return http.Response(
              '{"id":1,"drawingId":88,"body":"Move island"}',
              200,
            );
          }
          expect(request.url.path, '/api/my/drawing-schedule');
          return http.Response('{"message":"Not published"}', 404);
        }),
      );
      await Api.messages(drawingId: 88);
      expect(
        (await Api.sendMessage('Move island', drawingId: 88)).drawingId,
        88,
      );
      expect(await Api.schedule(execution: false), isNull);
    },
  );

  test(
    'expired-session cleanup cannot erase a fresh sign-in in storage',
    () async {
      final deletionStarted = Completer<void>();
      final releaseDeletion = Completer<void>();
      final writes = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            (call) async {
              writes.add(call.method);
              if (call.method == 'delete') {
                deletionStarted.complete();
                await releaseDeletion.future;
              }
              return null;
            },
          );
      Api.configureForTesting(
        token: 'old',
        userId: 7,
        client: MockClient((request) async {
          if (request.url.path == '/api/me') {
            return http.Response('{"message":"Expired"}', 401);
          }
          return http.Response(
            jsonEncode({'token': 'fresh', 'user': _user}),
            200,
          );
        }),
      );
      final expired = expectLater(Api.me(), throwsA(isA<ApiException>()));
      await deletionStarted.future;
      final fresh = Api.otpVerify('test@example.com', '123456');
      releaseDeletion.complete();
      await expired;
      expect((await fresh).user?.id, 7);
      expect(writes, ['delete', 'write']);
      expect(Api.isSignedIn, isTrue);
      expect(Api.authenticated.value, isTrue);
    },
  );

  test(
    'registration requires verification and forwards the documented code field',
    () async {
      var calls = 0;
      Api.configureForTesting(
        client: MockClient((request) async {
          calls++;
          expect(request.url.path, '/api/auth/register');
          expect(jsonDecode(request.body), {
            'name': 'Test Customer',
            'email': 'test@example.com',
            'phone': '9999999999',
            'city': 'Delhi',
            'propertyType': 'APARTMENT',
            'phoneCode': '123456',
            'country': 'IN',
          });
          return http.Response(
            jsonEncode({'token': 'registered', 'user': _user}),
            200,
          );
        }),
      );
      await expectLater(
        Api.register(
          name: 'Test Customer',
          email: 'test@example.com',
          phone: '9999999999',
          city: 'Delhi',
          propertyType: 'APARTMENT',
        ),
        throwsA(isA<ApiException>()),
      );
      expect(calls, 0);
      await Api.register(
        name: 'Test Customer',
        email: 'test@example.com',
        phone: '9999999999',
        city: 'Delhi',
        propertyType: 'APARTMENT',
        phoneCode: '123456',
      );
      expect(calls, 1);
      expect(Api.isSignedIn, isTrue);
    },
  );
}
