import 'package:shared_preferences/shared_preferences.dart';

import 'telemetry.dart';

/// THE ACTIVATION FUNNEL (2026-12-03). Each step is logged to Analytics
/// once per install, as `funnel_<step>`, so the console shows where new
/// people stop: sign-in screen, phone, naming the assistant, permissions,
/// allowing calls, the contacts choice, the plans screen.
///
/// Repeating moments (opening the plans screen, tapping a plan) go through
/// [moment] and are logged every time. No personal data is ever sent: only
/// the step name and short fixed values.
class Funnel {
  Funnel._();

  static const steps = <String>{
    'signin_shown',
    'phone_shown',
    'home_reached',
    'assistant_named',
    'permissions_done',
    'calling_allowed',
    'contacts_agreed',
    'contacts_declined',
    'plans_viewed',
  };

  static String keyFor(String step) => 'funnel_logged_$step';

  /// Logs [step] the first time it happens on this install. Returns true
  /// when it was logged now.
  static Future<bool> step(String step) async {
    assert(steps.contains(step), 'unknown funnel step $step');
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(keyFor(step)) == true) return false;
      await prefs.setBool(keyFor(step), true);
      Telemetry.instance.event('funnel_$step');
      return true;
    } catch (_) {
      return false;
    }
  }

  /// A moment that counts every time (`plans_viewed`, `plan_tapped`).
  static void moment(String name, [Map<String, Object> params = const {}]) {
    Telemetry.instance.event(name, params);
  }
}
