import 'dart:async';
import 'dart:convert';

import 'package:bespoke_customer/api.dart';
import 'package:bespoke_customer/market.dart';
import 'package:bespoke_customer/models.dart';
import 'package:bespoke_customer/screens/consultation_screens.dart';
import 'package:bespoke_customer/screens/designer_profile_screen.dart';
import 'package:bespoke_customer/screens/designer_search_screen.dart';
import 'package:bespoke_customer/screens/discover_screens.dart' show StudioScreen;
import 'package:bespoke_customer/screens/knowledge_screens.dart';
import 'package:bespoke_customer/screens/showcase_project_screen.dart';
import 'package:bespoke_customer/widgets/film.dart';
import 'package:bespoke_customer/screens/shortlist_screen.dart';
import 'package:bespoke_customer/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

// Shapes follow docs/DESIGNER_FLOW_API.md.
PublicDesigner designer(Map<String, dynamic> extra) =>
    PublicDesigner.fromJson({'id': 7, 'name': 'Ananya Rao', 'companyName': 'Studio Kaari', 'companySlug': 'kaari', ...extra});

final _bare = designer({});
final _full = designer({
  'title': 'Principal designer',
  'city': 'Bengaluru',
  'yearsExperience': 11,
  'rating': 4.8,
  'ratingCount': 38,
  'homesOnPlatform': 38,
  'priceMin': 800000,
  'priceMax': 1600000,
  'checks': [
    {'label': 'Identity', 'detail': 'Checked against PAN', 'status': 'VERIFIED'},
    {'kind': 'MEMBERSHIP', 'label': 'IIID member', 'detail': 'Declared by the studio', 'status': 'DECLARED'},
  ],
  'fit': {'level': 'PARTIAL', 'reason': 'Ananya takes 2BHK homes and up · yours is a 1BHK'},
  'page': {
    'quote': 'I design for a Tuesday evening.',
    'homeTypes': ['2BHK', '3BHK'],
    'serviceAreas': ['Whitefield', 'HSR'],
    'timelineDays': {'min': 45, 'max': 75},
    'availableFrom': '2026-12',
    'brands': ['Hettich'],
  },
  'projects': [
    {'id': 1, 'source': 'STUDIO', 'title': 'Lakeside 3BHK', 'homeType': '3BHK', 'costMin': 1240000, 'durationDays': 58},
  ],
});

Shortlist shortlist(Map<String, dynamic> j) => Shortlist.fromJson(j);

Consultation booking(Map<String, dynamic> extra) => Consultation.fromJson({
  'id': 3,
  'designerId': 7,
  'designerName': 'Ananya Rao',
  'format': 'SITE_VISIT',
  'status': 'REQUESTED',
  'slotAt': '2026-12-03T11:00:00+05:30',
  'durationMin': 60,
  ...extra,
});

Future<void> pump(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(1080, 14000);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(),
    home: MediaQuery(data: const MediaQueryData(disableAnimations: true, size: Size(415, 5300)), child: home),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    setMarketForTesting('IN');
    Api.configureForTesting(token: 't', leadId: 412, client: MockClient((r) async => http.Response('{}', 404)));
  });
  tearDown(() => Api.configureForTesting());

  test('consultation times keep the market wall clock', () {
    // 11:00 IST must read 11:00 on a phone in any zone.
    expect(formatSlot(wallTime('2026-12-03T11:00:00+05:30')), 'Thu 3 Dec, 11:00');
    expect(formatSlot(wallTime('2026-12-03T11:00:00Z')), 'Thu 3 Dec, 11:00');
  });

  test('register sends the chosen market', () async {
    Map<String, dynamic>? body;
    Api.configureForTesting(
      client: MockClient((r) async {
        body = jsonDecode(r.body) as Map<String, dynamic>;
        return http.Response(jsonEncode({'token': 'x', 'user': {'id': 1, 'role': 'CUSTOMER', 'country': 'GB'}}), 200);
      }),
    );
    setMarketForTesting('GB');
    await Api.register(name: 'Emma', email: 'e@x.co', phone: '+447700900123', city: 'London', propertyType: 'FLAT', code: '1');
    expect(body!['country'], 'GB');
  });

  test('the card trusts the server verified flag, not the checks list', () {
    expect(designer({'checks': [{'label': 'Identity', 'status': 'VERIFIED'}]}).verified, isFalse);
    expect(designer({'verified': true}).verified, isTrue);
  });

  test('market pack drives money and the cancellation rule', () {
    expect(market.money(1234567), '₹12,34,567');
    expect(market.moneyShort(1340000), '₹13.4 L');
    expect(market.canCancel, isFalse);
    setMarketForTesting('GB');
    expect(market.money(7200), '£7,200');
    expect(market.moneyShort(1340000), '£1,340,000');
    expect(market.cancelDays, 14);
    expect(market.formats.single.code, 'VIDEO');
  });

  group('profile', () {
    testWidgets('a designer with nothing shared shows honest empty states', (tester) async {
      await pump(tester, DesignerProfileScreen(designer: _bare, load: (_) async => _bare, loadShortlist: () async => null));
      expect(find.text('No BeSpoke reviews yet'), findsNWidgets(2)); // trust line + reviews card
      expect(find.text('No projects shared yet'), findsOneWidget);
      expect(find.textContaining('Checked by BeSpoke'), findsNothing);
      expect(find.byIcon(Icons.verified_outlined), findsNothing);
      // No package prices published yet: the block is left out, not invented.
      expect(find.text('BeSpoke packages'), findsNothing);
      // Older server (no shortlist): today's direct Connect still works.
      expect(find.text('Connect with Ananya'), findsOneWidget);
    });

    testWidgets('launch rules, poor fit and pending checks', (tester) async {
      await pump(
        tester,
        DesignerProfileScreen(
          designer: _full,
          load: (_) async => _full,
          loadShortlist: () async => shortlist({'max': 3, 'entries': []}),
        ),
      );
      expect(find.text('11'), findsOneWidget);
      expect(find.text('years · self-reported'), findsOneWidget);
      expect(find.text('38 verified reviews'), findsNWidgets(2));
      expect(find.text('Checked by BeSpoke: Identity'), findsOneWidget); // declared check is not listed as done
      // The mismatch is said once, with the way out.
      expect(find.text('Ananya takes 2BHK homes and up · yours is a 1BHK See who fits'), findsOneWidget);
      expect(find.text('Right for your home?'), findsOneWidget);
      expect(find.text('₹8 L–₹16 L'), findsOneWidget);
      expect(find.text('38 on BeSpoke'), findsOneWidget);
      expect(find.text('December 2026'), findsOneWidget);
      expect(find.text('Shared by studio'), findsOneWidget);
      expect(find.text('Book a consultation'), findsOneWidget);
      expect(find.text('Free 60-minute site visit'), findsOneWidget);

      await tester.tap(find.text('Checked by BeSpoke: Identity'));
      await tester.pumpAndSettle();
      expect(find.text('1 check done · 1 not checked yet'), findsOneWidget);
      // A membership is the studio's own claim, not a certificate in review.
      expect(find.text('Declared by the studio'), findsOneWidget); // pill only; the detail repeated it
      expect(find.text('Being checked'), findsNothing);
    });

    testWidgets('skeleton while loading, retry on failure', (tester) async {
      final pending = Completer<PublicDesigner>();
      var calls = 0;
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: DesignerProfileScreen(
          designer: _bare,
          load: (_) => ++calls == 1 ? pending.future : Future.value(_full),
          loadShortlist: () async => null,
        ),
      ));
      await tester.pump();
      expect(find.byType(Skeleton), findsWidgets);
      pending.completeError(ApiException('offline', 0));
      await tester.pumpAndSettle();
      expect(find.text("Couldn't load the full profile."), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('years · self-reported'), findsOneWidget);
    });

    testWidgets('bottom bar follows the project state', (tester) async {
      Future<void> show(Map<String, dynamic> list) =>
          pump(tester, DesignerProfileScreen(key: UniqueKey(), designer: _bare, load: (_) async => _bare, loadShortlist: () async => shortlist(list)));

      await show({'entries': [], 'assignedDesignerId': 7});
      expect(find.text('Message your designer'), findsOneWidget);

      await show({'entries': [], 'assignedDesignerId': 99, 'assignedStudioSlug': 'other'});
      expect(find.byType(FlowBar), findsNothing);

      await show({
        'entries': [
          {'designer': {'id': 7, 'name': 'Ananya Rao'}, 'status': 'CALL_BOOKED', 'consultation': {'id': 3, 'designerId': 7, 'status': 'REQUESTED'}},
        ],
      });
      expect(find.text('View your booking'), findsOneWidget);
      expect(find.text('Waiting for Ananya to confirm'), findsOneWidget);
    });
  });

  test('presence: online only when the server says so, else reply time, else nothing', () {
    expect(presenceLine(designer({'online': true, 'replyHours': 4})), 'Online now');
    expect(presenceLine(designer({'replyHours': 4})), 'Usually replies within 4 h');
    expect(presenceLine(designer({'replyHours': 24})), 'Usually replies within a day');
    expect(presenceLine(designer({})), isNull);
  });

  testWidgets('Google rating stands apart; a film leads the profile', (tester) async {
    final d = designer({
      'replyHours': 2,
      'google': {'rating': 4.8, 'count': 63, 'url': 'https://maps.google.com/x'},
      'page': {
        'film': {'posterUrl': '/p.jpg', 'videoUrl': '/f.mp4', 'captionsUrl': '/f.vtt', 'seconds': 15},
      },
    });
    await pump(tester, DesignerProfileScreen(designer: d, load: (_) async => d, loadShortlist: () async => null));
    expect(find.text('Usually replies within 2 h'), findsOneWidget);
    // No BeSpoke rating yet, and Google's is not used in its place.
    expect(find.text('No BeSpoke reviews yet'), findsNWidgets(2));
    expect(find.text('Google 4.8 (63) ›'), findsOneWidget);
    expect(find.text('Shown as Google shows it. Not part of the BeSpoke rating.'), findsOneWidget);
    expect(find.byType(FilmPoster), findsOneWidget);
    expect(find.text('Film · 0:15 · CC'), findsOneWidget);
  });

  testWidgets('brands carry the designer\'s reasons; specialities and languages show', (tester) async {
    final d = designer({
      'styles': ['Warm minimal'],
      'page': {
        'services': ['Modular kitchens'],
        'languages': ['English', 'Kannada'],
        'homeTypes': ['3BHK'],
        'brands': ['Greenpanel'],
        'brandNotes': [{'brand': 'Greenpanel', 'note': 'Smooth for painted shutters.'}],
      },
    });
    await pump(tester, DesignerProfileScreen(designer: d, load: (_) async => d, loadShortlist: () async => null));
    expect(find.text('BRANDS ANANYA TRUSTS'), findsOneWidget);
    expect(find.text('“Smooth for painted shutters.”'), findsOneWidget);
    expect(find.text('Warm minimal'), findsOneWidget);
    expect(find.text('Modular kitchens'), findsOneWidget);
    expect(find.text('English, Kannada'), findsOneWidget);
  });

  testWidgets('a search card never borrows the studio\'s photo', (tester) async {
    final d = designer({'portfolioUrls': ['/studio.jpg']});
    await pump(tester, DesignerSearchScreen(load: () async => DesignerSearch([d]), loadShortlist: () async => null));
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('a past home with a before and after opens on the after photo', (tester) async {
    final p = ShowcaseProject.fromJson({
      'id': 31,
      'title': 'Lakeside 3BHK',
      'area': 1650,
      'photos': [
        {'url': '/k-before.jpg', 'room': 'Kitchen', 'stage': 'BEFORE'},
        {'url': '/k-after.jpg', 'room': 'Kitchen', 'stage': 'AFTER'},
        {'url': '/walk.jpg', 'room': 'Living room', 'videoUrl': '/walk.mp4'},
      ],
    });
    await pump(tester, ShowcaseProjectScreen(project: p, load: (_) async => p));
    expect(find.byType(BeforeAfter), findsOneWidget);
    // Opens on the after photo: none of the before is visible yet.
    final clip = tester.widget<ClipRect>(find.byWidgetPredicate((w) => w is ClipRect && w.clipper is BeforeClip));
    expect((clip.clipper! as BeforeClip).getClip(const Size(400, 300)).width, 0);
    // The after photo isn't repeated outside the slider.
    expect(
      find.byWidgetPredicate((w) => w is Image && w.image is NetworkImage && (w.image as NetworkImage).url.endsWith('/k-after.jpg')),
      findsOneWidget,
    );
    expect(find.text('AFTER'), findsOneWidget);
    expect(find.text('BEFORE'), findsNothing);
    await tester.tap(find.text('Show before'));
    await tester.pumpAndSettle();
    expect(find.text('BEFORE'), findsOneWidget);
    expect(find.text('Show after'), findsOneWidget);
    expect(find.byType(FilmPoster), findsOneWidget);
    expect(find.text('1650 sq ft'), findsOneWidget);
  });

  group('knowledge centre', () {
    final data = KnowledgeCentre.fromJson({
      'categories': [
        {
          'slug': 'plywood',
          'name': 'Plywood',
          'brands': [
            {'name': 'Archidply'},
            {
              'name': 'Century Ply',
              'note': 'BWP for wet areas',
              'designerNotes': [
                {'designerId': 7, 'designerName': 'Ananya Rao', 'note': 'Under every sink, no exceptions.'},
              ],
            },
          ],
        },
      ],
      'guides': [
        {'slug': 'bwp-vs-mr', 'title': 'BWP vs MR plywood', 'summary': 'Where each belongs', 'readMinutes': 4, 'categorySlug': 'plywood'},
      ],
    });

    testWidgets('brands carry designer quotes; search reloads; guides open', (tester) async {
      final queries = <String?>[];
      await pump(tester, KnowledgeCentreScreen(load: ({q}) async { queries.add(q); return data; }));
      expect(find.text('“Under every sink, no exceptions.” Ananya Rao'), findsOneWidget);
      expect(find.text('4 min read'), findsOneWidget);
      // Brands first, guides after (as in v6); a brand with a reason before a bare name.
      double top(String t) => tester.getTopLeft(find.text(t)).dy;
      expect(top('Century Ply'), lessThan(top('Archidply')));
      expect(top('Archidply'), lessThan(top('BWP vs MR plywood')));
      expect(find.textContaining(RegExp(r'used by|\d+ designers|popular', caseSensitive: false)), findsNothing);

      await tester.enterText(find.byType(TextField), 'hettich');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(queries.last, 'hettich');
    });

    testWidgets('a guide renders its markdown', (tester) async {
      await pump(
        tester,
        GuideScreen(
          guide: data.guides.single,
          load: (_) async => Guide.fromJson({'slug': 'bwp-vs-mr', 'title': 'BWP vs MR plywood', 'body': '## Wet areas\n\nUse **BWP** under sinks.'}),
        ),
      );
      expect(find.text('Wet areas'), findsOneWidget);
      expect(find.textContaining('under sinks'), findsOneWidget);
    });

    test('an older server falls back to the Material Library brands', () async {
      Api.configureForTesting(
        client: MockClient((r) async => r.url.path == '/api/materials/categories'
            ? http.Response(jsonEncode([
                {'slug': 'hardware', 'name': 'Hardware', 'brands': [{'name': 'Hettich', 'note': 'Soft-close'}]},
              ]), 200)
            : http.Response('{}', 404)),
      );
      final k = await Api.knowledge();
      expect(k.categories.single.brands.single.name, 'Hettich');
      expect(k.guides, isEmpty);
      expect((await Api.knowledge(q: 'nothing')).categories.single.brands, isEmpty);
    });
  });

  testWidgets('a booking link opens the booking', (tester) async {
    await pump(tester, BookingLinkScreen(id: 3, load: (_) async => booking({'status': 'CONFIRMED'})));
    expect(find.text('You’re booked with Ananya'), findsOneWidget);
  });

  testWidgets('no homes means no homes cell, not "0 homes"', (tester) async {
    await pump(tester, DesignerProfileScreen(designer: _bare, load: (_) async => _bare, loadShortlist: () async => null));
    expect(find.textContaining('homes shared by studio'), findsNothing);
    expect(find.text('0'), findsNothing);
  });

  testWidgets('a confirmed booking offers Add to calendar; a visit today gets a door card', (tester) async {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final today = '${now.year}-${two(now.month)}-${two(now.day)}T23:00:00+05:30';
    final c = booking({'status': 'CONFIRMED', 'slotAt': today, 'address': 'Flat 1204, Lakeside'});
    await pump(tester, BookingStatusScreen(consultation: c, load: (_) async => c));
    expect(find.text('Add to calendar'), findsOneWidget);
    expect(find.text('Ananya visits today at 23:00'), findsOneWidget);
    expect(find.text('Tell your building or society security to expect Ananya'), findsOneWidget);

    final later = booking({'status': 'CONFIRMED'});
    await pump(tester, BookingStatusScreen(key: UniqueKey(), consultation: later, load: (_) async => later));
    expect(find.textContaining('visits today'), findsNothing);
  });

  testWidgets('studio page: honest rating, declared accreditation, team to choose from', (tester) async {
    final studio = PublicStudio.fromJson({
      'id': 1,
      'name': 'PK Architect',
      'slug': 'pk',
      'accreditation': 'IIID member',
      'designers': [
        {'id': 6, 'name': 'Payal Khandelwal', 'title': 'Director', 'replyHours': 4},
      ],
    });
    await pump(tester, StudioScreen(studio: studio, load: (_) async => studio));
    expect(find.text('No BeSpoke reviews yet'), findsOneWidget);
    expect(find.text('New studio'), findsNothing);
    expect(find.text('Declared by the studio'), findsOneWidget);
    expect(find.byIcon(Icons.verified_outlined), findsNothing); // not KYC-verified
    expect(find.text('Your designer at PK Architect'), findsOneWidget);
    expect(find.text('Usually replies within 4 h'), findsOneWidget);
    expect(find.text('Meet the designer'), findsOneWidget);
  });

  group('search', () {
    testWidgets('no brief, and the fourth save shows the server reason', (tester) async {
      final result = DesignerSearch([_bare, designer({'id': 8, 'name': 'Priya Menon', 'fit': {'level': 'FIT', 'likeYours': 4}})]);
      await pump(
        tester,
        DesignerSearchScreen(
          load: () async => result,
          loadShortlist: () async => shortlist({'max': 3, 'entries': []}),
          save: (_) async => throw ApiException('Your shortlist already has 3 designers.', 409),
        ),
      );
      expect(find.text('No brief yet · Start (2 min) ›'), findsOneWidget);
      expect(find.text('✓ Fits your brief · Priya has shared 4 homes like yours'), findsOneWidget);
      expect(find.text('→ Add your brief to see the fit'), findsOneWidget);
      expect(find.text('New on BeSpoke'), findsNWidgets(2));
      await tester.tap(find.byTooltip('Save to compare').first);
      await tester.pumpAndSettle();
      expect(find.text('Your shortlist already has 3 designers.'), findsOneWidget);
    });
  });

  group('booking', () {
    testWidgets('requested is not confirmed', (tester) async {
      final c = booking({});
      await pump(tester, BookingStatusScreen(consultation: c, load: (_) async => c));
      expect(find.text('Request sent'), findsOneWidget);
      expect(find.textContaining('You’re booked'), findsNothing);
      expect(find.text('Thu 3 Dec, 11:00'), findsOneWidget);
    });

    testWidgets('a new request goes back home after a moment', (tester) async {
      final c = booking({});
      await pump(tester, Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => BookingStatusScreen(consultation: c, load: (_) async => c, goHome: true),
          )),
          child: const Text('home'),
        ),
      ));
      await tester.tap(find.text('home'));
      await tester.pumpAndSettle();
      expect(find.text('Request sent'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Request sent'), findsNothing);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('a proposed time can be accepted', (tester) async {
      final c = booking({'proposedAt': '2026-12-04T15:00:00+05:30'});
      Api.configureForTesting(
        token: 't',
        leadId: 412,
        client: MockClient((r) async => r.url.path == '/api/my/consultations/3/proposal' && jsonDecode(r.body)['accept'] == true
            ? http.Response(jsonEncode({'id': 3, 'designerId': 7, 'designerName': 'Ananya Rao', 'format': 'SITE_VISIT', 'status': 'CONFIRMED', 'slotAt': '2026-12-04T15:00:00+05:30', 'address': 'Flat 1204, Lakeside'}), 200)
            : http.Response('{}', 404)),
      );
      await pump(tester, BookingStatusScreen(consultation: c, load: (_) async => c));
      expect(find.text('Ananya suggests another time'), findsOneWidget);
      expect(find.text('Fri 4 Dec, 15:00'), findsOneWidget);
      await tester.tap(find.text('Accept this time'));
      await tester.pumpAndSettle();
      expect(find.text('You’re booked with Ananya'), findsOneWidget);
      expect(find.textContaining('Flat 1204, Lakeside'), findsOneWidget);
    });

    testWidgets('done without a summary says so and still lets you decide', (tester) async {
      final c = booking({'status': 'DONE'});
      await pump(tester, BookingStatusScreen(consultation: c, load: (_) async => c));
      expect(find.text('Ananya hasn’t sent the summary yet'), findsOneWidget);
      expect(find.text('See your shortlist'), findsOneWidget);
      expect(find.byTooltip('Message'), findsOneWidget); // questions go to BeSpoke support
    });

    testWidgets('summary shows non-binding estimate', (tester) async {
      final c = booking({
        'status': 'DONE',
        'summary': {'discussed': ['An open kitchen'], 'recommendation': 'Premium package', 'buildMin': 1340000, 'buildMax': 1480000, 'sentAt': '2026-12-03T10:00:00Z'},
      });
      await pump(tester, BookingStatusScreen(consultation: c, load: (_) async => c));
      expect(find.text('Ananya’s summary'), findsOneWidget);
      expect(find.text('₹13.4 L–₹14.8 L'), findsOneWidget);
      expect(find.text('From your call · not binding'), findsOneWidget);
    });

    testWidgets('a declined booking leads back to other designers', (tester) async {
      final c = booking({'status': 'DECLINED', 'declineReason': 'Fully booked until March.'});
      await pump(tester, BookingStatusScreen(consultation: c, load: (_) async => c));
      expect(find.text('Ananya can’t take your project'), findsOneWidget);
      expect(find.text('Fully booked until March.'), findsOneWidget);
      expect(find.text('See designers who fit'), findsOneWidget);
    });

    testWidgets('a visit needs an address before it can be requested', (tester) async {
      String? sent;
      await pump(
        tester,
        BookConsultationScreen(
          designer: _bare,
          loadSlots: (_) async => [
            SlotDay.fromJson({
              'date': '2026-12-03',
              'slots': [
                {'at': '2026-12-03T11:00:00+05:30'},
                {'at': '2026-12-03T12:30:00+05:30', 'taken': true},
              ],
            }),
          ],
          submit: ({required designerId, required format, required slotAt, address}) async {
            sent = '$format|$slotAt|$address';
            return booking({});
          },
        ),
      );
      expect(find.text('Shared with Ananya only after the visit is confirmed.'), findsOneWidget);
      // A taken slot can't be picked.
      expect(tester.widget<InkWell>(find.ancestor(of: find.text('12:30'), matching: find.byType(InkWell))).onTap, isNull);
      await tester.tap(find.text('11:00'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Request Thu 3 Dec, 11:00'));
      await tester.pumpAndSettle();
      expect(find.text('Enter the full address for the visit.'), findsOneWidget);
      expect(sent, isNull);
      await tester.enterText(find.byType(TextField), 'Flat 1204, Lakeside Habitat, 560066');
      await tester.tap(find.text('Request Thu 3 Dec, 11:00'));
      await tester.pumpAndSettle();
      expect(sent, 'SITE_VISIT|2026-12-03T11:00:00+05:30|Flat 1204, Lakeside Habitat, 560066');
      expect(find.text('Request sent'), findsOneWidget);
    });
  });

  group('shortlist', () {
    final entries = [
      {'designer': {'id': 7, 'name': 'Ananya Rao', 'fit': {'level': 'FIT', 'likeYours': 6}}, 'status': 'CALL_DONE'},
      {'designer': {'id': 8, 'name': 'Priya Menon', 'fit': {'level': 'FIT', 'likeYours': 4}}, 'status': 'SAVED'},
    ];

    test('rows that are the same for everyone are hidden and named', () {
      final rows = compareRows(shortlist({'entries': entries}).entries);
      expect(rows.shown.map((r) => r.label), ['Fit']);
      expect(rows.same.map((r) => r.label), ['Rating']);
      // Nobody has a fee or estimate yet: not shown, not listed as "same".
      expect([...rows.shown, ...rows.same].map((r) => r.label), isNot(contains('Design fee')));
    });

    testWidgets('picking one while another call is booked asks: decide now or wait', (tester) async {
      final booked = [
        {'designer': {'id': 7, 'name': 'Ananya Rao'}, 'status': 'CALL_DONE'},
        {
          'designer': {'id': 8, 'name': 'Priya Menon'},
          'status': 'CALL_BOOKED',
          'consultation': {'id': 4, 'designerId': 8, 'status': 'CONFIRMED', 'format': 'SITE_VISIT', 'slotAt': '2026-12-14T11:00:00+05:30'},
        },
      ];
      await pump(tester, ShortlistScreen(load: () async => shortlist({'max': 3, 'entries': booked})));
      await tester.tap(find.text('Choose').first);
      await tester.pumpAndSettle();
      expect(find.text('Priya’s visit is Mon 14 Dec, 11:00.'), findsOneWidget);
      await tester.tap(find.text('Wait for Priya'));
      await tester.pumpAndSettle();
      expect(find.text('Your booking with Priya stays. Compare again after the call.'), findsOneWidget);
      expect(find.text('Choose a designer'), findsOneWidget); // pick cleared

      await tester.tap(find.text('Choose').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Decide now'));
      await tester.pumpAndSettle();
      expect(find.text('Work with Ananya?'), findsOneWidget);
      expect(find.textContaining('Your booking with Priya is cancelled'), findsOneWidget);
    });

    testWidgets('statuses, and choosing without a call', (tester) async {
      int? chosen;
      await pump(tester, ShortlistScreen(load: () async => shortlist({'max': 3, 'entries': entries}), choose: (id) async { chosen = id; }));
      expect(find.text('Call done'), findsOneWidget);
      expect(find.text('Saved'), findsOneWidget);
      expect(find.textContaining('Same for every designer, so not shown:'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Choose a designer')).onPressed, isNull);

      // Priya is only saved: no call needed to choose.
      await tester.tap(find.text('Choose').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue with Priya'));
      await tester.pumpAndSettle();
      expect(find.text('Connecting is final'), findsOneWidget);
      expect(chosen, isNull); // nothing moves until the confirm step
    });
  });

  group('after choosing', () {
    Journey journey(Map<String, dynamic> extra) => Journey.fromJson({
      'company': {'name': 'Studio Kaari', 'city': 'London'},
      'designer': {'name': 'Harriet Cole'},
      'transferState': 'ACCEPTED',
      ...extra,
    });
    final now = DateTime.utc(2026, 12, 1);
    Future<void> show(WidgetTester tester, Journey j, {List<Quote> quotes = const []}) => pump(
      tester,
      WorkingWithScreen(key: UniqueKey(), loadJourney: () async => j, loadQuotes: () async => quotes, now: () => now),
    );

    testWidgets('India has no cancel link', (tester) async {
      await show(tester, journey({}));
      expect(find.text('You’re working with Harriet'), findsOneWidget);
      expect(find.textContaining('Cancel ›'), findsNothing);
      expect(find.text('Talk to BeSpoke support ›'), findsOneWidget);
    });

    testWidgets('UK shows the deadline, then each cancellation state', (tester) async {
      setMarketForTesting('GB');
      await show(tester, journey({'cancelUntil': '2026-12-04T12:00:00Z'}));
      expect(find.textContaining('You can cancel until', findRichText: true), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);

      // The deadline has passed: no cancel action.
      await show(tester, journey({'cancelUntil': '2026-11-30T12:00:00Z'}));
      expect(find.textContaining('The cancellation period ended on'), findsOneWidget);
      expect(find.text('Cancel'), findsNothing);

      await show(tester, journey({'cancellation': {'status': 'REQUESTED', 'requestedAt': '2026-12-01T09:00:00Z'}}));
      expect(find.text('Cancellation requested'), findsOneWidget);
      expect(find.textContaining('Refund of'), findsNothing);

      await show(tester, journey({
        'cancellation': {'status': 'COMPLETED', 'completedAt': '2026-12-02T09:00:00Z', 'refundAmount': 880, 'refundedAt': '2026-12-03T09:00:00Z'},
      }));
      expect(find.text('Your agreement is cancelled'), findsOneWidget);
      expect(find.textContaining('Refund of £880 sent on'), findsOneWidget);

      // Any refund fact alone is enough to say a refund was sent.
      await show(tester, journey({'cancellation': {'status': 'COMPLETED', 'refundAmount': 880}}));
      expect(find.text('Refund of £880 sent.'), findsOneWidget);
    });

    testWidgets('a new quote without a change note is not shown as changed terms', (tester) async {
      Quote quote(int v, String status) => Quote.fromJson({'id': v, 'version': v, 'title': 'Full home', 'status': status, 'total': 1});
      await show(tester, journey({}), quotes: [quote(1, 'APPROVED'), quote(2, 'SENT')]);
      expect(find.text('Harriet proposes changes'), findsNothing);
    });

    testWidgets('changed terms keep the current quote until accepted', (tester) async {
      Quote quote(int v, String status, num total, [String? note]) => Quote.fromJson(
        {'id': v, 'version': v, 'title': 'Full home', 'status': status, 'total': total, 'changeNote': note},
      );
      String? decided;
      await show(tester, journey({}), quotes: [quote(1, 'APPROVED', 1340000), quote(2, 'SENT', 1410000, 'Adds the quartz countertop')]);
      await tester.tap(find.text('Harriet proposes changes'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Nothing changes unless you accept'), findsOneWidget);
      expect(find.text('₹13,40,000'), findsOneWidget);
      expect(find.text('₹14,10,000'), findsOneWidget);
      expect(find.text('Adds the quartz countertop'), findsOneWidget);
      expect(decided, isNull);
    });
  });
}
