import 'dart:convert';

import 'package:bespoke_customer/api.dart';
import 'package:bespoke_customer/models.dart';
import 'package:bespoke_customer/screens/curated_screens.dart';
import 'package:bespoke_customer/screens/explore_screen.dart';
import 'package:bespoke_customer/screens/live_connect.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// API_CONTRACT_SHOP_CONSULT_LIVE: paging, reference items, live connect.
void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  const json = {'content-type': 'application/json'};

  Map<String, dynamic> product(int id, {bool orderable = false, num? mrp}) => {
        'id': id,
        'name': 'Minerva Wardrobe $id',
        'shopCategory': 'Modular',
        'shopSubCategory': 'Wardrobe',
        'price': 48930,
        'mrp': ?mrp,
        'material': 'Engineered wood',
        'brand': 'HomeTown',
        'sourceUrl': 'https://hometown.in/p/$id',
        'orderable': orderable,
        'vendor': {'id': 7, 'name': 'BeSpoke Modular'},
      };

  test('shop feed pages via X-Total-Count; public calls carry no token', () async {
    final seen = <http.BaseRequest>[];
    Api.configureForTesting(
      token: 'jwt',
      client: MockClient((req) async {
        seen.add(req);
        if (req.url.path == '/api/enquiries') {
          return http.Response('{"leadId":1,"message":"Thanks"}', 201, headers: json);
        }
        return http.Response(jsonEncode([product(1, mrp: 61990)]), 200,
            headers: {...json, 'x-total-count': '340'});
      }),
    );
    final page = await Api.shopProducts(shopCategory: 'Modular', page: 2);
    expect(page.total, 340);
    expect(seen.single.url.queryParameters, {'shopCategory': 'Modular', 'page': '2', 'size': '24'});
    expect(seen.single.headers.containsKey('Authorization'), isFalse);
    final p = page.items.single;
    expect(p.orderable, isFalse);
    expect(p.maker, 'HomeTown');
    expect(p.discountPercent, 21);

    expect(await Api.bookConsultation({'name': 'A'}), 'Thanks');
    expect(seen.last.headers.containsKey('Authorization'), isFalse);
  });

  testWidgets('empty subcategories are hidden; reference items link out', (tester) async {
    tester.view.physicalSize = const Size(1200, 4200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    Api.configureForTesting(leadId: null);
    Future<ProductPage> load({String? q, String? shopCategory, String? shopSubCategory, String? brand, String? city, String? room, int page = 0, int size = 24}) async =>
        ProductPage([Product.fromJson(product(1))], 1);
    // Facets omit 0-count values (Vanity), so that chip is hidden.
    Future<ShopFacets> facets({String? q, String? shopCategory, String? shopSubCategory, String? room, String? city}) async =>
        ShopFacets.fromJson({
          'total': 1,
          'shopSubCategories': {'Wardrobe': 5},
          'rooms': {'BEDROOM': 3},
        });

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ExploreScreen(shopCategory: 'Modular', load: load, facets: facets))));
    await tester.pumpAndSettle();
    expect(find.text('Wardrobe · 5'), findsOneWidget);
    expect(find.textContaining('Vanity'), findsNothing);
    expect(find.text('Bedroom · 3'), findsOneWidget);

    await tester.tap(find.text('Minerva Wardrobe 1'));
    await tester.pumpAndSettle();
    expect(find.text('View on HomeTown'), findsOneWidget);
    expect(find.text('Review & order'), findsNothing);
  });

  testWidgets('ring sheet polls until a designer accepts', (tester) async {
    Api.configureForTesting(leadId: 5);
    var polls = 0;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (c) => TextButton(
          onPressed: () => ringDesigners(
            c,
            start: () async => LiveConnect.fromJson({
              'id': 88,
              'status': 'PENDING',
              'live': 4,
              'expiresAt': DateTime.now().add(const Duration(minutes: 2)).toUtc().toIso8601String(),
            }),
            poll: (id) async => LiveConnect.fromJson(++polls < 2
                ? {'id': id, 'status': 'PENDING', 'live': 4}
                : {'id': id, 'status': 'ACCEPTED', 'designerName': 'Meera Krishnan', 'studioName': 'Studio Malabar'}),
          ),
          child: const Text('ring'),
        ),
      ),
    ));
    await tester.tap(find.text('ring'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('Ringing 4 designers near you…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Meera Krishnan from Studio Malabar picked up.'), findsOneWidget);
    expect(polls, 2);
  });

  testWidgets('409 "already with" offers chat instead of ringing', (tester) async {
    Api.configureForTesting(leadId: 5);
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (c) => TextButton(
          onPressed: () => ringDesigners(c,
              start: () async => throw ApiException(
                  'Your project is already with Meera Krishnan at Studio Malabar. Message them from your dashboard.', 409)),
          child: const Text('ring'),
        ),
      ),
    ));
    await tester.tap(find.text('ring'));
    await tester.pumpAndSettle();
    expect(find.text('Message your designer'), findsOneWidget);
  });

  test('project board: public, paged, progress falls back to stages', () async {
    late http.BaseRequest seen;
    Api.configureForTesting(
      token: 'jwt',
      leadId: 27,
      client: MockClient((req) async {
        seen = req;
        return http.Response(
          jsonEncode([
            {
              'id': 57, 'propertyType': 'Independent house', 'areaSqft': 2600, 'city': 'Gurugram',
              'studio': {'name': 'PK Architect', 'slug': 'bespoke'},
              'stage': 'CONCEPT_DESIGN', 'stageLabel': 'Concept Design', 'stageIndex': 2, 'stageCount': 6,
              'progressPct': null,
              'finishes': {'colourPalette': 'Warm neutrals', 'woodTone': null, 'metalFinish': 'Brushed brass', 'flooring': null},
              'materials': [{'brand': 'Asian Paints', 'item': 'Ivory', 'hex': '#F4F1EA'}],
              'coverImageUrl': null, 'designCount': 0,
            }
          ]),
          200,
          headers: {...json, 'x-total-count': '1'},
        );
      }),
    );
    final page = await Api.projectBoard(stage: 'CONCEPT_DESIGN');
    expect(seen.url.queryParameters, {'stage': 'CONCEPT_DESIGN', 'page': '0', 'size': '20'});
    expect(seen.headers.containsKey('Authorization'), isFalse);
    expect(seen.headers.containsKey('X-Project-Lead'), isFalse);
    final p = page.items.single;
    expect(p.finishes, [('Warm neutrals', null), ('Brushed brass', null)]);
    expect(p.progress, closeTo(2 / 6, 1e-9));
    expect(page.hasMore, isFalse);
  });

  testWidgets('curated spaces: filters reload, empty state shows', (tester) async {
    final calls = <String>[];
    Future<Paged<CuratedSpace>> load({String? section, String? space, bool? completed, String? city, int page = 0}) async {
      calls.add('$section|$space|$completed');
      return const Paged([], 0);
    }

    await tester.pumpWidget(MaterialApp(home: CuratedSpacesScreen(load: load)));
    await tester.pumpAndSettle();
    expect(find.text('Curated spaces are on their way'), findsOneWidget);
    await tester.tap(find.text('Mood boards'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Completed homes'));
    await tester.pumpAndSettle();
    expect(calls, ['null|null|null', 'MOOD_BOARD|null|null', 'MOOD_BOARD|null|true']);
  });

  test('400 fieldErrors reach ApiException; rooms and facets parse', () async {
    Api.configureForTesting(
      client: MockClient((req) async => switch (req.url.path) {
            '/api/enquiries' => http.Response(
                jsonEncode({
                  'status': 400,
                  'message': 'email: must be a well-formed email address',
                  'fieldErrors': {'email': 'must be a well-formed email address', 'city': 'must not be blank'},
                }),
                400,
                headers: json),
            '/api/shop/rooms' => http.Response(
                jsonEncode([
                  {'roomType': 'KITCHEN', 'label': 'Kitchen', 'imageUrl': null, 'productCount': 64, 'projectCount': 2}
                ]),
                200,
                headers: json),
            _ => http.Response(jsonEncode({'total': 340, 'shopSubCategories': {'Wardrobe': 99}}), 200, headers: json),
          }),
    );
    try {
      await Api.bookConsultation({'email': 'x'});
      fail('expected 400');
    } on ApiException catch (e) {
      expect(e.message, 'email: must be a well-formed email address');
      expect(e.fieldErrors['city'], 'must not be blank');
    }
    final room = (await Api.shopRooms()).single;
    expect((room.label, room.productCount, room.projectCount), ('Kitchen', 64, 2));
    final f = await Api.shopFacets(shopCategory: 'Modular');
    expect(f.total, 340);
    expect(f.shopSubCategories['Wardrobe'], 99);
    expect(f.rooms, isEmpty);
  });

  testWidgets('consultation form shows server field errors under inputs', (tester) async {
    tester.view.physicalSize = const Size(1200, 4200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: ConsultationScreen(
        user: User.fromJson({'id': 1, 'name': 'Ananya Rao', 'email': 'a@b.co', 'phone': '9876543210', 'city': 'Delhi'}),
        submit: (_) async {
          throw ApiException('phone: blocked number', 400, fieldErrors: const {'phone': 'blocked number'});
        },
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request a call back'));
    await tester.pumpAndSettle();
    expect(find.text('blocked number'), findsOneWidget);
    expect(find.text('phone: blocked number'), findsOneWidget);
  });

  test('journey company carries slug and tagline; blank slug means no link', () {
    final c = CompanyCard.fromJson({'name': 'PK Architect', 'slug': 'pk-architect', 'tagline': 'Warm-minimal homes.'});
    expect((c.slug, c.tagline), ('pk-architect', 'Warm-minimal homes.'));
    expect(CompanyCard.fromJson({'name': 'X', 'slug': ' '}).slug, isNull);
    expect(CompanyCard.fromJson({'name': 'X'}).slug, isNull);
  });

  test('accreditation: shown when filled, absent/blank means no claim', () {
    expect(CompanyCard.fromJson({'name': 'X', 'accreditation': 'COA registered · IIID member'}).accreditation,
        'COA registered · IIID member');
    expect(CompanyCard.fromJson({'name': 'X', 'accreditation': null}).accreditation, isNull);
    expect(CompanyCard.fromJson({'name': 'X', 'accreditation': '  '}).accreditation, isNull);
    expect(PublicStudio.fromJson({'id': 1, 'name': 'S', 'slug': 's'}).accreditation, isNull);
  });

  test('sign out revokes the token on the server, then clears it locally', () async {
    final calls = <String>[];
    Api.configureForTesting(
      token: 'jwt',
      client: MockClient((req) async {
        calls.add('${req.method} ${req.url.path}?${req.url.query} ${req.headers['Authorization']}');
        return http.Response('', 204);
      }),
    );
    await Api.signOut(everywhere: true);
    expect(calls, ['POST /api/auth/logout?everywhere=true Bearer jwt']);
    expect(Api.isSignedIn, isFalse);

    // Offline: still signs out locally.
    Api.configureForTesting(token: 'jwt', client: MockClient((_) async => throw Exception('offline')));
    await Api.signOut();
    expect(Api.isSignedIn, isFalse);
  });
}
