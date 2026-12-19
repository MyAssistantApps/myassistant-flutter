import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// HD VOICE (owner, 2026-12-16): a switch on the You page. Off, the
/// assistant's replies are spoken by the phone's own voice — free. On, they
/// are spoken by OpenAI's voice, which uses more credits. Remembered on
/// this phone.
///
/// ON BY DEFAULT WHERE THE PLAN INCLUDES IT (owner, 2026-12-18): until the
/// person flips the switch, it reads On. Every use pairs it with the plan
/// (AiConfig.hdVoiceAllowed), so on the free plan it is still Off.
class HdVoice {
  HdVoice._();

  static const _key = 'hd_voice_v1';
  static final ValueNotifier<bool> notifier = ValueNotifier<bool>(true);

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
      notifier.value = p.getBool(_key) ?? true;
    } catch (_) {/* the default (on, where the plan allows) stays */}
  }

  static Future<void> set(bool value) async {
    notifier.value = value;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_key, value);
    } catch (_) {/* on for this run; not remembered */}
  }
}
