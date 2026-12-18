import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// HD VOICE (owner, 2026-12-16): a switch on the You page. Off (the default),
/// the assistant's replies are spoken by the phone's own voice — free. On,
/// they are spoken by OpenAI's voice, as before the saver voice, which uses
/// more credits. Remembered on this phone.
class HdVoice {
  HdVoice._();

  static const _key = 'hd_voice_v1';
  static final ValueNotifier<bool> notifier = ValueNotifier<bool>(false);

  /// True when replies should be spoken by OpenAI's voice.
  static bool get on => notifier.value;

  /// HD VOICE IS A PAID-PLAN FEATURE (server, 2026-12-17): cloud speech
  /// for someone not entitled is refused with a 402. The phone's own voice
  /// then says the sentence, with no error shown, and every sentence after
  /// it for [refusalHolds] — the server is not asked again meanwhile.
  static final ValueNotifier<DateTime?> refusedAt = ValueNotifier<DateTime?>(null);
  static const refusalHolds = Duration(minutes: 30);

  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  static void noteRefused() => refusedAt.value = clock();

  /// Cloud speech was refused (402) a short while ago.
  static bool get refusedRecently {
    final at = refusedAt.value;
    return at != null && clock().difference(at) < refusalHolds;
  }

  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      notifier.value = p.getBool(_key) ?? false;
    } catch (_) {/* the default (off) stays */}
  }

  static Future<void> set(bool value) async {
    notifier.value = value;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_key, value);
    } catch (_) {/* on for this run; not remembered */}
  }
}
