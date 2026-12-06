// THE PHONE'S OWN VOICE (owner, 2026-12-05) — free speech for people
// without an active plan. The server says which voice a person gets
// (/ai/config models.ttsEngine = 'device'); the speech engine then asks
// this instead of the cloud speech model.
//
// The phone's text-to-speech writes each sentence to a WAV file, which is
// read back as PCM16 and played through the app's one player, exactly like
// the cloud voice. So the orb, barge-in, captions and briefings work the
// same; only the voice and the cost differ. It works offline when the
// phone has the language's voice data.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';

import '../core/log.dart';

/// Turns one sentence into PCM16 mono audio; null when it cannot.
abstract interface class DeviceSynth {
  /// [language] is BCP-47 ("en-IN"); [pitch] 1.0 is the voice as it is,
  /// lower is deeper (the Manager's).
  Future<(Uint8List, int)?> synth(String text, {required String language, double pitch = 1.0});
}

class DeviceVoice {
  DeviceVoice._();

  /// The phone's text-to-speech; tests replace it.
  static DeviceSynth instance = FlutterDeviceSynth();

  /// The Manager speaks lower than the assistant, so the two are never
  /// confused (the phone has no "male voice" choice that works everywhere).
  static const managerPitch = 0.78;

  static final _markTag = RegExp(r'<\s*[a-zA-Z][a-zA-Z \-]{0,30}?\s*>');

  /// The words alone: vocal expressions such as <sigh> are for the cloud
  /// voice and would be read out by the phone's.
  static String plain(String text) =>
      text.replaceAll(_markTag, ' ').replaceAll(RegExp(r'\s{2,}'), ' ').trim();

  /// The language to speak [text] in: the script decides for Indian
  /// scripts (a Kannada reply to an English speaker is read in Kannada);
  /// otherwise the user's preferred language.
  static String languageFor(String text, String preferred) {
    const scripts = <(int, int, String)>[
      (0x0900, 0x097F, 'hi-IN'),
      (0x0980, 0x09FF, 'bn-IN'),
      (0x0A00, 0x0A7F, 'pa-IN'),
      (0x0A80, 0x0AFF, 'gu-IN'),
      (0x0B00, 0x0B7F, 'or-IN'),
      (0x0B80, 0x0BFF, 'ta-IN'),
      (0x0C00, 0x0C7F, 'te-IN'),
      (0x0C80, 0x0CFF, 'kn-IN'),
      (0x0D00, 0x0D7F, 'ml-IN'),
    ];
    for (final r in text.runes) {
      for (final (lo, hi, tag) in scripts) {
        if (r >= lo && r <= hi) return tag;
      }
    }
    final p = preferred.trim();
    // A preferred Indian language with English words: English (India).
    if (p.isEmpty || !p.startsWith('en')) return 'en-IN';
    return p;
  }

  /// PCM16 mono and its rate from a WAV; null when it is not one, or not
  /// 16-bit PCM. Stereo is mixed down.
  static (Uint8List, int)? pcmOfWav(Uint8List bytes) {
    String id(int at) => String.fromCharCodes(bytes.sublist(at, at + 4));
    if (bytes.length < 12 || id(0) != 'RIFF' || id(8) != 'WAVE') return null;
    final data = ByteData.sublistView(bytes);
    var rate = 0, channels = 0, bits = 0, format = 0;
    var at = 12;
    while (at + 8 <= bytes.length) {
      final size = data.getUint32(at + 4, Endian.little);
      final body = at + 8;
      final name = id(at);
      if (name == 'fmt ' && body + 16 <= bytes.length) {
        format = data.getUint16(body, Endian.little);
        channels = data.getUint16(body + 2, Endian.little);
        rate = data.getUint32(body + 4, Endian.little);
        bits = data.getUint16(body + 14, Endian.little);
      } else if (name == 'data') {
        if (format != 1 || bits != 16 || rate <= 0 || channels < 1) return null;
        final end = size == 0 || body + size > bytes.length ? bytes.length : body + size;
        final pcm = Uint8List.sublistView(bytes, body, end - ((end - body) % (2 * channels)));
        if (channels == 1) return (Uint8List.fromList(pcm), rate);
        final inp = ByteData.sublistView(pcm);
        final frames = pcm.length ~/ (2 * channels);
        final out = ByteData(frames * 2);
        for (var f = 0; f < frames; f++) {
          var sum = 0;
          for (var c = 0; c < channels; c++) {
            sum += inp.getInt16((f * channels + c) * 2, Endian.little);
          }
          out.setInt16(f * 2, sum ~/ channels, Endian.little);
        }
        return (out.buffer.asUint8List(), rate);
      }
      at = body + size + (size.isOdd ? 1 : 0);
    }
    return null;
  }
}

/// [DeviceSynth] through flutter_tts: one sentence at a time (Android's
/// synthesizer refuses a second file while one is being written).
class FlutterDeviceSynth implements DeviceSynth {
  FlutterTts? _tts;
  Future<void> _queue = Future<void>.value();
  var _n = 0;
  String? _language;

  Future<FlutterTts> _ready() async {
    final t = _tts;
    if (t != null) return t;
    final made = FlutterTts();
    await made.awaitSynthCompletion(true);
    return _tts = made;
  }

  @override
  Future<(Uint8List, int)?> synth(String text, {required String language, double pitch = 1.0}) {
    final done = Completer<(Uint8List, int)?>();
    _queue = _queue.then((_) async {
      try {
        done.complete(await _one(text, language, pitch).timeout(const Duration(seconds: 12)));
      } catch (e) {
        AppLog.add('tts', 'phone voice failed: ${e.runtimeType}');
        if (!done.isCompleted) done.complete(null);
      }
    });
    return done.future;
  }

  Future<(Uint8List, int)?> _one(String text, String language, double pitch) async {
    final words = DeviceVoice.plain(text);
    if (words.isEmpty) return null;
    final tts = await _ready();
    if (_language != language) {
      final ok = await tts.isLanguageAvailable(language).catchError((_) => false);
      await tts.setLanguage(ok == true ? language : 'en-IN');
      _language = language;
    }
    await tts.setPitch(pitch);
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/phone_voice_${_n++ % 4}.wav');
    try {
      final r = await tts.synthesizeToFile(words, file.path, true);
      if (r != 1 || !await file.exists()) return null;
      return DeviceVoice.pcmOfWav(await file.readAsBytes());
    } finally {
      file.delete().ignore();
    }
  }
}
