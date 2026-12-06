// OFFERS & SAVINGS (owner, 2026-12-06): consent, labels, the guide and
// What We Know About You.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/features/offers/interests_screen.dart';
import 'package:myassistant/features/offers/offers_screen.dart';
import 'package:myassistant/features/offers/offers_service.dart';
import 'package:myassistant/models/listing.dart';

Map<String, dynamic> _summary({bool? personal = false}) => {
      'consent': {'personal': personal, 'decidedAt': null},
      'notice': {'version': 'offers-v1', 'title': 'Personalised Offers', 'body': 'Stores never receive your name.'},
      'guide': [
        {'id': 'gifts', 'icon': 'gift', 'title': 'Never Miss a Birthday Gift', 'body': 'Tell the assistant birthdays.',
          'trySaying': 'Remember that Amma\'s birthday is on 12 March', 'action': {'kind': 'ask', 'target': 'Remember a birthday for me'}},
        {'id': 'daily_deal', 'icon': 'offer', 'title': 'One Offer a Day, Only If You Want It', 'body': 'Turn it on.',
          'trySaying': '', 'action': {'kind': 'screen', 'target': 'interests'}},
      ],
      'offers': [
        {'key': 'date:Ravi:birthday', 'label': 'Partner Offer', 'personal': true, 'title': 'A Gift for Ravi',
          'body': 'Flowers from Ferns N Petals.', 'reason': "Ravi's birthday is in 2 days.", 'cashback': true,
          'merchant': {'id': 'fnp', 'name': 'Ferns N Petals'}},
        {'key': 'store:myntra', 'label': '', 'title': 'Shop at Myntra', 'merchant': {'id': 'myntra', 'name': 'Myntra'}},
        {'key': 'broken'},
      ],
      'topics': [
        {'id': 'fashion', 'name': 'Fashion'},
        {'id': 'travel', 'name': 'Travel and Stays'},
      ],
    };

class _Fake {
  Map<String, dynamic> summary = _summary();
  final calls = <String>[];
  List<Map<String, dynamic>> interests = [
    {'id': 1, 'topic': 'fashion', 'topicName': 'Fashion', 'detail': 'Sarees', 'source': 'assistant', 'at': 1},
    {'id': 2, 'topic': 'travel', 'topicName': 'Travel and Stays', 'detail': '', 'source': 'you'},
  ];

  OffersService service() => OffersService()
    ..getJson = (path) async {
      calls.add('GET $path');
      return path == '/offers/interests' ? {'interests': interests} : summary;
    }
    ..send = (path, method, body) async {
      calls.add('$method $path $body');
      if (path == '/offers/consent') return {'personal': (body as Map)['on']};
      if (path == '/offers/interests') return {'error': 'We do not use health details for offers.', 'rejected': true};
      return null;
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
  await tester.pumpWidget(MaterialApp(home: child));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  test('every offer is labelled, even when the server sent no label; broken rows are dropped', () {
    final s = OffersSummary.fromJson(_summary());
    expect(s.offers.length, 2);
    expect(s.offers.every((o) => o.label == 'Partner Offer'), isTrue);
    expect(s.offers.first.reason, "Ravi's birthday is in 2 days.");
    expect(s.offers.first.cashback, isTrue);
    expect(s.topics.first, ('fashion', 'Fashion'));
    expect(s.notice.version, 'offers-v1');
  });

  test('consent: never asked is null and counts as off', () {
    final s = OffersSummary.fromJson(_summary(personal: null));
    expect(s.personal, isNull);
    expect(s.personalOn, isFalse);
    expect(OffersSummary.fromJson(const {}).personalOn, isFalse);
  });

  test('interests say where they came from', () {
    final i = OfferInterest.fromJson({'id': 3, 'topic': 'fashion', 'topicName': 'Fashion', 'detail': 'Sarees', 'source': 'assistant'})!;
    expect(i.label, 'Sarees (Fashion)');
    expect(i.byAssistant, isTrue);
    expect(OfferInterest.fromJson({'id': 'x'}), isNull);
  });

  test('a listing that is a paid placement is marked sponsored', () {
    expect(ProCard.fromJson({'slug': 'a', 'sponsored': true}).sponsored, isTrue);
    expect(ProCard.fromJson({'slug': 'a'}).sponsored, isFalse);
  });

  testWidgets('the screen shows labelled offers, why they are shown, and every way to save', (tester) async {
    final f = _Fake();
    final opened = <String>[];
    final asked = <String>[];
    await _pump(tester, OffersScreen(
      service: f.service(),
      openStore: (id) async { opened.add(id); return true; },
      ask: (r) async => asked.add(r),
      open: (_, __) {},
    ));
    expect(tester.takeException(), isNull);
    expect(find.text('Partner Offer'), findsNWidgets(2));
    expect(find.text('Cashback'), findsOneWidget);
    expect(find.text("Why you see this: Ravi's birthday is in 2 days."), findsOneWidget);
    expect(find.text('Never Miss a Birthday Gift'), findsOneWidget);
    expect(find.textContaining("Try saying: \"Remember that Amma's birthday"), findsOneWidget);
    expect(find.text('What We Know About You'), findsOneWidget);

    await tester.tap(find.text('A Gift for Ravi'));
    await tester.pump();
    expect(opened, ['fnp']);

    await tester.tap(find.text('Never Miss a Birthday Gift'));
    await tester.pump();
    expect(asked, ['Remember a birthday for me']);
  });

  testWidgets('turning Personalised Offers on needs a yes to the notice, recorded with its version', (tester) async {
    final f = _Fake();
    await _pump(tester, OffersScreen(service: f.service(), open: (_, __) {}));
    await tester.tap(find.byType(Switch));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Stores never receive your name.'), findsOneWidget, reason: 'the notice is shown before any yes');

    await tester.tap(find.text('Not Now'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(f.calls.where((c) => c.startsWith('PUT')), isEmpty, reason: 'saying no records nothing');

    await tester.tap(find.byType(Switch));
    await tester.pump(const Duration(milliseconds: 300));
    f.summary = _summary(personal: true);
    await tester.tap(find.text('Turn On'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(f.calls.where((c) => c.startsWith('PUT')).single, contains('noticeVersion: offers-v1'));
    expect(f.calls.where((c) => c.startsWith('PUT')).single, contains('on: true'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(f.calls.where((c) => c == 'GET /offers').length, 2, reason: 'read again after the change');
    expect(find.text('PARTNER OFFERS FOR YOU'), findsOneWidget);
  });

  testWidgets('What We Know lists each interest with its source; each can be deleted, or all', (tester) async {
    final f = _Fake();
    await _pump(tester, InterestsScreen(service: f.service(), personalOn: true, topics: const [('fashion', 'Fashion')]));
    expect(find.text('Sarees (Fashion)'), findsOneWidget);
    expect(find.text('Saved by the assistant when you asked'), findsOneWidget);
    expect(find.text('Travel and Stays'), findsOneWidget);
    expect(find.text('Added by you'), findsOneWidget);
    expect(find.text('Birthdays and Anniversaries'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(f.calls, contains('DELETE /offers/interests/1'));
    expect(find.text('Sarees (Fashion)'), findsNothing);

    await tester.tap(find.text('Delete All Interests'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Delete All'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(f.calls, contains('DELETE /offers/interests'));
    expect(find.text('No Interests Saved'), findsOneWidget);
  });

  testWidgets('with Personalised Offers off nothing can be added', (tester) async {
    final f = _Fake()..interests = [];
    await _pump(tester, InterestsScreen(service: f.service(), personalOn: false, topics: const [('fashion', 'Fashion')]));
    expect(find.text('Add an Interest'), findsNothing);
    expect(find.textContaining('Personalised Offers is off'), findsOneWidget);
  });
}
