// Every store link through our affiliate tracking (2026-12-08): a tracked
// link opens outside the app, never in the store's app by package.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:myassistant/features/home/partner_app.dart';
import 'package:myassistant/features/shopping/shop_handoff.dart';

class _Ports implements ShopPorts {
  final inApp = <(String, String)>[];
  final browser = <String>[];

  @override
  Future<bool> openInApp(String url, String pkg) async {
    inApp.add((url, pkg));
    return true;
  }

  @override
  Future<bool> openInBrowser(String url) async {
    browser.add(url);
    return true;
  }

  @override
  Future<void> showProgress(ShopProgress p) async {}

  @override
  Future<void> clearProgress() async {}

  @override
  Future<bool> progressShown() async => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  group('POST /shopping/track replies', () {
    test('a tracked https link is used', () {
      expect(trackedUrlOf({'url': 'https://linksredirect.com/?cid=1&url=x', 'tracked': true}),
          'https://linksredirect.com/?cid=1&url=x');
    });

    test('an untracked, missing or unsafe reply is not', () {
      expect(trackedUrlOf(null), isNull);
      expect(trackedUrlOf({'url': 'https://www.myntra.com/', 'tracked': false}), isNull);
      expect(trackedUrlOf({'url': 'https://www.myntra.com/'}), isNull);
      expect(trackedUrlOf({'url': 'http://www.myntra.com/', 'tracked': true}), isNull);
      expect(trackedUrlOf({'url': 42, 'tracked': true}), isNull);
    });
  });

  group('openIfTracked', () {
    final asked = <String>[];
    final opened = <String>[];
    Map<String, dynamic>? reply;

    setUp(() {
      asked.clear();
      opened.clear();
      reply = null;
      trackLookup = (url) async {
        asked.add(url);
        return reply;
      };
      trackedOpener = (url) async {
        opened.add(url);
        return true;
      };
    });

    test('a store we earn on opens its tracked link', () async {
      reply = {'url': 'https://linksredirect.com/?url=flipkart', 'tracked': true};
      expect(await openIfTracked('https://www.flipkart.com/search?q=boat'), isTrue);
      expect(asked, ['https://www.flipkart.com/search?q=boat']);
      expect(opened, ['https://linksredirect.com/?url=flipkart']);
    });

    test('an untracked store, or no server, leaves the link to the caller', () async {
      reply = {'url': 'https://blinkit.com/s/?q=milk', 'tracked': false};
      expect(await openIfTracked('https://blinkit.com/s/?q=milk'), isFalse);
      reply = null;
      expect(await openIfTracked('https://www.flipkart.com/'), isFalse);
      expect(opened, isEmpty);
    });

    test('only https links are asked about', () async {
      expect(await openIfTracked('intent://x#Intent;end'), isFalse);
      expect(await openIfTracked('http://www.flipkart.com/'), isFalse);
      expect(asked, isEmpty);
    });
  });

  group('the shopping hand-off', () {
    test('a group the server tracked (pkg null) opens in the browser, the others in their app', () async {
      final h = ShopHandoff.fromJson({
        'type': 'shop_handoff',
        'groups': [
          {
            'app': 'myntra',
            'label': 'Myntra',
            'pkg': null,
            'items': [
              {'id': 3, 'name': 'Kurti', 'url': 'https://linksredirect.com/?url=myntra'},
            ],
          },
          {
            'app': 'blinkit',
            'label': 'Blinkit',
            'pkg': 'com.grofers.customerapp',
            'items': [
              {'id': 2, 'name': 'Curd', 'url': 'https://blinkit.com/s/?q=curd'},
            ],
          },
        ],
      })!;
      expect(h.groups.first.pkg, '');

      final ports = _Ports();
      ShopHandoffRunner.ports = ports;
      final r = await ShopHandoffRunner.instance.start(h);
      expect(r.opened, isTrue);
      expect(r.inApp, isFalse);
      expect(ports.inApp, isEmpty);
      expect(ports.browser, ['https://linksredirect.com/?url=myntra']);
    });
  });
}
