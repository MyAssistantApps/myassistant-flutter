import 'package:flutter_tts/flutter_tts.dart';

import '../core/log.dart';

/// THE PHONE'S OWN VOICE (2026-12-15): the last resort when the server
/// cannot make speech (OpenAI out of credits, the stand-in over its free
/// limit, no connection). A sentence that brought no audio is said by the
/// phone's built-in text-to-speech instead of being skipped, so the
/// assistant is never silent. Free, and works offline.
class PhoneVoice {
  PhoneVoice._();
  static final PhoneVoice instance = PhoneVoice._();

  /// Replaced in tests (no plugin there); null turns the fallback off.
  static Future<void> Function(String text)? say = instance._say;

  /// Stops whatever the phone is saying (the user interrupted).
  static Future<void> Function() stop = instance._stop;

  FlutterTts? _tts;
  String _locale = '';

  /// The phone's language for [text], from its script.
  static String localeFor(String text) {
    for (final r in text.runes) {
      if (r >= 0x0900 && r <= 0x097F) return 'hi-IN';
      if (r >= 0x0C80 && r <= 0x0CFF) return 'kn-IN';
      if (r >= 0x0B80 && r <= 0x0BFF) return 'ta-IN';
      if (r >= 0x0C00 && r <= 0x0C7F) return 'te-IN';
      if (r >= 0x0D00 && r <= 0x0D7F) return 'ml-IN';
    }
    return 'en-IN';
  }

  /// Vocal marks like <sigh> are for the speech model, not to be read out.
  static String clean(String text) =>
      text.replaceAll(RegExp(r'<[^>]{0,40}>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

  Future<void> _say(String text) async {
    final words = clean(text);
    if (words.isEmpty) return;
    try {
      final tts = _tts ??= FlutterTts();
      await tts.awaitSpeakCompletion(true);
      final locale = localeFor(words);
      if (locale != _locale) {
        final ok = await tts.isLanguageAvailable(locale);
        await tts.setLanguage(ok == true ? locale : 'en-IN');
        _locale = locale;
      }
      await tts.speak(words);
    } catch (e) {
      AppLog.add('tts', 'phone voice failed: ${e.runtimeType}');
    }
  }

  Future<void> _stop() async {
    try {
      await _tts?.stop();
    } catch (_) {}
  }
}
