// OFFERS FOR YOU (owner, 2026-12-07; off until turned on since 2026-12-08): personal offers only,
// one card per thing the user wants, each opening a search for it through
// /go, interests removable, and Home's sliding row.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/features/offers/for_you_carousel.dart';
import 'package:myassistant/features/offers/gender_choice.dart';
import 'package:myassistant/features/offers/offer_card.dart';
import 'package:myassistant/features/offers/offers_screen.dart';
import 'package:myassistant/features/offers/offers_service.dart';
import 'package:myassistant/features/offers/personal_opt_in.dart';
import 'package:myassistant/features/offers/store_choice_screen.dart';
import 'package:myassistant/models/listing.dart';
import 'package:myassistant/services/sign_out_cleanup.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _summary({bool personal = true, bool offers = true}) => {
      'consent': {'personal': personal, 'byDefault': true},
      'notice': {'version': 'offers-v2'},
      'offers': offers
          ? [
              {'key': 'interest:7', 'label': 'Partner Offer', 'personal': true, 'title': 'Running Shoes',
                'body': 'On Myntra', 'reason': 'Because you mentioned running shoes.', 'cashback': true, 'topic': 'fashion',
                'target': 'https://www.myntra.com/running-shoes?rawQuery=running%20shoes',
                'merchant': {'id': 'myntra', 'name': 'Myntra', 'color': '#FF3F6C'}},
              {'key': 'interest:8', 'label': '', 'title': 'Air Fryer', 'body': 'On Amazon', 'topic': 'home',
                'merchant': {'id': 'amazon', 'name': 'Amazon', 'color': '#FF9900'}},
              {'key': 'broken'},
            ]
          : [],
      'interests': personal
          ? [
              {'id': 7, 'topic': 'fashion', 'topicName': 'Fashion', 'detail': 'Running Shoes', 'source': 'auto'},
              {'id': 8, 'topic': 'home', 'topicName': 'Home and Kitchen', 'detail': 'Air Fryer', 'source': 'you'},
            ]
          : [],
    };

class _Fake {
  Map<String, dynamic> summary = _summary();
  final calls = <String>[];

  OffersService service() => OffersService()
    ..getJson = (path) async {
      calls.add('GET $path');
      return summary;
    }
    ..send = (path, method, body) async {
      calls.add('$method $path $body');
      final on = (body as Map)['on'] as bool;
      summary = _summary(personal: on, offers: on);
      return {'personal': on};
    }
    ..delete = (path) async {
      calls.add('DELETE $path');
      return {'ok': true};
    };
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1080, 6400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  test('every offer is labelled, broken rows are dropped, and each opens a search for its item', () {
    final s = OffersSummary.fromJson(_summary());
    expect(s.offers.length, 2);
    expect(s.offers.every((o) => o.label == 'Partner Offer'), isTrue);
    expect(s.offers.first.goPath,
        '/go/myntra?url=https%3A%2F%2Fwww.myntra.com%2Frunning-shoes%3FrawQuery%3Drunning%2520shoes');
    expect(s.offers.last.goPath, '/go/amazon', reason: 'no search: the store itself');
    expect(s.offers.last.imageUrl, isNull, reason: 'no photo yet');
    final withPhoto = PartnerOffer.fromJson({'key': 'k', 'image': '/offer-img/abc.jpg', 'merchant': {'id': 'amazon'}})!;
    expect(withPhoto.imageUrl, endsWith('/offer-img/abc.jpg'));
    expect(PartnerOffer.fromJson({'key': 'k', 'image': 'https://evil.example/x.jpg', 'merchant': {'id': 'a'}})!.imageUrl, isNull,
        reason: 'only our own server serves photos');
    expect(s.interests.first.source, 'auto');
    expect(s.noticeVersion, 'offers-v2');
  });

  // 2026-12-08 (the DPDP Act): off until the person turns it on.
  test('Personalised Offers is on only when the server says so; the notice and whether they have chosen are read', () {
    expect(OffersSummary.fromJson(const {}).personal, isFalse);
    expect(OffersSummary.fromJson({'consent': {'personal': null}}).personal, isFalse);
    expect(OffersSummary.fromJson({'consent': {'personal': false}}).personal, isFalse);
    final on = OffersSummary.fromJson({
      'consent': {'personal': true, 'byDefault': false},
      'notice': {'version': 'offers-v3', 'body': ' Personalised Offers is off until you turn it on. '},
    });
    expect([on.personal, on.decided, on.noticeVersion], [true, true, 'offers-v3']);
    expect(on.noticeBody, 'Personalised Offers is off until you turn it on.');
    expect(OffersSummary.fromJson({'consent': {'personal': false, 'byDefault': true}}).decided, isFalse);
    // An older server sends no notice text: the app has words of its own.
    expect(PersonalOptIn.noticeOf(OffersSummary.fromJson(const {})), PersonalOptIn.fallbackNotice);
  });

  test('the card that turns it on is kept although it has no store', () {
    final card = PartnerOffer.fromJson({'key': 'consent:personal', 'action': 'opt_in', 'title': 'Offers Chosen for You',
      'body': 'Turn on Personalised Offers to see picks based on what you are shopping for.', 'reason': 'Off until you turn it on'});
    expect(card, isNotNull);
    expect([card!.asksToTurnOn, card.asksForGender, card.isQuestion], [true, false, true]);
    expect(PartnerOffer.fromJson({'key': 'x', 'action': 'something_new'}), isNull, reason: 'an unknown card is not shown');
  });

  // Review, 2026-12-08: the cards were kept across sign-out.
  test('signing out, or another account arriving, leaves none of the last account\'s offers', () async {
    final f = _Fake();
    OffersService.instance
      ..getJson = f.service().getJson
      ..send = f.service().send;
    await OffersService.instance.load();
    expect(OffersService.instance.current.value!.offers, isNotEmpty);
    SignOutCleanup.forgetAccountCaches();
    expect(OffersService.instance.current.value, isNull);
    // ...and the next Home loads afresh rather than waiting out the ten minutes.
    final before = f.calls.length;
    await OffersService.instance.ensureFresh();
    expect(f.calls.length, greaterThan(before - 1));
    expect(OffersService.instance.current.value, isNotNull);
    SharedPreferences.setMockInitialValues({});
    await SignOutCleanup.run();
    expect(OffersService.instance.current.value, isNull);
  });

  test("a card takes the store's colour, and falls back when there is none", () {
    final o = OffersSummary.fromJson(_summary()).offers.first;
    expect(OfferCard.colorOf(o), const Color(0xFFFF3F6C));
    expect(OfferCard.iconOf('travel'), Icons.flight_takeoff_rounded);
  });

  test('a listing that is a paid placement is marked sponsored', () {
    expect(ProCard.fromJson({'slug': 'a', 'sponsored': true}).sponsored, isTrue);
    expect(ProCard.fromJson({'slug': 'a'}).sponsored, isFalse);
  });

  testWidgets('the screen shows only personal offers and interests, and a tap opens the tracked search', (tester) async {
    final f = _Fake();
    final opened = <String>[];
    await _pump(tester, OffersScreen(service: f.service(), onOpen: (o) async { opened.add(o.goPath); return true; }));
    expect(tester.takeException(), isNull);
    expect(find.text('Running Shoes'), findsWidgets);
    expect(find.text('PARTNER OFFER'), findsNothing, reason: 'no label on the card front (owner)');
    expect(find.textContaining('On Myntra'), findsNothing, reason: 'no store name on the card front (owner)');
    expect(find.text('Because you mentioned running shoes.'), findsOneWidget);
    expect(find.text('YOUR INTERESTS'), findsOneWidget);
    expect(find.textContaining('Ways to Save'), findsNothing);

    await tester.tap(find.text('Running Shoes').first);
    await tester.pump();
    expect(opened.single, startsWith('/go/myntra?url='));
  });

  testWidgets('an interest can be removed with one tap', (tester) async {
    final f = _Fake();
    await _pump(tester, OffersScreen(service: f.service()));
    await tester.tap(find.byTooltip('Remove Air Fryer'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(f.calls, contains('DELETE /offers/interests/8'));
  });

  testWidgets('turning off asks first, then records the choice; nothing personal is left', (tester) async {
    final f = _Fake();
    await _pump(tester, OffersScreen(service: f.service()));
    await tester.tap(find.byType(Switch));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Cancel'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(f.calls.where((c) => c.startsWith('PUT')), isEmpty);

    await tester.tap(find.byType(Switch));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Turn Off'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(f.calls.where((c) => c.startsWith('PUT')).single, contains('on: false'));
    expect(find.text('Offers Chosen for You'), findsOneWidget, reason: 'the card that turns it back on');
    expect(find.text('Running Shoes'), findsNothing);
  });

  // The picks by the profile's gender need no consent: See All shows them
  // while Personalised Offers is off, with the notice and one button.
  testWidgets('off: See All still shows the picks, with a card that says what turning it on means and turns it on', (tester) async {
    final f = _Fake()
      ..summary = {
        'consent': {'personal': false, 'byDefault': true},
        'notice': {'version': 'offers-v3', 'body': 'Personalised Offers is off until you turn it on. The network receives the store\'s address and an anonymous click reference, and nothing else.'},
        'offers': [
          {'key': 'consent:personal', 'action': 'opt_in', 'title': 'Offers Chosen for You', 'body': 'x', 'reason': 'Off until you turn it on'},
          {'key': 'starter:f:kurtis', 'label': 'Partner Offer', 'title': 'Kurtis', 'body': 'On Myntra', 'reason': 'Trending now',
            'topic': 'fashion', 'gender': 'f', 'merchant': {'id': 'myntra', 'name': 'Myntra', 'color': '#FF3F6C'}},
        ],
        'interests': [],
      };
    await _pump(tester, OffersScreen(service: f.service()));
    expect(find.text('Kurtis'), findsOneWidget, reason: 'the picks are shown');
    expect(find.text('Offers Chosen for You'), findsOneWidget, reason: 'one card, not the server card as well');
    expect(find.textContaining('the store\'s address and an anonymous click reference'), findsOneWidget);
    expect(find.text('Personalised Offers Is Off'), findsNothing);
    await tester.tap(find.text('Turn On Personalised Offers'));
    await tester.pump(const Duration(milliseconds: 300));
    final put = f.calls.where((c) => c.startsWith('PUT')).single;
    expect(put, contains('on: true'));
    expect(put, contains('noticeVersion: offers-v3'));
    expect(put, contains('source: offers_screen'));
  });

  testWidgets('no gender set: See All asks who you shop for first, with a button that opens the choice', (tester) async {
    final f = _Fake()
      ..summary = {
        'consent': {'personal': true, 'byDefault': false},
        'notice': {'version': 'offers-v3'},
        'offers': [
          {'key': 'profile:gender', 'action': 'set_gender', 'title': 'Set Who You Shop For', 'body': 'x', 'reason': 'Tap to choose'},
          {'key': 'starter:u:air fryers', 'label': 'Partner Offer', 'title': 'Air Fryers', 'body': 'On Amazon', 'reason': 'Trending now',
            'topic': 'home', 'gender': 'u', 'merchant': {'id': 'amazon', 'name': 'Amazon', 'color': '#FF9900'}},
        ],
        'interests': [],
      };
    await _pump(tester, OffersScreen(service: f.service()));
    expect(find.text('Set Who You Shop For'), findsOneWidget, reason: 'asked once, as a question');
    expect(find.text('Air Fryers'), findsOneWidget);
    final ask = tester.getTopLeft(find.text('Set Who You Shop For')).dy;
    expect(ask, lessThan(tester.getTopLeft(find.text('Air Fryers')).dy), reason: 'above the picks');
    await tester.tap(find.text('Choose'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Male'), findsOneWidget);
    expect(find.text('Female'), findsOneWidget);
  });

  testWidgets('Home: the card that asks shows the notice first; Not Now changes nothing, Turn On records the yes', (tester) async {
    final f = _Fake()
      ..summary = {
        'consent': {'personal': false, 'byDefault': true},
        'notice': {'version': 'offers-v3', 'body': 'Personalised Offers is off until you turn it on. We never use health details.'},
        'offers': [
          {'key': 'consent:personal', 'action': 'opt_in', 'title': 'Offers Chosen for You', 'body': 'x', 'reason': 'Off until you turn it on'},
        ],
        'interests': [],
      };
    OffersService.instance
      ..getJson = f.service().getJson
      ..send = f.service().send;
    await OffersService.instance.load();
    await _pump(tester, OfferCard(offer: OffersService.instance.current.value!.offers.single));
    await tester.tap(find.text('Offers Chosen for You'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Turn On Personalised Offers?'), findsOneWidget);
    expect(find.textContaining('We never use health details.'), findsOneWidget);
    await tester.tap(find.text('Not Now'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(f.calls.where((c) => c.startsWith('PUT')), isEmpty);

    await tester.tap(find.text('Offers Chosen for You'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Turn On'));
    await tester.pump(const Duration(milliseconds: 300));
    final put = f.calls.where((c) => c.startsWith('PUT')).single;
    expect(put, contains('on: true'));
    expect(put, contains('noticeVersion: offers-v3'));
    expect(put, contains('source: for_you'));
    await tester.pump(const Duration(seconds: 5)); // the confirmation leaves
    OffersService.instance.reset();
  });

  testWidgets('with nothing learned yet, the screen says how offers appear', (tester) async {
    final f = _Fake()..summary = _summary(offers: false);
    await _pump(tester, OffersScreen(service: f.service()));
    expect(find.text('Your Offers Will Appear Here'), findsOneWidget);
  });

  testWidgets('Home: the For You section slides on its own, and stays hidden only when the server sends nothing', (tester) async {
    final f = _Fake();
    final svc = f.service();
    await _pump(tester, ForYouSection(service: svc, interval: const Duration(seconds: 2)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('For You'), findsOneWidget);
    final pages = tester.widget<PageView>(find.byType(PageView)).controller!;
    expect(pages.page, 0);
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 600));
    expect(pages.page!, greaterThan(0.8), reason: 'moved to the next card by itself');

    svc.current.value = OffersSummary.fromJson(_summary(offers: false));
    await tester.pump();
    expect(find.text('For You'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  // Owner, 2026-12-09 (Jeans and Belts showed a model in a blazer on build
  // 266): no stand-in photo, ever. A picture that is missing or does not
  // load leaves the neutral icon tile with the item's name on it.
  testWidgets('a card never shows a stand-in photo: missing or failed pictures leave the icon tile and the name', (tester) async {
    expect(File('lib/features/offers/offer_card.dart').readAsStringSync().contains('assets/'), isFalse,
        reason: 'the card has no asset photo to fall back on');
    for (final image in ['', '/offer-img/e42f7cc66459e3f9649828b8.jpg']) {
      final o = PartnerOffer.fromJson({
        'key': 'starter:m:jeans', 'title': 'Jeans', 'reason': 'Trending now', 'topic': 'fashion', 'gender': 'm',
        'image': image, 'query': 'jeans for men', 'merchant': {'id': 'myntra', 'name': 'Myntra'},
      })!;
      // In a test every network picture fails to load (HTTP 400).
      await _pump(tester, OfferCard(offer: o));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      final shown = tester.widgetList<Image>(find.byType(Image));
      expect(shown.where((i) => i.image is AssetImage || i.image is ExactAssetImage), isEmpty, reason: 'no asset photo for "$image"');
      expect(find.byIcon(OfferCard.iconOf('fashion')), findsOneWidget, reason: 'the icon tile shows for "$image"');
      expect(find.text('Jeans'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a card opens the stores that sell it; each opens a tracked search there', (tester) async {
    final o = PartnerOffer.fromJson({
      'key': 'starter:male:watches', 'title': 'Watches', 'reason': 'Trending now', 'topic': 'fashion',
      'query': 'watches for men',
      'merchant': {'id': 'myntra', 'name': 'Myntra'},
      'stores': [
        {'id': 'myntra', 'name': 'Myntra', 'target': 'https://www.myntra.com/watches-for-men', 'cashback': true},
        {'id': 'ajio', 'name': 'AJIO', 'target': 'https://www.ajio.com/search/?text=watches'},
        {'id': 'flipkart', 'name': 'Flipkart', 'target': 'https://www.flipkart.com/search?q=watches'},
        {'name': 'broken'},
      ],
    })!;
    expect(o.stores.length, 3);
    await _pump(tester, OfferCard(offer: o));
    await tester.tap(find.text('Watches'));
    await tester.pumpAndSettle();
    expect(find.byType(StoreChoiceScreen), findsOneWidget);
    // A fresh app, so the page pushed above is not the one tapped below.
    await tester.pumpWidget(const SizedBox());

    final opened = <String>[];
    await _pump(tester, StoreChoiceScreen(offer: o, openPath: (p) async { opened.add(p); return true; }));
    expect(find.text('CHOOSE A STORE'), findsOneWidget);
    for (final n in ['Myntra', 'AJIO', 'Flipkart']) {
      expect(find.text(n), findsOneWidget);
    }
    expect(find.text('Cashback available'), findsWidgets);
    expect(find.text('Search for watches for men'), findsNWidgets(2));
    await tester.tap(find.text('AJIO'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(opened.single, startsWith('/go/ajio?url='));
  });

  test("each pick says who it is for; the card asking for the gender is kept although it has no store", () {
    final men = PartnerOffer.fromJson({'key': 'starter:m:shirts', 'title': 'Shirts', 'gender': 'm', 'topic': 'fashion',
      'merchant': {'id': 'myntra', 'name': 'Myntra'}})!;
    expect(men.gender, 'm');
    expect(men.asksForGender, isFalse);
    expect(PartnerOffer.fromJson({'key': 'x', 'title': 'X', 'gender': 'zz', 'merchant': {'id': 'amazon'}})!.gender, 'u');
    final ask = PartnerOffer.fromJson({'key': 'profile:gender', 'action': 'set_gender', 'title': 'Picks for You',
      'reason': 'Tell us who to shop for', 'merchant': null, 'stores': []})!;
    expect(ask.asksForGender, isTrue);
    // A product row without a store is still dropped.
    expect(PartnerOffer.fromJson({'key': 'y', 'title': 'Y', 'merchant': null}), isNull);
    expect(GenderChoice.labelOf('male'), 'Male');
    expect(GenderChoice.labelOf(null), 'Not Set');
  });

  testWidgets('the card asking for the gender opens the choice; a choice is saved and For You is loaded again',
      (tester) async {
    final fake = _Fake();
    final saved = <String>[];
    GenderChoice.save = (g) async { saved.add(g); return {'user': {'gender': g}}; };
    addTearDown(() => GenderChoice.save = (g) async => null);
    final ask = PartnerOffer.fromJson({'key': 'profile:gender', 'action': 'set_gender', 'title': 'Picks for You',
      'reason': 'Tell us who to shop for'})!;
    await _pump(tester, OfferCard(offer: ask));
    await tester.tap(find.text('Picks for You'));
    await tester.pumpAndSettle();
    expect(find.text('Shopping Picks For'), findsOneWidget);
    expect(find.text('Prefer Not to Say'), findsOneWidget);
    // Saving goes through GenderChoice.set with a given service in tests.
    await tester.tap(find.text('Male'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(saved.single, 'male');
    final ok = await GenderChoice.set('female', offers: fake.service());
    expect(ok, isTrue);
    expect(fake.calls, contains('GET /offers'));
    await tester.pump(const Duration(seconds: 3));
  });
}
