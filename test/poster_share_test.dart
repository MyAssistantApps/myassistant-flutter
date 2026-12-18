// ONE TAP TO WHATSAPP + REFERRALS (growth, 2026-12). No phone, no network:
// the native bridge, the URL launcher and the share sheet are fakes.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/features/pricecompare/price_models.dart';
import 'package:myassistant/features/share/poster_share.dart';
import 'package:myassistant/features/share/savings_share_button.dart';
import 'package:myassistant/features/wallet/wallet_service.dart';

class _Fake {
  _Fake({this.native = 'ok', this.launches = true});
  String? native;
  bool launches;
  final calls = <String>[];
  Map<String, Object?>? args;

  PosterShare build() => PosterShare()
    ..invokeShareImage = (a) async {
      args = a;
      calls.add('native');
      if (native == 'throw') throw MissingPluginException();
      return native;
    }
    ..launch = (uri) async {
      calls.add('launch:${uri.scheme}');
      return launches;
    }
    ..shareSheet = (text, path) async => calls.add('sheet:${path ?? '-'}');
}

PriceResult _result() => const PriceResult(
      category: PriceCategory.shopping,
      query: 'earbuds',
      product: 'Boat Airdopes 141',
      offers: [
        PriceOffer(store: 'Flipkart', price: 1099),
        PriceOffer(store: 'Amazon', price: 1499),
      ],
    );

void main() {
  group('PosterShare', () {
    test('the bridge reasons are read', () {
      expect(PosterShare.parse('ok'), PosterShareResult.ok);
      expect(PosterShare.parse('not_installed'), PosterShareResult.notInstalled);
      expect(PosterShare.parse('no_file'), PosterShareResult.noFile);
      expect(PosterShare.parse('failed'), PosterShareResult.failed);
      expect(PosterShare.parse(null), PosterShareResult.failed);
    });

    test('a poster goes straight to WhatsApp with its caption', () async {
      final f = _Fake();
      final out = await f.build().toWhatsApp(text: 'hi', poster: () async => '/c/posters/a.png');
      expect(out, WhatsAppShareOutcome.poster);
      expect(f.args, {'path': '/c/posters/a.png', 'mime': 'image/png', 'pkg': 'com.whatsapp', 'text': 'hi'});
      expect(f.calls, ['native']);
    });

    test('no WhatsApp: the normal share sheet, with the poster', () async {
      final f = _Fake(native: 'not_installed');
      final out = await f.build().toWhatsApp(text: 'hi', poster: () async => '/p.png');
      expect(out, WhatsAppShareOutcome.sheet);
      expect(f.calls, ['native', 'sheet:/p.png']);
    });

    test('not Android (no plugin) counts as not installed', () async {
      final f = _Fake(native: 'throw');
      expect(await f.build().shareImageTo('/p.png'), PosterShareResult.notInstalled);
    });

    test('no poster: WhatsApp with the text; failing that, the sheet', () async {
      final f = _Fake();
      expect(await f.build().toWhatsApp(text: 'hi', poster: () async => throw 'x'), WhatsAppShareOutcome.text);
      expect(f.calls, ['launch:whatsapp']);
      final g = _Fake(launches: false);
      expect(await g.build().toWhatsApp(text: 'hi'), WhatsAppShareOutcome.sheet);
      expect(g.calls, ['launch:whatsapp', 'sheet:-']);
    });

    test('a broken poster file falls back to the text route', () async {
      final f = _Fake(native: 'no_file');
      expect(await f.build().toWhatsApp(text: 'hi', poster: () async => '/gone.png'), WhatsAppShareOutcome.text);
      expect(f.calls, ['native', 'launch:whatsapp']);
    });

    testWidgets('the button shares the current text in one tap', (tester) async {
      final f = _Fake(launches: true);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: WhatsAppShareButton(text: () => 'Join me', share: f.build()))));
      await tester.tap(find.text('WhatsApp'));
      await tester.pumpAndSettle();
      expect(f.calls, ['launch:whatsapp']);
    });

    test('a poster is painted as a PNG', () async {
      final bytes = await SharePoster.render(headline: 'I saved', big: '₹400', sub: 'on Flipkart', footer: 'AIRA');
      expect(bytes, isNotNull);
      expect(bytes!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    });
  });

  group('referrals', () {
    test('the invite says AIRA and the link carries the code', () {
      const i = WalletInvite(code: 'ABC2345', link: 'https://example.test/get', friendCredits: 500);
      expect(i.shareText, startsWith('Join me on AIRA'));
      expect(i.shareText, isNot(contains('MyAssistant')));
      expect(i.linkWithCode, 'https://example.test/get?ref=ABC2345');
      const play = WalletInvite(code: 'ABC2345', link: 'https://play.google.com/store/apps/details?id=x.y');
      expect(play.linkWithCode, contains('id=x.y'));
      expect(play.linkWithCode, contains('referrer=ref%3DABC2345'));
      expect(const WalletInvite(code: 'ABC2345').linkWithCode, '');
    });

    test('a shared invite gives its code back, never one\'s own', () {
      const i = WalletInvite(code: 'ABC2345', link: 'https://example.test/get', friendCredits: 500);
      expect(InviteCode.find(i.shareText), 'ABC2345');
      expect(InviteCode.find('https://play.google.com/store/apps/details?id=x&referrer=ref%3DQWE7894'), 'QWE7894');
      expect(InviteCode.find('use invite code qwe7894 please'), 'QWE7894');
      expect(InviteCode.find(i.shareText, own: 'abc2345'), isNull);
      expect(InviteCode.find('hello there'), isNull);
      expect(InviteCode.find(null), isNull);
    });
  });

  group('savings share', () {
    test('the caption says the saving, the stores, AIRA and the invite', () {
      const inv = WalletInvite(code: 'ABC2345', link: 'https://example.test/get');
      final t = SavingsShareButton.textFor(_result(), invite: inv);
      expect(t, contains('I saved ₹400 on Boat Airdopes 141'));
      expect(t, contains('₹1,099 on Flipkart instead of ₹1,499 on Amazon'));
      expect(t, contains('AIRA'));
      expect(t, contains('https://example.test/get?ref=ABC2345'));
    });

    testWidgets('no saving, no button', (tester) async {
      const one = PriceResult(
          category: PriceCategory.shopping, query: 'x', product: 'X', offers: [PriceOffer(store: 'A', price: 9)]);
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SavingsShareButton(result: one))));
      expect(find.byType(WhatsAppShareButton), findsNothing);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: SavingsShareButton(result: _result()))));
      expect(find.text('Share Saving on WhatsApp'), findsOneWidget);
    });
  });
}
