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
