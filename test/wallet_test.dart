// THE WALLET (2026-11-28): what the phone reads, shows and starts.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/features/premium/premium_plans.dart';
import 'package:myassistant/features/wallet/reward_popup.dart';
import 'package:myassistant/features/wallet/wallet_screen.dart';
import 'package:myassistant/features/wallet/wallet_service.dart';

Map<String, dynamic> _summary({bool canBuy = true, bool enforced = false}) => {
      'enabled': true,
      'enforced': enforced,
      'canBuy': canBuy,
      'plan': {'id': 'plus', 'name': 'Plus', 'liveVoice': true,
        'periodEnd': DateTime(2026, 12, 28).millisecondsSinceEpoch},
      'credits': {'free': 60, 'freeDaily': 100, 'monthly': 1240, 'pack': 5000, 'total': 6300},
      'prices': {'typed_turn': 20, 'standard_minute': 65, 'live_minute': 320, 'web_search': 50, 'image': 500, 'call_minute': 250},
      'plans': [
        {'id': 'free', 'name': 'Free', 'pricePaise': 0, 'credits': 0, 'freeDaily': 100, 'liveVoice': false},
        {'id': 'plus', 'name': 'Plus', 'pricePaise': 19900, 'credits': 1500, 'freeDaily': 100, 'liveVoice': true},
        {'id': 'pro', 'name': 'Pro', 'pricePaise': 49900, 'credits': 5000, 'freeDaily': 100, 'liveVoice': true},
      ],
      'packs': [
        {'id': 'pack_1000', 'credits': 1000, 'pricePaise': 9900},
        {'id': 'pack_10000', 'credits': 10000, 'pricePaise': 99900},
      ],
      'activity': [
        {'id': 3, 'at': DateTime(2026, 11, 28).millisecondsSinceEpoch, 'kind': 'spend', 'credits': -320, 'what': 'Live voice, 1 min'},
        {'id': 2, 'at': DateTime(2026, 11, 27).millisecondsSinceEpoch, 'kind': 'purchase', 'credits': 5000, 'what': '5,000 credits'},
      ],
    };

WalletService _service(Map<String, dynamic>? Function() summary,
    {Map<String, dynamic>? Function(Object body)? onBuy, List<Object>? sent}) {
  final s = WalletService();
  s.getJson = (path) async {
    expect(path, '/wallet');
    return summary();
  };
  s.send = (path, body) async {
    expect(path, '/wallet/buy');
    sent?.add(body);
    return onBuy == null ? {'url': 'https://rzp.io/i/abc', 'orderId': 1} : onBuy(body);
  };
  return s;
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1080, 6400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: child));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  test('numbers are written the Indian way', () {
    expect(WalletService.count(0), '0');
    expect(WalletService.count(1500), '1,500');
    expect(WalletService.count(123456), '1,23,456');
    expect(WalletService.count(-320), '-320');
    expect(WalletService.rupees(19900), '₹199');
    expect(WalletService.rupees(149900), '₹1,499');
    expect(WalletService.rupees(9950), '₹99.50');
  });

  test('what the server sends: off, full, and malformed', () {
    expect(WalletSummary.fromJson({'enabled': false}).enabled, isFalse);
    expect(WalletSummary.fromJson({}).enabled, isFalse, reason: 'an older server has no wallet');
    final s = WalletSummary.fromJson(_summary());
    expect([s.planId, s.free, s.monthly, s.pack, s.total], ['plus', 60, 1240, 5000, 6300]);
    expect(s.periodEnd, DateTime(2026, 12, 28));
    expect(s.prices['live_minute'], 320);
    expect(s.plans.length, 3);
    expect(s.packs.last.credits, 10000);
    final odd = WalletSummary.fromJson({
      'enabled': true, 'plan': 'x', 'credits': null, 'prices': {'typed_turn': 'twenty', 'image': 500.0},
      'plans': [null, {'name': 'no id'}, {'id': 'pro'}], 'packs': [{'id': 'p'}], 'activity': ['x', {'credits': -5}],
    });
    expect(odd.enabled, isTrue);
    expect(odd.total, 0);
    expect(odd.prices, {'image': 500});
    expect(odd.plans.single.id, 'pro');
    expect(odd.packs, isEmpty);
    expect(odd.activity.single.credits, -5);
  });

  test('starting a recharge: a page to open, the server\'s refusal, or no connection', () async {
    final sent = <Object>[];
    expect((await _service(_summary, sent: sent).buy('pack_1000')).url, 'https://rzp.io/i/abc');
    expect(sent.single, {'sku': 'pack_1000'});
    final refused = await _service(_summary,
        onBuy: (_) => {'error': 'Recharges are not available yet. Please try again later.', 'rejected': true}).buy('pro');
    expect(refused.url, isNull);
    expect(refused.message, 'Recharges are not available yet. Please try again later.');
    final offline = await _service(_summary, onBuy: (_) => null).buy('pro');
    expect(offline.message, contains('check your connection'));
    // Only an https page is ever opened.
    final bad = await _service(_summary, onBuy: (_) => {'url': 'intent://evil'}).buy('pro');
    expect(bad.url, isNull);
  });

  test('the plans screen no longer promises voice minutes per day or unlimited chat', () {
    for (final p in premiumPlans) {
      for (final line in [...p.highlights, ...p.includes]) {
        expect(line.toLowerCase().contains('per day'), isFalse, reason: line);
        expect(line.contains('Unlimited chat') || line.contains('Unlimited typed'), isFalse, reason: line);
      }
    }
  });

  testWidgets('the wallet shows the three pots, the price list, plans, packs and activity', (tester) async {
    await _pump(tester, WalletScreen(service: _service(_summary), playBuild: false));
    expect(tester.takeException(), isNull);
    expect(find.text('6,300'), findsOneWidget);
    expect(find.text('Plus plan until 28 Dec 2026'), findsOneWidget);
    expect(find.text('60'), findsOneWidget);
    expect(find.text('1,240'), findsOneWidget);
    // One thing at a time: plans first, with the reference lists folded.
    expect(find.text('Get More Credits'), findsOneWidget);
    expect(find.text('Pro'), findsOneWidget);
    expect(find.textContaining('₹499', findRichText: true), findsOneWidget);
    expect(find.text('Your Plan'), findsOneWidget);
    expect(find.text('Most Popular'), findsNothing, reason: 'the first plan is already theirs');
    expect(find.widgetWithText(FilledButton, 'Renew'), findsOneWidget);
    expect(find.text('10,000 Credits'), findsNothing, reason: 'packs are behind their tab');
    expect(find.text('320 credits'), findsNothing, reason: 'the price list is folded');
    expect(find.text('Live voice, 1 min'), findsOneWidget);
    expect(find.text('+5,000'), findsOneWidget);

    await tester.tap(find.text('Credit Packs'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('10,000 Credits'), findsOneWidget);
    expect(find.text('₹999'), findsOneWidget);
    expect(find.text('Best Value'), findsOneWidget);
    expect(find.text('Pro'), findsNothing);

    await tester.tap(find.text('What Things Cost'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('320 credits'), findsOneWidget);
  });

  testWidgets('buying opens the payment page; back in the app the wallet is read again', (tester) async {
    final sent = <Object>[];
    final opened = <String>[];
    var loads = 0;
    final service = _service(() {
      loads++;
      return _summary();
    }, sent: sent);
    await _pump(tester, WalletScreen(service: service, playBuild: false, openUrl: (u) async {
      opened.add(u);
      return true;
    }));
    expect(loads, 1);
    await tester.tap(find.text('Credit Packs'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(FilledButton, 'Buy').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(sent, [{'sku': 'pack_1000'}]);
    expect(opened, ['https://rzp.io/i/abc']);
    expect(find.textContaining('Complete the payment'), findsOneWidget);
    for (final st in const [
      AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused,
      AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(st);
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(loads, 2, reason: 'the credits arrive from the server, not from the phone');
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('no Buy on a Google Play build, nor when the server cannot sell', (tester) async {
    await _pump(tester, WalletScreen(service: _service(_summary), playBuild: true));
    expect(find.byType(FilledButton), findsNothing);
    expect(find.textContaining('through Google Play'), findsOneWidget);
    await _pump(tester, WalletScreen(key: UniqueKey(), service: _service(() => _summary(canBuy: false)), playBuild: false));
    expect(find.byType(FilledButton), findsNothing);
    expect(find.textContaining('Recharges are not available yet'), findsOneWidget);
  });

  testWidgets('the way in shows the wallet when the server has one', (tester) async {
    await _pump(tester, WalletEntry(service: _service(_summary)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(WalletScreen), findsOneWidget);
  });

  // Phone sweep on build 266 (2026-12-09): You said "Join the Pro
  // early-access list" although credits were on.
  testWidgets('You: with credits on the row is the wallet (balance, plan), and the wallet leads to cashback', (tester) async {
    final svc = _service(_summary);
    await svc.load();
    await _pump(tester, Material(child: WalletRow(service: svc)));
    expect(find.text('Credits and Plans'), findsOneWidget);
    expect(find.textContaining('early-access'), findsNothing);
    expect(find.textContaining('credits ·'), findsOneWidget);
    await tester.tap(find.text('Credits and Plans'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.byType(WalletScreen), findsOneWidget);
    expect(find.text('Cashback Wallet'), findsOneWidget);
  });

  testWidgets('You: with credits off (no wallet yet) the row is the early-access list', (tester) async {
    final svc = _service(() => {'enabled': false});
    await svc.load();
    await _pump(tester, Material(child: WalletRow(service: svc)));
    expect(find.text('MyAssistant Premium'), findsOneWidget);
    expect(find.text('Join the Pro early-access list'), findsOneWidget);
  });

  group('growth: invites, the trial, running low', () {
    Map<String, dynamic> grown({bool low = false, bool canRedeem = true, bool trial = true}) => {
          ..._summary(canBuy: false),
          'low': low,
          'invite': {'code': 'ABC2345', 'link': 'https://example.test/get', 'friendCredits': 500, 'yourCredits': 500,
            'joined': 2, 'earned': 1000, 'canRedeem': canRedeem, 'needsNumber': false},
          'trial': {'available': trial, 'days': 14, 'credits': 3000, 'plan': 'professional'},
        };
    WalletService svc(List<(String, Object)> sent, {Map<String, dynamic>? Function(String path)? answer}) {
      final s = WalletService();
      s.getJson = (_) async => grown();
      s.send = (path, body) async {
        sent.add((path, body));
        return answer == null ? {'ok': true, 'wallet': grown(canRedeem: false, trial: false)} : answer(path);
      };
      return s;
    }

    test('what the server sends is read; an older server has none of it', () {
      final s = WalletSummary.fromJson(grown(low: true));
      expect([s.low, s.invite.code, s.invite.joined, s.invite.canRedeem, s.trialDays, s.trialCredits],
          [true, 'ABC2345', 2, true, 14, 3000]);
      expect(s.invite.shareText, contains('ABC2345'));
      expect(s.invite.shareText, contains('https://example.test/get'));
      final old = WalletSummary.fromJson(_summary());
      expect([old.low, old.invite.code, old.trialDays], [false, '', 0]);
      expect(WalletInvite.fromJson({'code': 'X', 'link': 'intent://evil'}).link, '');
    });

    testWidgets('share the code, enter a friend\'s code, start the trial', (tester) async {
      final sent = <(String, Object)>[];
      final shared = <String>[];
      await _pump(tester, WalletScreen(service: svc(sent), playBuild: false, share: (t) async => shared.add(t)));
      expect(find.text('Your Code · ABC2345'), findsOneWidget);
      expect(find.text('Invite a Friend, Both Get 500'), findsOneWidget);
      expect(find.text('You Are Running Low'), findsNothing);
      await tester.tap(find.widgetWithText(FilledButton, 'Share'));
      await tester.pump();
      expect(shared.single, contains('ABC2345'));

      await tester.tap(find.text("Enter a Friend's Code"));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'xyz7890');
      await tester.tap(find.widgetWithText(FilledButton, 'Apply'));
      await tester.pumpAndSettle();
      expect(sent.single.$1, '/wallet/invite');
      expect(sent.single.$2, {'code': 'xyz7890'});
      expect(find.text("Enter a Friend's Code"), findsNothing, reason: 'a code is used once');
      await tester.pump(const Duration(seconds: 8));
    });

    testWidgets('the trial card starts the trial and goes away', (tester) async {
      final sent = <(String, Object)>[];
      await _pump(tester, WalletScreen(service: svc(sent), playBuild: false));
      expect(find.text('Try Professional Free for 14 Days'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Start Free Trial'));
      await tester.pumpAndSettle();
      expect(sent.single.$1, '/wallet/trial');
      expect(find.text('Try Professional Free for 14 Days'), findsNothing);
      await tester.pump(const Duration(seconds: 8));
    });

    test('a refused code says the server\'s words', () async {
      final s = svc([], answer: (_) => {'error': 'That invite code is not valid.', 'rejected': true});
      expect(await s.redeem('nope'), 'That invite code is not valid.');
      expect(await svc([], answer: (_) => null).redeem('x'), contains('check your connection'));
    });

    test('live voice refused for credits is said once in ten minutes', () {
      final s = WalletService();
      final said = <String>[];
      final t0 = DateTime(2026, 12, 2, 10);
      s.onRefused('You are out of credits for live voice.', show: said.add, now: t0);
      s.onRefused('You are out of credits for live voice.', show: said.add, now: t0.add(const Duration(minutes: 3)));
      s.onRefused('You are out of credits for live voice.', show: said.add, now: t0.add(const Duration(minutes: 11)));
      s.onRefused('  ', show: said.add, now: t0.add(const Duration(hours: 1)));
      expect(said.length, 2);
    });
  });

  group('gifts are celebrated once', () {
    Map<String, dynamic> withGift({bool welcomed = false, bool earned = false}) => {
          ..._summary(),
          'welcomed': welcomed, 'welcome': 500, 'paisePerCredit': 9.9,
          'streak': {'days': 3, 'bonus': earned ? 15 : 0, 'justEarned': earned, 'tomorrow': 20, 'weekAt': 7, 'weekBonus': 100},
        };

    test('welcome credits: the real number and what it is worth', () {
      final r = Reward.from(WalletSummary.fromJson(withGift(welcomed: true)))!;
      expect([r.title, r.credits], ['Welcome Gift', 500]);
      expect(r.lines.first, 'Worth ₹50, added to your wallet.');
      expect(r.lines.last, 'Plus 100 free credits every day.');
    });

    test('the coming-back gift: the day, tomorrow, and the week ahead', () {
      final r = Reward.from(WalletSummary.fromJson(withGift(earned: true)))!;
      expect([r.title, r.credits, r.badge], ['3 Days in a Row', 15, 'Day 3']);
      expect(r.lines, ['Come back tomorrow for 20 more.', '100 bonus credits in 4 days.']);
    });

    test('nothing to celebrate when the server gave nothing now, or has no wallet', () {
      expect(Reward.from(WalletSummary.fromJson(withGift())), isNull);
      expect(Reward.from(WalletSummary.off), isNull);
      expect(Reward.from(WalletSummary.fromJson(_summary())), isNull, reason: 'an older server');
    });

    testWidgets('over Home the gift pops up once, counts up, and closes', (tester) async {
      var loads = 0;
      final s = WalletService();
      s.getJson = (_) async => withGift(earned: loads++ == 0);
      await tester.pumpWidget(MaterialApp(home: RewardWatcher(service: s, child: const Scaffold(body: Text('Home')))));
      expect(find.text('3 Days in a Row'), findsNothing);
      await tester.pump(const Duration(milliseconds: 1300));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('3 Days in a Row'), findsOneWidget);
      expect(find.text('+15'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pumpAndSettle();
      expect(find.text('3 Days in a Row'), findsNothing);
      expect(find.text('Home'), findsOneWidget);
      expect(loads, 1);
    });

    testWidgets('the wallet shows the days in a row', (tester) async {
      final s = WalletService()..getJson = (_) async => withGift();
      await _pump(tester, WalletScreen(service: s, playBuild: false));
      expect(find.text('3 days in a row · 20 credits tomorrow'), findsOneWidget);
    });
  });
}
