import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/services/funnel.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a funnel step is logged once per install', () async {
    expect(await Funnel.step('home_reached'), isTrue);
    expect(await Funnel.step('home_reached'), isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(Funnel.keyFor('home_reached')), isTrue);
  });

  test('steps are independent', () async {
    expect(await Funnel.step('signin_shown'), isTrue);
    expect(await Funnel.step('phone_shown'), isTrue);
  });

  test('event names fit Analytics (40 characters, letters and underscores)', () {
    for (final s in Funnel.steps) {
      final name = 'funnel_$s';
      expect(name.length, lessThanOrEqualTo(40));
      expect(RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(name), isTrue, reason: name);
    }
  });
}
