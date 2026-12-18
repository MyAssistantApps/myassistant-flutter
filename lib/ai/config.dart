// AI CONFIG — GET /ai/config, what the brain needs to choose and call
// models: model names, voice and tone, the routing vocabularies and the
// tool-round limit.
//
// Cached. A copy younger than 30 minutes is used as it is; an older one is
// still used while a fresh one is fetched in the background; the store is
// refreshed on every sign-in (main.dart) and emptied on sign-out. When
// the server cannot be reached and nothing was ever fetched, the last good
// copy saved on the phone applies, and only without one the SAFE DEFAULTS.
import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/log.dart';
import 'hd_voice.dart';
import '../services/api_service.dart';

List<String> _strings(Object? v) => v is List
    ? [
        for (final e in v)
          if (e is String && e.trim().isNotEmpty) e.trim()
      ]
    : const [];

String _str(Object? v, String fallback) => v is String && v.trim().isNotEmpty ? v.trim() : fallback;

int _int(Object? v, int fallback) => v is num && v.isFinite && v > 0 ? v.toInt() : fallback;

class AiModels {
  const AiModels({
    this.cloud = 'gpt-5.4-nano',
    this.cloudFast = 'gpt-4.1-mini',
    this.cloudFallback = 'gpt-4.1-mini',
    this.tts = 'gpt-4o-mini-tts',
    this.ttsVoice = 'marin',
    this.ttsStyle = 'warm, friendly and natural',
    this.ttsLanguage = 'en-IN',
  });

  final String cloud;
  final String cloudFast;

  /// Answers when [cloud] fails or has not started in time.
  final String cloudFallback;

  final String tts;
  final String ttsVoice;

  /// The delivery a spoken reply gets when its model gave no tone.
  final String ttsStyle;

  /// BCP-47, from the user's preferred language ("en-IN", "ml-IN", "hi-IN").
  final String ttsLanguage;

  /// The same models with another voice (a voice preview).
  AiModels copyWith({String? ttsVoice}) => AiModels(
        cloud: cloud,
        cloudFast: cloudFast,
        cloudFallback: cloudFallback,
        tts: tts,
        ttsVoice: ttsVoice ?? this.ttsVoice,
        ttsStyle: ttsStyle,
        ttsLanguage: ttsLanguage,
      );

  factory AiModels.fromJson(Object? j) {
    const d = AiModels();
    if (j is! Map) return d;
    return AiModels(
      cloud: _str(j['cloud'], d.cloud),
      cloudFast: _str(j['cloudFast'], d.cloudFast),
      cloudFallback: _str(j['cloudFallback'], d.cloudFallback),
      tts: _str(j['tts'], d.tts),
      ttsVoice: _str(j['ttsVoice'], d.ttsVoice),
      ttsStyle: _str(j['ttsStyle'], d.ttsStyle),
      ttsLanguage: _str(j['ttsLanguage'], d.ttsLanguage),
    );
  }
}

class AiRouting {
  const AiRouting({
    this.toolWords = defaultToolWords,
    this.shortcutNames = const [],
  });

  /// Tool or personal-data words: a turn with one goes to the cloud (tools).
  final List<String> toolWords;

  /// This user's shortcut names: said whole, they run with no model.
  final List<String> shortcutNames;

  /// Used until the server's list arrives (the design's own lists), so a
  /// phone that never reached /ai/config still routes sensibly.
  static const defaultToolWords = [
    'remind',
    'reminder',
    'call',
    'message',
    'send',
    'email',
    'mail',
    'book',
    'order',
    'open',
    'play',
    'set',
    'alarm',
    'timer',
    'schedule',
    'calendar',
    'meeting',
    'note',
    'remember',
    'forget',
    'pay',
    'navigate',
    'directions',
    'weather',
    'news',
    'near me',
    'my',
  ];
  factory AiRouting.fromJson(Object? j) {
    if (j is! Map) return const AiRouting();
    final tool = _strings(j['toolWords']);
    return AiRouting(
      toolWords: tool.isEmpty ? defaultToolWords : tool,
      shortcutNames: _strings(j['shortcutNames']),
    );
  }
}

class AiLimits {
  const AiLimits({this.maxToolRounds = 6});

  final int maxToolRounds;

  factory AiLimits.fromJson(Object? j) =>
      AiLimits(maxToolRounds: j is Map ? _int(j['maxToolRounds'], 6) : 6);
}

/// THE FAST VOICE: OpenAI Realtime through our server — GET /ai/config
/// `live`. It answers far faster than the recogniser -> model -> TTS
/// cascade, which stays as the fallback and the typed path. Every field
/// has the app's own default, so a server that does not send `live` yet
/// still gets the fast voice.
class AiLive {
  const AiLive({
    this.on = true,
    this.model = 'gpt-realtime-2.1',
    this.voice = 'marin',
    this.silenceMs = 800,
    this.prefixMs = 100,
    this.startSensitivity = 'low',
    this.endSensitivity = 'high',
    this.idleCloseSec = 900,
    this.maxSessionSec,
    this.affectiveDialog = false,
    this.vadHangoverMs = 700,
    this.fragmentGuard = true,
    this.voices = defaultVoices,
  });

  /// Off: every voice turn is the cascade's.
  final bool on;
  final String model;

  /// Her Live voice (one of the server's realtime voices).
  final String voice;

  /// Silence that ends the owner's turn (Live's own detector).
  final int silenceMs;

  /// Audio kept before the detected start of speech.
  final int prefixMs;

  /// 'high' | 'low'.
  final String startSensitivity;
  final String endSensitivity;

  /// A session nobody uses is closed after this long. Three minutes: a
  /// session warmed as the app came to the front (prewarmVoice) is still
  /// there when the orb is tapped after a look around the app.
  final int idleCloseSec;

  /// THE SESSION CAP (served 2026-12-17, AI_LIVE_SESSION_MAX_SEC): after
  /// this many seconds of conversation the fast voice ends and the classic
  /// voice carries on. 0 = no cap; null = the server did not say (an older
  /// server), which keeps the old behaviour unless the Live key's own
  /// answer carries a cap ([SessionCapped]).
  final int? maxSessionSec;

  /// Her tone follows the feeling in their voice and in her words (Live's
  /// affective dialog; the client, 2026-09-30: "more emotion"). Served;
  /// off by default, the feeling comes from the instruction instead.
  final bool affectiveDialog;

  /// This phone's own end-of-speech hangover (ms) — how long a pause may
  /// be before the TV gate feeds Live silence. 700 since 2026-10-01 (500
  /// cut the client's think-pauses); served, so it can go back without a
  /// release.
  final int vadHangoverMs;

  /// Half a sentence Live did not answer is never handed to the cascade
  /// (2026-10-01). Served, so it can be turned off without a release.
  final bool fragmentGuard;

  /// The voices the picker offers for Live.
  final List<String> voices;

  // A single feminine fallback voice when a server config is unavailable:
  // the server's own default.
  static const defaultVoices = ['marin'];

  static String _sensitivity(Object? v, String fallback) {
    final s = v is String ? v.trim().toLowerCase() : '';
    return s == 'high' || s == 'low' ? s : fallback;
  }

  factory AiLive.fromJson(Object? j) {
    const d = AiLive();
    if (j is! Map) return d;
    final voices = _strings(j['voices']);
    return AiLive(
      on: j['on'] is bool ? j['on'] as bool : d.on,
      model: _str(j['model'], d.model),
      voice: _str(j['voice'], d.voice),
      silenceMs: _int(j['silenceMs'], d.silenceMs),
      prefixMs: _int(j['prefixMs'], d.prefixMs),
      startSensitivity: _sensitivity(j['startSensitivity'], d.startSensitivity),
      endSensitivity: _sensitivity(j['endSensitivity'], d.endSensitivity),
      idleCloseSec: _int(j['idleCloseSec'], d.idleCloseSec),
      maxSessionSec: j['maxSessionSec'] is num && (j['maxSessionSec'] as num) >= 0
          ? (j['maxSessionSec'] as num).round()
          : null,
      affectiveDialog:
          j['affectiveDialog'] is bool ? j['affectiveDialog'] as bool : d.affectiveDialog,
      vadHangoverMs: _int(j['vadHangoverMs'], d.vadHangoverMs),
      fragmentGuard: j['fragmentGuard'] is bool ? j['fragmentGuard'] as bool : d.fragmentGuard,
      voices: voices.isEmpty ? defaultVoices : voices,
    );
  }
}

/// HOW THE CLASSIC VOICE HEARS (served, 2026-10-01). 'device' is the
/// phone's own recogniser: live captions, one locale, "Kannada" heard as
/// "Canada". 'record' records the turn and has the server transcribe it in
/// the language spoken — and the recording is sent for review, so every turn
/// can be heard in the admin panel.
class AiListen {
  const AiListen({this.cloudStt = 'device'});
  final String cloudStt;
  bool get record => cloudStt == 'record';

  factory AiListen.fromJson(Object? j) {
    if (j is! Map) return const AiListen();
    return AiListen(cloudStt: j['cloudStt'] == 'record' ? 'record' : 'device');
  }
}

class AiConfig {
  const AiConfig({
    this.models = const AiModels(),
    this.routing = const AiRouting(),
    this.limits = const AiLimits(),
    this.live = const AiLive(),
    this.listen = const AiListen(),
    this.speak = 'cloud',
    this.voiceTier = '',
    this.fromServer = false,
  });

  /// Who speaks the classic voice's replies (served, 2026-12-15): 'phone' —
  /// the phone's own voice, free (the saver tier); 'cloud' — the server's
  /// speech model. An older server says nothing: 'cloud'.
  final String speak;

  /// 'premium' | 'saver' (served, the server's premiumVoiceFor); '' from an
  /// older server.
  final String voiceTier;

  /// HD Voice can be had on this account: not on the saver tier (the
  /// server answers its cloud speech with a 402 since 2026-12-17). An older
  /// server that does not say keeps the switch as it was.
  bool get hdVoiceAllowed => voiceTier != 'saver';

  /// The phone speaks unless the owner turned on HD Voice (You page) and
  /// the plan includes it; and always, for a while, after the server
  /// refused cloud speech (402) — quietly, with no error shown.
  bool get phoneSpeaks =>
      (speak == 'phone' && !(HdVoice.on && hdVoiceAllowed)) || HdVoice.refusedRecently;

  final AiModels models;
  final AiRouting routing;
  final AiLimits limits;

  /// The fast voice (OpenAI Realtime).
  final AiLive live;

  /// How the classic voice hears.
  final AiListen listen;

  /// False for the safe defaults (the server was never reached).
  final bool fromServer;

  static const AiConfig defaults = AiConfig();

  /// The same config with another voice for the cascade (a voice preview).
  AiConfig withVoice(String voice) => AiConfig(
        models: models.copyWith(ttsVoice: voice),
        routing: routing,
        limits: limits,
        live: live,
        listen: listen,
        speak: speak,
        voiceTier: voiceTier,
        fromServer: fromServer,
      );

  factory AiConfig.fromJson(Map<String, dynamic> j) => AiConfig(
        models: AiModels.fromJson(j['models']),
        routing: AiRouting.fromJson(j['routing']),
        limits: AiLimits.fromJson(j['limits']),
        live: AiLive.fromJson(j['live']),
        listen: AiListen.fromJson(j['listen']),
        speak: j['speak'] == 'phone' ? 'phone' : 'cloud',
        voiceTier: j['voiceTier'] == 'premium' || j['voiceTier'] == 'saver' ? j['voiceTier'] as String : '',
        fromServer: true,
      );
}

/// The cached /ai/config. One per app ([instance]); tests make their own.
class AiConfigStore {
  AiConfigStore({
    Future<Map<String, dynamic>?> Function()? fetch,
    DateTime Function()? now,
    Future<String?> Function()? readSaved,
    Future<void> Function(String? json)? writeSaved,
    this.maxAge = const Duration(minutes: 30),
    this.retryAfter = const Duration(seconds: 15),
  })  : _fetch = fetch ?? _defaultFetch,
        _now = now ?? DateTime.now,
        _readSaved = readSaved ?? (fetch == null ? _defaultRead : _noRead),
        _writeSaved = writeSaved ?? (fetch == null ? _defaultWrite : _noWrite);

  static final AiConfigStore instance = AiConfigStore();

  static Future<Map<String, dynamic>?> _defaultFetch() =>
      ApiService.getJson('/ai/config', timeout: const Duration(seconds: 5));

  // THE LAST GOOD CONFIG, KEPT ON THE PHONE (2026-10-06). A slow server at
  // launch (one /ai/config timeout) used to put the app on the built-in
  // defaults. Now the saved copy is used until the server answers again.
  static const _savedKey = 'ai_config_last_good';
  static Future<String?> _defaultRead() async {
    try {
      return (await SharedPreferences.getInstance()).getString(_savedKey);
    } catch (_) {
      return null;
    }
  }

  static Future<void> _defaultWrite(String? json) async {
    try {
      final p = await SharedPreferences.getInstance();
      json == null ? await p.remove(_savedKey) : await p.setString(_savedKey, json);
    } catch (_) {}
  }

  static Future<String?> _noRead() async => null;
  static Future<void> _noWrite(String? _) async {}

  final Future<Map<String, dynamic>?> Function() _fetch;
  final DateTime Function() _now;
  final Future<String?> Function() _readSaved;
  final Future<void> Function(String? json) _writeSaved;
  bool _triedSaved = false;

  /// How long a fetched copy is used as it is.
  final Duration maxAge;

  /// After a failed fetch, how long before trying again (so an offline
  /// phone does not wait on the network every turn).
  final Duration retryAfter;

  AiConfig? _config;
  DateTime? _fetchedAt;
  DateTime? _failedAt;
  Future<AiConfig>? _inFlight;

  /// The best config right now: the last one fetched, else the defaults.
  AiConfig get current => _config ?? AiConfig.defaults;

  DateTime? get fetchedAt => _fetchedAt;

  bool get isFresh => _fetchedAt != null && _now().difference(_fetchedAt!) < maxAge;

  bool get _mayRetry => _failedAt == null || _now().difference(_failedAt!) >= retryAfter;

  /// For a turn: never waits when any copy is held (a stale one is
  /// refreshed in the background); waits for the first fetch otherwise.
  Future<AiConfig> get() async {
    if (isFresh) return current;
    if (_config != null) {
      if (_mayRetry) unawaited(refresh());
      return current;
    }
    if (!_mayRetry) {
      await _restoreSaved();
      return current;
    }
    return refresh();
  }

  /// Fetch now (sign-in, or a stale copy). One request at a time; a failure
  /// keeps whatever was held.
  Future<AiConfig> refresh() {
    final running = _inFlight;
    if (running != null) return running;
    final next = _load();
    _inFlight = next;
    next.whenComplete(() {
      if (identical(_inFlight, next)) _inFlight = null;
    });
    return next;
  }

  Future<AiConfig> _load() async {
    try {
      final j = await _fetch();
      if (j != null) {
        _config = AiConfig.fromJson(j);
        _fetchedAt = _now();
        _failedAt = null;
        unawaited(_writeSaved(jsonEncode(j)).catchError((Object _) {}));
        return current;
      }
    } catch (_) {}
    _failedAt = _now();
    await _restoreSaved();
    return current;
  }

  /// The server did not answer and nothing is held: the copy saved on the
  /// phone, once (still stale, so it is refreshed again soon).
  Future<void> _restoreSaved() async {
    if (_config != null || _triedSaved) return;
    _triedSaved = true;
    try {
      final raw = await _readSaved();
      if (raw == null || raw.isEmpty) return;
      final j = jsonDecode(raw);
      if (j is Map<String, dynamic>) {
        _config = AiConfig.fromJson(j);
        AppLog.add('ai', 'config: server unreachable, using the saved copy');
      }
    } catch (_) {}
  }

  /// Sign-out: the next account must not inherit this one's shortcuts.
  void clear() {
    _config = null;
    _fetchedAt = null;
    _failedAt = null;
    _triedSaved = false;
    unawaited(_writeSaved(null).catchError((Object _) {}));
  }
}
