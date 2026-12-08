import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'market.dart';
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

  /// 400 validation errors: field → message, to show under each input.
  final Map<String, String> fieldErrors;
  ApiException(this.message, this.status, {this.fieldErrors = const {}});

  /// Messaging is locked until a studio accepts the project (MOBILE_APP.md §3k).
  bool get isLocked => status == 409;

  @override
  String toString() => message;
}

class Api {
  static const _secure = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  static String? _token;
  static final authenticated = ValueNotifier<bool>(false);
  static final selectedLeadId = ValueNotifier<int?>(null);
  static final contexts = ValueNotifier<List<ProjectContext>>(const []);
  static http.Client _client = kDebugMode
      ? ApiLogger(http.Client())
      : http.Client();
  static int? _userId;
  static int _sessionVersion = 0;
  static int _projectGeneration = 0;
  static Future<void> _tokenWrites = Future<void>.value();
  static int get sessionVersion => _sessionVersion;
  static int get projectGeneration => _projectGeneration;

  @visibleForTesting
  static void configureForTesting({
    http.Client? client,
    String? token,
    int? leadId,
    int? userId,
  }) {
    _client = client ?? http.Client();
    _token = token;
    _userId = userId;
    _sessionVersion++;
    _projectGeneration++;
    contexts.value = const [];
    selectedLeadId.value = leadId;
    authenticated.value = token != null;
  }

  /// Shop orders, their payments and size calls belong to the account, not
  /// a project: they work with no project selected and send no project header.
  static bool _accountWide(String path) =>
      path == '/api/my/orders' ||
      path.startsWith('/api/my/orders/') ||
      path == '/api/my/payments/shop' ||
      path.startsWith('/api/my/shop/');

  static bool _scoped(String path) =>
      (path.startsWith('/api/my/') && path != '/api/my/project-contexts' && !_accountWide(path)) ||
      path == '/api/site-visits' ||
      path.startsWith('/api/site-visits/');

  static void _checkResponse(String? token, int version, bool scoped) {
    if (token != _token || (scoped && version != _projectGeneration)) {
      throw ApiException(
        'Your project or session changed. Please try again.',
        0,
      );
    }
  }

  static Future<List<ProjectContext>> projectContexts() async =>
      (await _getList('/api/my/project-contexts'))
          .map((j) => ProjectContext.fromJson(j as Map<String, dynamic>))
          .toList();

  /// Pass the [user] already fetched (SessionGate) to skip a second `/api/me`.
  static Future<void> initializeProjects({User? user}) async {
    final token = _token;
    final session = _sessionVersion;
    user ??= await me();
    final available = await projectContexts();
    final prefs = await SharedPreferences.getInstance();
    if (token != _token || session != _sessionVersion) return;
    _userId = user.id;
    // The account's own market wins over whatever was picked before sign-in.
    unawaited(selectMarket(user.country));
    final saved = prefs.getInt('customer_project_${user.id}');
    contexts.value = available;
    final valid = available.where((p) => p.leadId == saved);
    final selected = valid.isNotEmpty
        ? valid.first.leadId
        : available.firstOrNull?.leadId;
    _projectGeneration++;
    selectedLeadId.value = selected;
    if (selected != null) {
      await prefs.setInt('customer_project_${user.id}', selected);
    } else {
      await prefs.remove('customer_project_${user.id}');
    }
  }

  static Future<void> selectProject(ProjectContext project) async {
    if (!contexts.value.any((p) => p.leadId == project.leadId)) {
      throw ApiException('This project is no longer available.', 404);
    }
    if (selectedLeadId.value == project.leadId) return;
    final userId = _userId;
    _projectGeneration++;
    selectedLeadId.value = project.leadId;
    if (userId != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('customer_project_$userId', project.leadId);
    }
  }

  static Future<Uint8List> privateFile(String path, {int? leadId}) async {
    // Only documented same-origin routes may receive customer credentials.
    if (!RegExp(
      r'^/api/(documents/\d+/content|site-visits/photos/\d+|my/requirement-form/pdf|my/invoices/\d+/pdf|my/orders/\d+/invoice)$',
    ).hasMatch(path)) {
      throw ApiException('Invalid file reference', 400);
    }
    final token = _token;
    final version = _projectGeneration;
    final project = leadId ?? selectedLeadId.value;
    late http.Response response;
    try {
      final request = http.Request('GET', Uri.parse('$apiBase$path'))
        ..followRedirects = false
        ..headers.addAll({
          if (token != null) 'Authorization': 'Bearer $token',
          if (project != null && !_accountWide(path)) 'X-Project-Lead': '$project',
        });
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw ApiException('The server took too long to respond.', 0);
    } catch (_) {
      throw ApiException('Cannot reach the server. Check your connection.', 0);
    }
    if (response.statusCode != 200) await _throwResponse(response, token);
    _checkResponse(token, version, leadId == null && !_accountWide(path));
    return response.bodyBytes;
  }

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      _token = kIsWeb
          ? prefs.getString('customer_token')
          : await _secure.read(key: 'customer_token');
    } catch (_) {
      // Keystore lost (e.g. backup restore): start signed out.
      _token = null;
      try {
        await _secure.deleteAll();
      } catch (_) {}
    }
    if (_token == null) {
      final legacy = prefs.getString('token');
      if (legacy != null) {
        if (kIsWeb) {
          await prefs.setString('customer_token', legacy);
        } else {
          await _secure.write(key: 'customer_token', value: legacy);
        }
        _token = legacy;
      }
    }
    await prefs.remove('token');
    authenticated.value = _token != null;
  }

  static bool get isSignedIn => _token != null;

  static Future<void> _saveToken(String? token) async {
    if (_token != token) {
      _sessionVersion++;
      _projectGeneration++;
      selectedLeadId.value = null;
      contexts.value = const [];
      _userId = null;
    }
    _token = token;
    // Keep credential storage ordered when expiration races a fresh sign-in.
    _tokenWrites = _tokenWrites.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      if (kIsWeb) {
        if (token == null) {
          await prefs.remove('customer_token');
        } else {
          await prefs.setString('customer_token', token);
        }
      } else {
        if (token == null) {
          await _secure.delete(key: 'customer_token');
        } else {
          await _secure.write(key: 'customer_token', value: token);
        }
      }
      await prefs.remove('token');
    }).catchError((Object _) {});
    await _tokenWrites;
    if (_token == token) authenticated.value = token != null;
  }

  static Future<dynamic> _req(
    String method,
    String path, {
    Object? body,
    int? leadId,
    bool decodeJson = true,
    void Function(Map<String, String> headers)? onHeaders,
  }) async {
    final requestToken = _token;
    final version = _projectGeneration;
    final scoped = _scoped(path);
    final project = leadId ?? selectedLeadId.value;
    if (scoped && project == null) {
      throw ApiException('Choose a project to continue.', 428);
    }
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (requestToken != null &&
          !path.startsWith('/api/auth/') &&
          !path.startsWith('/api/public/') &&
          path != '/api/enquiries' &&
          !path.startsWith('/api/shop/') &&
          !path.startsWith('/api/materials'))
        'Authorization': 'Bearer $requestToken',
      if ((scoped || leadId != null) && project != null)
        'X-Project-Lead': '$project',
    };
    final uri = Uri.parse('$apiBase$path');
    late http.Response res;
    try {
      final request = switch (method) {
        'POST' => _client.post(uri, headers: headers, body: jsonEncode(body)),
        'PUT' => _client.put(uri, headers: headers, body: jsonEncode(body)),
        'GET' => _client.get(uri, headers: headers),
        'DELETE' => _client.delete(uri, headers: headers),
        _ => throw ArgumentError.value(method, 'method'),
      };
      res = await request.timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw ApiException('The server took too long to respond.', 0);
    } on ArgumentError {
      rethrow;
    } catch (_) {
      throw ApiException('Cannot reach the server. Check your connection.', 0);
    }
    if (res.statusCode >= 400) {
      await _throwResponse(
        res,
        headers.containsKey('Authorization') ? requestToken : null,
      );
    }
    // Only reads can be stale; a write already took effect server-side.
    if (method == 'GET') {
      _checkResponse(
        requestToken,
        version,
        scoped && path != '/api/my/orders' && leadId == null,
      );
    }
    onHeaders?.call(res.headers);
    if (!decodeJson || res.body.trim().isEmpty) return null;
    try {
      return jsonDecode(res.body);
    } catch (_) {
      throw ApiException('The server returned an unreadable response.', 0);
    }
  }

  static Future<Never> _throwResponse(
    http.Response res,
    String? requestToken,
  ) async {
    if (res.statusCode == 401 &&
        requestToken != null &&
        requestToken == _token) {
      await logout();
    }
    String message = 'Request failed (${res.statusCode})';
    var fieldErrors = const <String, String>{};
    try {
      final data = jsonDecode(res.body);
      if (data is Map && data['message'] is String) message = data['message'];
      if (data is Map && data['fieldErrors'] is Map) {
        fieldErrors = {
          for (final e in (data['fieldErrors'] as Map).entries) '${e.key}': '${e.value}',
        };
      }
    } catch (_) {}
    throw ApiException(message, res.statusCode, fieldErrors: fieldErrors);
  }

  static Future<Map<String, dynamic>> _get(String path, {int? leadId}) async =>
      _map(await _req('GET', path, leadId: leadId));

  static Future<List<dynamic>> _getList(String path, {int? leadId}) async {
    final data = await _req('GET', path, leadId: leadId);
    if (data is List<dynamic>) return data;
    throw ApiException('The server returned an unreadable response.', 0);
  }

  static Map<String, dynamic> _map(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    throw ApiException('The server returned an unreadable response.', 0);
  }

  // ---- auth ----

  static Future<User> _session(Map<String, dynamic> data) async {
    final rawUser = data['user'];
    final token = data['token'];
    if (rawUser is! Map<String, dynamic> || token is! String || token.isEmpty) {
      throw ApiException(
        'Sign-in could not be completed. Please try again.',
        0,
      );
    }
    final user = User.fromJson(rawUser);
    if (user.role != 'CUSTOMER') {
      throw ApiException(
        'This app is for customers — partners use BeSpoke Partners.',
        403,
      );
    }
    await _saveToken(token);
    if (_token != token) {
      throw ApiException('Your session changed. Please sign in again.', 0);
    }
    _userId = user.id;
    return user;
  }

  static Future<AuthResult> _authResult(Map<String, dynamic> data) async {
    if (data['newAccount'] == true) {
      if (isSignedIn) await logout();
      return const AuthResult(newAccount: true);
    }
    return AuthResult(
      user: await _session(data),
      leadId: data['leadId'] as int?,
    );
  }

  /// Phone calls send the national number plus `countryCode` ("+91"); the
  /// backend keys the SMS send and the account on both.
  static Future<String> otpRequest(
    String identifier, {
    bool phone = false,
    String countryCode = '+91',
  }) async {
    await _req(
      'POST',
      phone ? '/api/auth/otp/phone/start' : '/api/auth/otp/start',
      body: phone ? {'phone': identifier, 'countryCode': countryCode} : {'email': identifier},
      decodeJson: false,
    );
    return phone
        ? 'A verification code was sent to your phone by SMS.'
        : 'A verification code was sent to your email.';
  }

  static Future<AuthResult> otpVerify(
    String identifier,
    String code, {
    bool phone = false,
    String countryCode = '+91',
  }) async => _authResult(
    _map(
      await _req(
        'POST',
        phone ? '/api/auth/otp/phone/confirm' : '/api/auth/otp/confirm',
        body: phone
            ? {'phone': identifier, 'countryCode': countryCode, 'code': code}
            : {'email': identifier, 'code': code},
      ),
    ),
  );

  // Technical RegisterRequest: signup consumes the verified phone/email code.
  static Future<User> register({
    required String name,
    required String email,
    /// 10 digits for India, else full international `+9715…` (no spaces).
    required String phone,
    required String city,
    required String propertyType,
    String? code,
    String? phoneCode,
  }) async {
    if ((code == null || code.isEmpty) &&
        (phoneCode == null || phoneCode.isEmpty)) {
      throw ApiException('Verify your phone or email before registering.', 400);
    }
    return _session(
      _map(await _req(
            'POST',
            '/api/auth/register',
            body: {
              'name': name,
              'email': email,
              'phone': phone,
              'city': city,
              'propertyType': propertyType,
              'code': ?code,
              'phoneCode': ?phoneCode,
              // The account's market; every project it starts inherits it.
              'country': marketCountry.value,
            },
          )),
    );
  }

  /// User-initiated sign-out: revokes the token on the server first (this
  /// device, or every session with [everywhere]), then clears it locally.
  /// Offline is fine: the token expires on its own within 24 h.
  static Future<void> signOut({bool everywhere = false}) async {
    final token = _token;
    if (token != null) {
      try {
        await _client
            .post(
              Uri.parse('$apiBase/api/auth/logout${everywhere ? '?everywhere=true' : ''}'),
              headers: {'Authorization': 'Bearer $token'},
            )
            .timeout(const Duration(seconds: 5));
      } catch (_) {}
    }
    await logout();
  }

  /// Local sign-out only (expired token, new-account flow, partner account).
  static Future<void> logout() async {
    final userId = _userId;
    await _saveToken(null);
    if (userId != null && _token == null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        if (_token == null) await prefs.remove('customer_project_$userId');
      } catch (_) {}
    }
  }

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
  static Future<Product> shopProduct(int id) async =>
      Product.fromJson(await _get('/api/shop/products/$id'));
  static Future<List<Map<String, dynamic>>> placeOrder(
    Map<String, dynamic> order,
  ) async => (await _req('POST', '/api/orders', body: order) as List)
      .cast<Map<String, dynamic>>();

  /// A Cashfree session for unpaid shop orders. The server sets the amount.
  /// Call again with the same ids after a failed or abandoned payment.
  static Future<Map<String, dynamic>> payShopOrders(List<int> orderIds) async =>
      _map(await _req('POST', '/api/my/payments/shop', body: {'orderIds': orderIds}));

  /// PAID | CREATED (bank not done yet) | FAILED, for the Cashfree order id.
  static Future<String> verifyPayment(String orderId) async =>
      ((await _get('/api/public/pay/verify/${Uri.encodeComponent(orderId)}'))['status'] ?? 'CREATED')
          as String;

  /// The size call waiting to happen, or null (204) when there is none.
  static Future<SizeCall?> sizeCall() async {
    final data = await _req('GET', '/api/my/shop/size-call');
    return data is Map<String, dynamic> ? SizeCall.fromJson(data) : null;
  }

  static Future<SizeCall> arrangeSizeCall({
    required int productId,
    String? phone,
    String? preferredTime,
    String? note,
  }) async => SizeCall.fromJson(
    _map(
      await _req(
        'POST',
        '/api/my/shop/size-call',
        body: {
          'productId': productId,
          'phone': ?phone,
          'preferredTime': ?preferredTime,
          'note': ?note,
        },
      ),
    ),
  );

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

  static Future<Journey> journey({int? leadId}) async =>
      Journey.fromJson(await _get('/api/my/journey', leadId: leadId));

  /// Null when the brief has not been started (the server 404s in that case).
  static Future<RequirementForm?> requirementForm({int? leadId}) async {
    try {
      return RequirementForm.fromJson(
        await _get('/api/my/requirement-form', leadId: leadId),
      );
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  /// Upserts the scalar half of the brief. The server replaces every scalar it
  /// is sent, so [scalars] must carry the whole set, not just what changed.
  /// Throws `ApiException(status: 409)` once the brief is locked.
  static Future<RequirementForm> saveRequirementForm(
    Map<String, dynamic> scalars, {
    int? leadId,
  }) async => RequirementForm.fromJson(
    (await _req(
          'PUT',
          '/api/my/requirement-form',
          body: scalars,
          leadId: leadId,
        ))
        as Map<String, dynamic>,
  );

  /// Replaces the room list wholesale — rooms left out are deleted.
  static Future<RequirementForm> saveRooms(
    List<Map<String, dynamic>> rooms, {
    int? leadId,
  }) async => RequirementForm.fromJson(
    (await _req(
          'PUT',
          '/api/my/requirement-form/rooms',
          body: rooms,
          leadId: leadId,
        ))
        as Map<String, dynamic>,
  );

  /// DRAFT → SUBMITTED: hands the brief to the studio. 400s if already sent.
  static Future<RequirementForm> submitRequirementForm({int? leadId}) async =>
      RequirementForm.fromJson(
        (await _req('POST', '/api/my/requirement-form/submit', leadId: leadId))
            as Map<String, dynamic>,
      );

  /// SUBMITTED → APPROVED: freezes the brief as the project scope document.
  static Future<RequirementForm> approveRequirementForm({int? leadId}) async =>
      RequirementForm.fromJson(
        (await _req('POST', '/api/my/requirement-form/approve', leadId: leadId))
            as Map<String, dynamic>,
      );

  /// The brief's history — same feed the studio side sees, oldest first.
  static Future<List<BriefActivity>> requirementFormActivities({
    int? leadId,
  }) async => (await _getList(
    '/api/my/requirement-form/activities',
    leadId: leadId,
  )).map((e) => BriefActivity.fromJson(e as Map<String, dynamic>)).toList();

  static Future<List<Drawing>> drawings({int? leadId}) async {
    final selected = leadId ?? selectedLeadId.value;
    if (selected == null) return const [];
    final data = await _getList('/api/my/drawings', leadId: selected);
    return data
        .map((j) => Drawing.fromJson(j as Map<String, dynamic>))
        .where(
          (d) =>
              d.leadId == selected &&
              const [
                'APPROVED',
                'FINAL',
                'CHANGES_REQUESTED',
              ].contains(d.status),
        )
        .toList();
  }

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
    int? leadId,
  ]) async => ProjectDocument.fromJson(
    (await _req(
          'POST',
          '/api/documents/$id/decision',
          body: {'decision': decision, 'feedback': feedback},
          leadId: leadId,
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
    // Markets with a cancellation window: "start work before it ends".
    bool? earlyStart,
  ]) async => Quote.fromJson(
    (await _req(
          'POST',
          '/api/my/quotes/$id/decision',
          body: {'decision': decision, 'comment': comment, 'earlyStart': ?earlyStart},
        ))
        as Map<String, dynamic>,
  );

  static Future<List<Invoice>> invoices() async => (await _getList(
    '/api/my/invoices',
  )).map((e) => Invoice.fromJson(e as Map<String, dynamic>)).toList();

  static Future<List<Message>> messages({int? leadId, int? drawingId}) async =>
      (await _getList(
        Uri(
          path: '/api/my/messages',
          queryParameters: drawingId == null
              ? null
              : {'drawingId': '$drawingId'},
        ).toString(),
        leadId: leadId,
      )).map((j) => Message.fromJson(j as Map<String, dynamic>)).toList();

  static Future<Message> sendMessage(
    String body, {
    int? leadId,
    int? drawingId,
  }) async => Message.fromJson(
    (await _req(
          'POST',
          '/api/my/messages',
          leadId: leadId,
          body: {'body': body, 'drawingId': ?drawingId},
        ))
        as Map<String, dynamic>,
  );

  static Future<RequirementForm> approvePrd({int? leadId}) async =>
      RequirementForm.fromJson(
        (await _req(
              'POST',
              '/api/my/requirement-form/prd-approve',
              leadId: leadId,
            ))
            as Map<String, dynamic>,
      );

  static Future<List<Map<String, dynamic>>> floorPlans({int? leadId}) async =>
      (await _getList(
        '/api/my/floor-plans',
        leadId: leadId,
      )).cast<Map<String, dynamic>>();

  static Future<CustomerSchedule?> schedule({
    required bool execution,
    int? leadId,
  }) async {
    try {
      return CustomerSchedule.fromJson(
        await _get(
          '/api/my/${execution ? 'execution' : 'drawing'}-schedule',
          leadId: leadId,
        ),
      );
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  static Future<void> reviewStudio(
    int stars, {
    String? comment,
    int? leadId,
    // May BeSpoke show it on the designer's page. Omitted keeps the saved answer.
    bool? publicOk,
  }) async {
    if (stars < 1 || stars > 5) {
      throw ApiException('Choose between 1 and 5 stars.', 400);
    }
    await _req(
      'POST',
      '/api/my/review',
      leadId: leadId,
      body: {'stars': stars, 'comment': ?comment, 'publicOk': ?publicOk},
    );
  }

  /// "Ring everyone" (§3A). Calling again while a ring is open returns the
  /// same request. 409 = the project already has a designer, or no studio
  /// is taking projects.
  static Future<LiveConnect> liveConnect({int? leadId}) async =>
      LiveConnect.fromJson(
        (await _req('POST', '/api/my/live-connect', leadId: leadId))
            as Map<String, dynamic>,
      );

  static Future<LiveConnect> liveConnectStatus(int id, {int? leadId}) async =>
      LiveConnect.fromJson(
        await _get('/api/my/live-connect/$id', leadId: leadId),
      );

  /// "Pick a designer" (§3B): hands the selected project to [designerId]'s
  /// studio straight away.
  static Future<void> connectDesigner(int designerId, {int? leadId}) async {
    await _req(
      'POST',
      '/api/my/connect',
      leadId: leadId,
      body: {'designerId': designerId},
    );
  }

  // ---- designer flow (DESIGNER_FLOW_API.md) ----

  static Future<Map<String, dynamic>> marketPack(String country) => _get(
    Uri(path: '/api/public/market', queryParameters: {'country': country}).toString(),
  );

  /// Designers ordered by fit to the selected project's brief; without a
  /// project, by market only. A server that predates the flow (404) falls
  /// back to the live directory, flagged [DesignerSearch.legacy].
  static Future<DesignerSearch> searchDesigners() async {
    try {
      return DesignerSearch.fromJson(
        isSignedIn && selectedLeadId.value != null
            ? await _get('/api/my/designers')
            : await _get(
                Uri(
                  path: '/api/public/designers/search',
                  queryParameters: {'country': marketCountry.value},
                ).toString(),
              ),
      );
    } on ApiException catch (e) {
      if (e.status != 404) rethrow;
      return DesignerSearch(await liveDesigners(), legacy: true);
    }
  }

  /// The full profile; carries `fit` when a project is selected.
  static Future<PublicDesigner> designerProfile(int id) async {
    if (isSignedIn && selectedLeadId.value != null) {
      try {
        return PublicDesigner.fromJson(await _get('/api/my/designers/$id'));
      } on ApiException catch (e) {
        if (e.status != 404) rethrow;
      }
    }
    return publicDesigner(id);
  }

  static Future<ShowcaseProject> showcaseProject(int id) async =>
      ShowcaseProject.fromJson(await _get('/api/public/projects/$id'));

  static Future<List<PublicReview>> designerReviews(int id) async =>
      (await _getList('/api/public/designers/$id/reviews'))
          .map((j) => PublicReview.fromJson(j as Map<String, dynamic>))
          .toList();

  static Future<List<SlotDay>> designerSlots(int id) async =>
      (await _getList('/api/public/designers/$id/slots'))
          .map((j) => SlotDay.fromJson(j as Map<String, dynamic>))
          .toList();

  /// Null when the server predates the flow, or there is no project to
  /// shortlist for: callers then keep today's direct Connect.
  static Future<Shortlist?> shortlist() async {
    if (!isSignedIn || selectedLeadId.value == null) return null;
    try {
      return Shortlist.fromJson(await _get('/api/my/shortlist'));
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  /// 409 when the project's shortlist already holds three designers.
  static Future<void> saveDesigner(int designerId) async {
    await _req('PUT', '/api/my/shortlist/$designerId', body: const {});
  }

  static Future<void> unsaveDesigner(int designerId) async {
    await _req('DELETE', '/api/my/shortlist/$designerId');
  }

  /// A request, not a booking: the designer still has to confirm.
  /// 409 when someone else just took the slot.
  static Future<Consultation> requestConsultation({
    required int designerId,
    required String format,
    required String slotAt,
    String? address,
  }) async => Consultation.fromJson(
    _map(
      await _req(
        'POST',
        '/api/my/consultations',
        body: {'designerId': designerId, 'format': format, 'slotAt': slotAt, 'address': ?address},
      ),
    ),
  );

  static Future<Consultation> consultation(int id) async =>
      Consultation.fromJson(await _get('/api/my/consultations/$id'));

  static Future<Consultation> rescheduleConsultation(int id, String slotAt) async =>
      Consultation.fromJson(
        _map(await _req('POST', '/api/my/consultations/$id/reschedule', body: {'slotAt': slotAt})),
      );

  static Future<Consultation> cancelConsultation(int id) async =>
      Consultation.fromJson(_map(await _req('POST', '/api/my/consultations/$id/cancel', body: const {})));

  /// Answer to a time the designer proposed instead.
  static Future<Consultation> answerProposedTime(int id, {required bool accept}) async =>
      Consultation.fromJson(
        _map(await _req('POST', '/api/my/consultations/$id/proposal', body: {'accept': accept})),
      );

  /// Hands the selected project to [designerId]'s studio. Safe to repeat.
  static Future<void> chooseDesigner(int designerId) async {
    await _req('POST', '/api/my/choose', body: {'designerId': designerId});
  }

  /// Only where the market has a cancellation window; 409 outside it.
  static Future<void> requestCancellation(String? reason) async {
    await _req('POST', '/api/my/cancel-agreement', body: {'reason': ?reason});
  }

  /// Brands by category with designers' own notes, plus guides. Servers
  /// without it (404) get the Material Library's brands and no guides.
  static Future<KnowledgeCentre> knowledge({String? q}) async {
    try {
      return KnowledgeCentre.fromJson(
        await _get(
          Uri(
            path: '/api/public/knowledge',
            queryParameters: {'country': marketCountry.value, if (q != null && q.isNotEmpty) 'q': q},
          ).toString(),
        ),
      );
    } on ApiException catch (e) {
      if (e.status != 404) rethrow;
      final needle = (q ?? '').toLowerCase();
      return KnowledgeCentre([
        for (final c in await materialCategories())
          KnowledgeCategory.fromJson({
            ...c,
            'brands': [
              for (final b in c['brands'] as List? ?? const [])
                if (b is Map && (needle.isEmpty || '${b['name']} ${b['note'] ?? ''}'.toLowerCase().contains(needle))) b,
            ],
          }),
      ], const []);
    }
  }

  static Future<Guide> guide(String slug) async =>
      Guide.fromJson(await _get('/api/public/guides/${Uri.encodeComponent(slug)}'));

  /// Online first, at most 30; only studios taking leads.
  static Future<List<PublicDesigner>> liveDesigners({String? q}) async =>
      (await _getList(
        Uri(
          path: '/api/public/designers/live',
          queryParameters: q == null || q.isEmpty ? null : {'q': q},
        ).toString(),
      )).map((j) => PublicDesigner.fromJson(j as Map<String, dynamic>)).toList();

  /// Free consultation (§1): public, creates an enquiry lead.
  static Future<String> bookConsultation(Map<String, dynamic> enquiry) async {
    final res = await _req('POST', '/api/enquiries', body: enquiry);
    return res is Map && res['message'] is String
        ? res['message'] as String
        : 'Thanks — the BeSpoke team will get back to you shortly.';
  }

  static Future<SiteVisitFeed> siteVisits({int? leadId}) async =>
      SiteVisitFeed.fromJson(await _get('/api/site-visits', leadId: leadId));

  static Future<void> requestSiteVisit(
    Map<String, dynamic> request, {
    int? leadId,
  }) async {
    await _req('POST', '/api/site-visits', body: request, leadId: leadId);
  }

  static Future<void> cancelSiteVisit(
    int id,
    String reason, {
    int? leadId,
  }) async {
    await _req(
      'POST',
      '/api/site-visits/$id/cancel',
      body: {'reason': reason},
      leadId: leadId,
    );
  }

  static Future<void> confirmSiteVisit(
    int id,
    bool happened, {
    String? note,
    int? leadId,
  }) async {
    if (!happened && (note == null || note.trim().isEmpty)) {
      throw ApiException('Please tell us what happened.', 400);
    }
    await _req(
      'POST',
      '/api/site-visits/$id/confirm',
      body: {'happened': happened, 'note': ?note},
      leadId: leadId,
    );
  }

  static Future<Map<String, dynamic>> punchItems(
    int visitId, {
    required int leadId,
  }) => _get(
    '/api/project-workspace?leadId=$leadId&type=PUNCH&siteVisitId=$visitId',
    leadId: leadId,
  );

  static Future<void> updatePunchItem(
    int id,
    String status,
    int version, {
    int? leadId,
  }) async {
    await _req(
      'PUT',
      '/api/project-workspace/$id',
      leadId: leadId,
      body: {'status': status, 'version': version},
    );
  }

  static Future<List<PublicDesigner>> publicDesigners() async =>
      (await _getList('/api/public/designers'))
          .map((j) => PublicDesigner.fromJson(j as Map<String, dynamic>))
          .toList();

  static Future<PublicDesigner> publicDesigner(int id) async =>
      PublicDesigner.fromJson(await _get('/api/public/designers/$id'));

  static Future<List<PublicStudio>> publicStudios() async => (await _getList(
    '/api/public/studios',
  )).map((j) => PublicStudio.fromJson(j as Map<String, dynamic>)).toList();

  static Future<PublicStudio> publicStudio(String slug) async =>
      PublicStudio.fromJson(
        await _get('/api/public/studios/${Uri.encodeComponent(slug)}'),
      );

  static Future<List<Map<String, dynamic>>> materialCategories() async =>
      (await _getList(
        '/api/materials/categories',
      )).cast<Map<String, dynamic>>();

  static Future<List<Map<String, dynamic>>> materials({
    String? category,
    String? q,
  }) async => (await _getList(
    Uri(
      path: '/api/materials',
      queryParameters: {'category': ?category, 'q': ?q},
    ).toString(),
  )).cast<Map<String, dynamic>>();

  static Future<Map<String, dynamic>> material(String slug) =>
      _get('/api/materials/${Uri.encodeComponent(slug)}');

  /// GET a paged public feed: `page`/`size` in, total from `X-Total-Count`.
  static Future<Paged<T>> _getPage<T>(
    String path,
    Map<String, String?> query,
    T Function(Map<String, dynamic>) parse, {
    required int page,
    required int size,
  }) async {
    var total = -1;
    final uri = Uri(path: path, queryParameters: {
      for (final e in query.entries)
        if (e.value != null && e.value!.isNotEmpty) e.key: e.value!,
      'page': '$page',
      'size': '$size',
    });
    final list = (await _req(
      'GET',
      uri.toString(),
      onHeaders: (h) => total = int.tryParse(h['x-total-count'] ?? '') ?? -1,
    )) as List<dynamic>;
    final items = [for (final e in list) parse(e as Map<String, dynamic>)];
    // No header: assume this was the last page.
    return Paged(items, total < 0 ? page * size + items.length : total);
  }

  /// One page of the public shop feed (§2), newest first. Without
  /// [shopCategory] this is the whole Home Center (Modular included).
  static Future<ProductPage> shopProducts({
    String? q,
    String? shopCategory,
    String? shopSubCategory,
    String? brand,
    String? city,
    String? room,
    int page = 0,
    int size = 24,
  }) => _getPage('/api/shop/products', {
    'q': q,
    'room': room,
    'shopCategory': shopCategory,
    'shopSubCategory': shopSubCategory,
    'brand': brand,
    'city': city,
  }, Product.fromJson, page: page, size: size);

  /// Room cards for Orders / Home Center, in display order.
  static Future<List<ShopRoom>> shopRooms() async => (await _getList(
    '/api/shop/rooms',
  )).map((j) => ShopRoom.fromJson(j as Map<String, dynamic>)).toList();

  /// Chip counts for the same filters as [shopProducts], in one call.
  static Future<ShopFacets> shopFacets({
    String? q,
    String? shopCategory,
    String? shopSubCategory,
    String? room,
    String? city,
  }) async => ShopFacets.fromJson(
    await _get(
      Uri(path: '/api/shop/facets', queryParameters: {
        if (q != null && q.isNotEmpty) 'q': q,
        'shopCategory': ?shopCategory,
        'shopSubCategory': ?shopSubCategory,
        'room': ?room,
        'city': ?city,
      }).toString(),
    ),
  );

  /// How to reach BeSpoke itself (not the studio).
  static Future<SupportContact> supportContact() async =>
      SupportContact.fromJson(await _get('/api/public/support-contact'));

  /// Live projects for the Material Library's Active Project Board.
  static Future<Paged<ProjectCard>> projectBoard({
    String? city,
    String? stage,
    int page = 0,
    int size = 20,
  }) => _getPage('/api/public/project-board', {
    'city': city,
    'stage': stage,
  }, ProjectCard.fromJson, page: page, size: size);

  /// Approved 3D renders and mood boards — Spaces We Curate.
  static Future<Paged<CuratedSpace>> curatedSpaces({
    String? section,
    String? space,
    String? city,
    String? style,
    bool? approved,
    bool? completed,
    int? projectId,
    String? studio,
    int page = 0,
    int size = 24,
  }) => _getPage('/api/public/curated-spaces', {
    'projectId': projectId?.toString(),
    'studio': studio,
    'section': section,
    'space': space,
    'city': city,
    'style': style,
    'approved': approved?.toString(),
    'completed': completed?.toString(),
  }, CuratedSpace.fromJson, page: page, size: size);
}

/// Debug-only console log of every API call (pretty-printed via `logger`):
/// method, URL, status, time and indented JSON bodies. Bearer tokens, OTPs
/// and session tokens are masked.
class ApiLogger extends http.BaseClient {
  final http.Client _inner;
  final Logger _log;
  ApiLogger(this._inner, {Logger? logger})
    : _log =
          logger ??
          Logger(
            printer: PrettyPrinter(
              methodCount: 0,
              errorMethodCount: 0,
              lineLength: 100,
              dateTimeFormat: DateTimeFormat.onlyTime,
            ),
          );

  static final _secret = RegExp(
    r'"(token|accessToken|refreshToken|otp|password|code|phoneCode)"\s*:\s*("[^"]*"|\d+)',
    caseSensitive: false,
  );

  static String _pretty(String body) {
    var out = body;
    try {
      out = const JsonEncoder.withIndent('  ').convert(jsonDecode(body));
    } catch (_) {}
    out = out.replaceAllMapped(_secret, (m) => '"${m[1]}": "***"');
    return out.length > 4000
        ? '${out.substring(0, 4000)}\n… (${out.length} chars)'
        : out;
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final watch = Stopwatch()..start();
    final project = request.headers['X-Project-Lead'];
    final target = '${request.method} ${request.url}';
    _log.i(
      [
        '→ $target',
        if (project != null) 'X-Project-Lead: $project',
        if (request.headers.containsKey('Authorization'))
          'Authorization: Bearer ***',
        if (request is http.Request &&
            request.body.isNotEmpty &&
            request.body != 'null')
          _pretty(request.body),
      ].join('\n'),
    );
    try {
      final res = await http.Response.fromStream(await _inner.send(request));
      final type = res.headers['content-type'] ?? '';
      final body = type.contains('json') || type.startsWith('text/')
          ? _pretty(res.body)
          : '<${res.bodyBytes.length} bytes $type>';
      final line =
          '← ${res.statusCode} $target (${watch.elapsedMilliseconds}ms)\n$body';
      if (res.statusCode >= 400) {
        _log.w(line);
      } else {
        _log.d(line);
      }
      return http.StreamedResponse(
        Stream.value(res.bodyBytes),
        res.statusCode,
        contentLength: res.bodyBytes.length,
        request: request,
        headers: res.headers,
        isRedirect: res.isRedirect,
        reasonPhrase: res.reasonPhrase,
      );
    } catch (e) {
      _log.e('✗ $target (${watch.elapsedMilliseconds}ms)', error: e);
      rethrow;
    }
  }

  @override
  void close() => _inner.close();
}
