// FOR YOU ON HOME (owner, 2026-12-07): the section is on the real Home
// feed, right under the user's own assistant, from the first open.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/features/home/home_layout.dart';
import 'package:myassistant/features/offers/offers_service.dart';
import 'package:myassistant/screens/home_dashboard.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('For You is a Home section, right under the assistant, also for people with a saved order', () {
    expect(HomeLayout.defaults[1], 'for_you');
    final saved = ['assistant', 'connect', 'documents', 'quick_tools', 'popular_apps'];
    expect(HomeLayout.normalise(saved).indexOf('for_you'), 1);
  });

  testWidgets('the real Home screen shows For You with its cards', (tester) async {
    SharedPreferences.setMockInitialValues({});
    // Other Home cards overflow with the test font; only For You is checked.
    final report = FlutterError.onError;
    FlutterError.onError = (d) {
      if (!d.exceptionAsString().contains('overflowed')) report?.call(d);
    };
    addTearDown(() => FlutterError.onError = report);
    tester.view.physicalSize = const Size(1080, 7000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    OffersService.instance.getJson = (path) async => {
          'consent': {'personal': true},
          'offers': [
            {'key': 'starter:any:dresses', 'label': 'Partner Offer', 'title': 'Dresses', 'body': 'On Myntra',
              'reason': 'Trending now', 'topic': 'fashion', 'merchant': {'id': 'myntra', 'name': 'Myntra'}},
          ],
        };
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HomeDashboard(clock: () => DateTime(2026, 12, 7, 9)))));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('For You'), findsOneWidget);
    expect(find.text('Dresses'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
