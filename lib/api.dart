import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

int _intValue(dynamic value) => value is num ? value.toInt() : 0;

/// Same Spring Boot backend as the web app. Production is the default in every
/// build mode: a localhost fallback is invisible on a real device — it just fails
/// to connect, with nothing in the server logs to show for it.
///
/// Point at a local backend explicitly:
///   flutter run --dart-define=API_URL=http://10.0.2.2:8080   # Android emulator
///   flutter run --dart-define=API_URL=http://localhost:8080  # iOS simulator
String get apiBase {
  const configured = String.fromEnvironment('API_URL');
  // The web app's own origin: /api/* is served by the Spring backend behind it,
  // so these paths return JSON, not Next.js HTML. There is no api. subdomain —
  // it does not resolve.
  if (configured.isEmpty) return 'https://bespokedesign.in';
  return configured.replaceAll(RegExp(r'/$'), '');
}

/// Uploads come back as relative paths (`/uploads/x.png`) — absolutise them
/// before handing anything to `Image.network`.
String fileUrl(String? path) {
  if (path == null || path.isEmpty) return '';
  if (path.startsWith('http://') || path.startsWith('https://')) return path;
  return path.startsWith('/') ? '$apiBase$path' : '$apiBase/$path';
}

class ApiException implements Exception {
  final String message;
  final int status;
  ApiException(this.message, this.status);

  /// Messaging is locked until a studio accepts the project (MOBILE_APP.md §3k).
  bool get isLocked => status == 409;

  @override
  String toString() => message;
}

class Api {
  static const _secure = FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));
  static String? _token;
  static final authenticated = ValueNotifier<bool>(false);

  static Future<Uint8List> privateFile(String path) async {
    if (!RegExp(r'^/api/documents/\d+/content$').hasMatch(path)) throw ApiException('Invalid file reference', 400);
    final requestToken = _token;
    final response=await http.get(Uri.parse('$apiBase$path'),headers:{if(requestToken!=null)'Authorization':'Bearer $requestToken'}).timeout(const Duration(seconds:20));
    if (response.statusCode != 200) {
      // Same expired-session handling as _req: sign out rather than leaving
      // every preview stuck on "File unavailable".
      if (response.statusCode == 401 && requestToken != null && requestToken == _token) {
        await logout();
      }
      throw ApiException('File unavailable or access denied', response.statusCode);
    }
    return response.bodyBytes;
  }
  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _token = kIsWeb ? prefs.getString('customer_token') : await _secure.read(key: 'customer_token');
    if (_token == null) {
      final legacy = prefs.getString('token');
      if (legacy != null) {
        if (kIsWeb) { await prefs.setString('customer_token', legacy); }
        else { await _secure.write(key: 'customer_token', value: legacy); }
        _token = legacy;
      }
    }
    await prefs.remove('token');
    authenticated.value = _token != null;
  }

  static bool get isSignedIn => _token != null;

  static Future<void> _saveToken(String? token) async {
    final prefs = await SharedPreferences.getInstance();
    _token = token;
    if (kIsWeb) {
      if (token == null) { await prefs.remove('customer_token'); } else { await prefs.setString('customer_token', token); }
    } else {
      if (token == null) { await _secure.delete(key: 'customer_token'); }
      else { await _secure.write(key: 'customer_token', value: token); }
    }
    await prefs.remove('token');
    authenticated.value = token != null;
  }

  static Future<dynamic> _req(
    String method,
    String path, {
    Object? body,
  }) async {
    final requestToken = _token;
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (requestToken != null) 'Authorization': 'Bearer $requestToken',
    };
    final uri = Uri.parse('$apiBase$path');
    late http.Response res;
    try {
      final request = switch (method) {
        'POST' => http.post(uri, headers: headers, body: jsonEncode(body)),
        'PUT' => http.put(uri, headers: headers, body: jsonEncode(body)),
        _ => http.get(uri, headers: headers),
      };
      res = await request.timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw ApiException('The server took too long to respond.', 0);
    } catch (_) {
      throw ApiException('Cannot reach the server. Check your connection.', 0);
    }
    if (res.statusCode >= 400) {
      if (res.statusCode == 401 &&
          requestToken != null &&
          requestToken == _token) {
        await logout();
      }
      String msg = 'Request failed (${res.statusCode})';
      try {
        final data = jsonDecode(res.body);
        msg = (data['message'] ?? data['error'] ?? msg) as String;
      } catch (_) {}
      throw ApiException(msg, res.statusCode);
    }
    return res.body.isEmpty ? null : jsonDecode(res.body);
  }

  static Future<Map<String, dynamic>> _get(String path) async =>
      (await _req('GET', path)) as Map<String, dynamic>;

  static Future<List<dynamic>> _getList(String path) async =>
      (await _req('GET', path)) as List<dynamic>;

  // ---- auth ----

  /// Shared tail of login/otpVerify: role-check, then persist the token.
  /// Rejects non-customer accounts: staff use the web workspace.
  static Future<User> _session(Map<String, dynamic> data) async {
    final user = data['user'] as Map<String, dynamic>;
    if (user['role'] != 'CUSTOMER') {
      throw ApiException(
        'This app is for customers — partners use BeSpoke Partners.',
        403,
      );
    }
    await _saveToken(data['token'] as String);
    return User.fromJson(user);
  }

  /// Returns the signed-in user.
  static Future<User> login(String email, String password) async => _session(
    await _req(
          'POST',
          '/api/auth/login',
          body: {'email': email, 'password': password},
        )
        as Map<String, dynamic>,
  );

  /// Emails a one-time sign-in code. Returns the server's confirmation message.
  static Future<String> otpRequest(String email) async {
    final data =
        await _req('POST', '/api/auth/otp/request', body: {'email': email})
            as Map<String, dynamic>;
    return (data['message'] ?? 'We emailed you a code.') as String;
  }

  /// Same response shape as [login] — token + user.
  static Future<User> otpVerify(String email, String code) async => _session(
    await _req(
          'POST',
          '/api/auth/otp/verify',
          body: {'email': email, 'code': code},
        )
        as Map<String, dynamic>,
  );

  /// Signing up IS the lead capture. The server generates a password and emails
  /// it — the response carries no token, so there is no session to persist.
  static Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String phone,
    required String city,
    String? propertyType,
  }) async =>
      (await _req(
            'POST',
            '/api/auth/register',
            body: {
              'name': name,
              'email': email,
              'phone': phone,
              'city': city,
              if (propertyType != null && propertyType.isNotEmpty)
                'propertyType': propertyType,
            },
          ))
          as Map<String, dynamic>;

  static Future<void> logout() => _saveToken(null);

  // ---- picklists ----

  /// Loads the admin-managed picklists into [platformOptions]. Fired without
  /// awaiting on app start; a failure keeps the compiled-in fallbacks.
  static Future<void> refreshOptions() async {
    try {
      final data = await _get('/api/public/options');
      platformOptions = {
        for (final entry in data.entries)
          entry.key: [
            for (final option in entry.value as List)
              OptionItem.fromJson(option as Map<String, dynamic>),
          ],
      };
    } catch (_) {
      // Offline or server down — the fallback lists stay in effect.
    }
  }

  // ---- account ----

  static Future<User> me() async => User.fromJson(await _get('/api/me'));
  static Future<List<Map<String, dynamic>>> orders() async =>
      (await _getList('/api/my/orders')).cast<Map<String, dynamic>>();
  static Future<Product> shopProduct(int id) async => Product.fromJson(await _get('/api/shop/products/$id'));
  static Future<List<Map<String, dynamic>>> placeOrder(Map<String, dynamic> order) async =>
      (await _req('POST', '/api/orders', body: order) as List).cast<Map<String, dynamic>>();

  static Future<List<AppNotification>> notifications() async => (await _getList(
    '/api/notifications',
  )).map((e) => AppNotification.fromJson(e as Map<String, dynamic>)).toList();

  static Future<int> unreadNotificationCount() async {
    final data = await _get('/api/notifications/unread-count');
    return _intValue(data['unread']);
  }

  static Future<void> markNotificationsRead() async {
    await _req('POST', '/api/notifications/read-all');
  }
  static Future<void> markNotificationRead(int id) async {
    await _req('POST', '/api/notifications/$id/read');
  }

  static Future<User> updateMe({
    String? name,
    String? phone,
    String? city,
  }) async => User.fromJson(
    (await _req(
          'PUT',
          '/api/me',
          body: {'name': ?name, 'phone': ?phone, 'city': ?city},
        ))
        as Map<String, dynamic>,
  );

  // ---- customer portal ----

  static Future<Journey> journey() async =>
      Journey.fromJson(await _get('/api/my/journey'));

  /// Null when the brief has not been started (the server 404s in that case).
  static Future<RequirementForm?> requirementForm() async {
    try {
      return RequirementForm.fromJson(await _get('/api/my/requirement-form'));
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  /// Upserts the scalar half of the brief. The server replaces every scalar it
  /// is sent, so [scalars] must carry the whole set, not just what changed.
  /// Throws `ApiException(status: 409)` once the brief is locked.
  static Future<RequirementForm> saveRequirementForm(
    Map<String, dynamic> scalars,
  ) async => RequirementForm.fromJson(
    (await _req('PUT', '/api/my/requirement-form', body: scalars))
        as Map<String, dynamic>,
  );

  /// Replaces the room list wholesale — rooms left out are deleted.
  static Future<RequirementForm> saveRooms(
    List<Map<String, dynamic>> rooms,
  ) async => RequirementForm.fromJson(
    (await _req('PUT', '/api/my/requirement-form/rooms', body: rooms))
        as Map<String, dynamic>,
  );

  /// DRAFT → SUBMITTED: hands the brief to the studio. 400s if already sent.
  static Future<RequirementForm> submitRequirementForm() async =>
      RequirementForm.fromJson(
        (await _req('POST', '/api/my/requirement-form/submit'))
            as Map<String, dynamic>,
      );

  /// SUBMITTED → APPROVED: freezes the brief as the project scope document.
  static Future<RequirementForm> approveRequirementForm() async =>
      RequirementForm.fromJson(
        (await _req('POST', '/api/my/requirement-form/approve'))
            as Map<String, dynamic>,
      );

  /// The brief's history — same feed the studio side sees, oldest first.
  static Future<List<BriefActivity>> requirementFormActivities() async =>
      (await _getList(
        '/api/my/requirement-form/activities',
      )).map((e) => BriefActivity.fromJson(e as Map<String, dynamic>)).toList();

  static Future<List<Drawing>> drawings() async => (await _getList(
    '/api/my/drawings',
  )).map((e) => Drawing.fromJson(e as Map<String, dynamic>)).toList();

  /// APPROVED → FINAL: the customer's sign-off on a drawing.
  static Future<Drawing> approveDrawing(int id) async => Drawing.fromJson(
    (await _req('POST', '/api/my/drawings/$id/approve'))
        as Map<String, dynamic>,
  );

  /// APPROVED → CHANGES_REQUESTED, preserving this version and its feedback.
  static Future<Drawing> requestDrawingChanges(int id, String reason) async =>
      Drawing.fromJson(
        (await _req(
              'POST',
              '/api/my/drawings/$id/request-changes',
              body: {'reason': reason},
            ))
            as Map<String, dynamic>,
      );

  /// Project documents (contracts, site photos, handover records) — designs
  /// are filtered out server-side and live under /api/my/drawings.
  static Future<List<ProjectDocument>> projectDocuments(int leadId) async =>
      (await _getList('/api/project-documents?leadId=$leadId'))
          .map((e) => ProjectDocument.fromJson(e as Map<String, dynamic>))
          .toList();

  /// [decision] is ACCEPTED or CHANGES_REQUESTED; the latter needs [feedback].
  static Future<ProjectDocument> decideDocument(
    int id,
    String decision, [
    String? feedback,
  ]) async => ProjectDocument.fromJson(
    (await _req(
          'POST',
          '/api/documents/$id/decision',
          body: {'decision': decision, 'feedback': feedback},
        ))
        as Map<String, dynamic>,
  );

  static Future<List<Quote>> quotes() async => (await _getList(
    '/api/my/quotes',
  )).map((e) => Quote.fromJson(e as Map<String, dynamic>)).toList();

  /// [decision] is APPROVED or CHANGES_REQUESTED.
  static Future<Quote> decideQuote(
    int id,
    String decision, [
    String? comment,
  ]) async => Quote.fromJson(
    (await _req(
          'POST',
          '/api/my/quotes/$id/decision',
          body: {'decision': decision, 'comment': comment},
        ))
        as Map<String, dynamic>,
  );

  static Future<List<Invoice>> invoices() async => (await _getList(
    '/api/my/invoices',
  )).map((e) => Invoice.fromJson(e as Map<String, dynamic>)).toList();

  /// Throws `ApiException(status: 409)` while the project is unassigned.
  static Future<List<Message>> messages() async => (await _getList(
    '/api/my/messages',
  )).map((e) => Message.fromJson(e as Map<String, dynamic>)).toList();

  /// Throws `ApiException(status: 409)` while the project is unassigned.
  static Future<Message> sendMessage(String body) async => Message.fromJson(
    (await _req('POST', '/api/my/messages', body: {'body': body}))
        as Map<String, dynamic>,
  );

  /// Public catalog. [category] is DESIGNS | FURNITURE | MATERIALS.
  static Future<List<Product>> shopProducts({
    String? category,
    String? room,
    String? q,
  }) async {
    final query = <String, String>{
      if (category != null && category.isNotEmpty) 'category': category,
      if (room != null && room.isNotEmpty) 'room': room,
      if (q != null && q.isNotEmpty) 'q': q,
    };
    final path = Uri(
      path: '/api/shop/products',
      queryParameters: query.isEmpty ? null : query,
    );
    return (await _getList(
      path.toString(),
    )).map((e) => Product.fromJson(e as Map<String, dynamic>)).toList();
  }
}
