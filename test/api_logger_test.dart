import 'package:bespoke_customer/api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:logger/logger.dart';

void main() {
  test('ApiLogger passes responses through and masks secrets', () async {
    final memory = MemoryOutput();
    final client = ApiLogger(
      MockClient(
        (_) async => http.Response(
          '{"token":"abc.def","user":{"id":7}}',
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
      logger: Logger(printer: PrettyPrinter(colors: false), output: memory, filter: ProductionFilter()),
    );
    final res = await client.post(
      Uri.parse('https://x.test/api/auth/verify-otp'),
      headers: {'Authorization': 'Bearer secret-token'},
      body: '{"phone":"9999999999","otp":123456}',
    );

    expect(res.statusCode, 200);
    expect(res.body, '{"token":"abc.def","user":{"id":7}}');
    final out = memory.buffer.expand((e) => e.lines).join('\n');
    expect(out, contains('POST https://x.test/api/auth/verify-otp'));
    expect(out, contains('"otp": "***"'));
    expect(out, contains('"token": "***"'));
    expect(out, isNot(contains('123456')));
    expect(out, isNot(contains('abc.def')));
    expect(out, isNot(contains('secret-token')));
  });
}
