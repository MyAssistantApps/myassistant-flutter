// THE FAST VOICE AFTER HER REPLY IS STOPPED (2026-12-08, the client and
// other users: "it works at first; after closing and reopening, its output
// breaks"). Two faults, both set off the first time a reply is stopped
// before its end (leaving the app, the Interrupt button, talking over her,
// ending the conversation):
//
//  1. The unplayed rest of that reply stayed in the echo reference under
//     times still to come, which hid every later reply from the "is that
//     her own voice?" check. On a phone whose speaker leaks into its
//     microphone she then heard herself, cut herself off and answered her
//     own echo, again and again.
//  2. A reply cancelled while the model was still making it left the engine
//     dropping audio, so the whole of the NEXT reply was silent.
//
// The real engine (LiveVoice) and the real OpenAI session run here against
// a scripted socket, a silent speaker and a clock the test moves.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:firebase_ai/firebase_ai.dart' show GenerateContentResponse;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:myassistant/ai/brain.dart';
import 'package:myassistant/ai/cloud.dart';
import 'package:myassistant/ai/live_voice.dart';
import 'package:myassistant/ai/model_port.dart';
import 'package:myassistant/ai/openai_live.dart';
import 'package:myassistant/ai/tool_server.dart';
import 'package:myassistant/services/audio/echo_reference.dart';
import 'package:myassistant/services/audio/mic_stream.dart';
import 'package:myassistant/services/audio/pcm_player.dart';

class _NoModel implements ModelPort {
  @override
  Stream<GenerateContentResponse> stream(ModelRequest request) => const Stream.empty();
  @override
  Future<GenerateContentResponse> generate(ModelRequest request) => throw UnimplementedError();
  @override
  Future<void> warmUp() async {}
}

/// A microphone that is never opened: the test feeds the frames itself.
class _NoMic extends MicStream {
  @override
  Future<bool> start(void Function(Uint8List pcm, double? level) onFrame,
          {int? bufferBytes, void Function(String why)? onLost}) async =>
      true;
  @override
  Future<void> stop() async {}
}

/// Her voice as the model sends it: 24 kHz PCM16, [ms] long, in phrases of
/// 900 ms with a 150 ms breath between them (speech has gaps; a fan has none).
///
/// [pauseFromMs]..[pauseToMs]: she says nothing there (a long pause before
/// she carries on).
Uint8List _herPcm(int ms, {int pauseFromMs = 0, int pauseToMs = 0}) {
  final n = 24 * ms;
  final out = ByteData(n * 2);
  for (var i = 0; i < n; i++) {
    final atMs = i ~/ 24;
    final voiced = atMs % 1050 < 900 && !(atMs >= pauseFromMs && atMs < pauseToMs);
    out.setInt16(i * 2, voiced ? (i.isEven ? 6000 : -6000) : 0, Endian.little);
  }
  return out.buffer.asUint8List();
}

bool _herVoicedAt(int msIntoReply) => msIntoReply % 1050 < 900;

/// One conversation on a scripted socket.
class _Call {
  _Call(this.fa, {Map<String, Object?> live = const {'on': true}, Map<String, Object?> key = const {}}) {
    player = PcmPlayer(output: speaker, clockUs: () => fa.elapsed.inMicroseconds);
    final server = ToolServer(
      client: MockClient((req) async {
        final body = jsonDecode(req.body);
        if (req.url.path == '/ai/turn' && body is Map<String, dynamic>) recorded.add(body);
        return http.Response(
            jsonEncode({'ok': true, 'sessionId': 's1', 'turnId': 't${++_turnIds}', 'system': 'Be brief.', 'tools': []}),
            200,
            headers: {'content-type': 'application/json'});
      }),
      baseUrl: () => 'https://example.test',
      headers: () => const {},
      onStatus: (_) {},
    );
    final configs = AiConfigStore(fetch: () async => {'live': live});
    voice = LiveVoice(
      connector: OpenAiLiveConnector(
        mintSecret: (_) async => {'value': 'ek_test', 'model': 'gpt-realtime', ...key},
        open: (model, secret) {
          final mine = socket = StreamController<dynamic>();
          opens++;
          dead = false;
          final s = OpenAiLiveSession(socket.stream, (frame) {
            final e = jsonDecode(frame) as Map<String, dynamic>;
            sent.add(e);
            // A socket that died says nothing back, and nobody is told.
            if (dead || !identical(mine, socket)) return;
            if (e['type'] == 'input_audio_buffer.clear') {
              scheduleMicrotask(() => _server({'type': 'input_audio_buffer.cleared'}));
            }
            final r = e['response'];
            if (e['type'] == 'response.create' && r is Map && r['conversation'] == 'none') {
              // Her hello, said as asked.
              scheduleMicrotask(() => herReply(900, words: 'Hello Sir.'));
            }
          }, () async {});
          // The server's hello, as soon as the socket is up.
          scheduleMicrotask(() => _server({'type': 'session.created'}));
          return s;
        },
      ),
      server: server,
      brain: AssistantBrain(server: server, configs: configs, cloud: CloudEngine(_NoModel())),
      player: player,
      mic: _NoMic(),
      configs: configs,
      enabled: () => true,
    );
    voice.events.listen(events.add);
  }

  final FakeAsync fa;
  final speaker = SilentOutput();
  late final PcmPlayer player;
  late final LiveVoice voice;
  late StreamController<dynamic> socket;
  final sent = <Map<String, dynamic>>[];
  final events = <LiveEvent>[];

  /// The turns the phone recorded on the server (POST /ai/turn).
  final recorded = <Map<String, dynamic>>[];

  /// Sockets opened so far, and whether the one in use has died silently
  /// (the phone slept or changed networks: no close ever arrives).
  var opens = 0;
  var dead = false;
  var _turnIds = 0;
  var _responses = 0;

  /// The room's own noise on this microphone, and how much of her voice the
  /// speaker puts back into it (a loud speaker next to the microphone).
  static const floor = 0.01;
  static const leak = 0.5;

  /// When the reply now sounding began to be heard, and how long it is.
  int? _herFromUs;
  int _herMs = 0;

  void _server(Map<String, Object?> e) => socket.add(jsonEncode(e));

  void connect() {
    var ok = false;
    voice.warm().then((v) => ok = v);
    fa.elapse(const Duration(milliseconds: 50));
    expect(ok, isTrue, reason: 'the session connects');
    sent.clear();
  }

  /// One 40 ms microphone frame at [level]; the clock moves with it.
  void _frame(double level) {
    voice.debugFrame(Uint8List(MicStream.liveChunkBytes), level);
    fa.elapse(const Duration(milliseconds: 40));
  }

  /// The owner says something for [ms], then stops.
  void ownerSpeaks({int ms = 1200, String words = 'What is the weather in Mangaluru today?'}) {
    for (var t = 0; t < ms; t += 40) {
      _frame(0.45);
    }
    for (var t = 0; t < 1000; t += 40) {
      _frame(floor);
    }
    _server({'type': 'conversation.item.input_audio_transcription.completed', 'transcript': words});
    fa.flushMicrotasks();
  }

  /// The model starts a reply of [ms]; its audio arrives at once (it is
  /// made faster than it is spoken). [done] false: still being made.
  String herReply(int ms,
      {bool done = true, String words = 'It is warm and clear today.', int pauseFromMs = 0, int pauseToMs = 0}) {
    final id = 'resp_${++_responses}';
    _server({'type': 'response.created', 'response': {'id': id}});
    _server({
      'type': 'response.output_audio.delta',
      'response_id': id,
      'item_id': 'item_$id',
      'delta': base64Encode(_herPcm(ms, pauseFromMs: pauseFromMs, pauseToMs: pauseToMs)),
    });
    _server({'type': 'response.output_audio_transcript.delta', 'response_id': id, 'delta': words});
    fa.flushMicrotasks();
    _herFromUs = player.replyStartUs;
    _herMs = ms;
    if (done) finishReply(id);
    return id;
  }

  void finishReply(String id, {String status = 'completed', Map<String, Object?>? usage}) {
    _server({
      'type': 'response.done',
      'response': {'id': id, 'status': status, 'output': const [], if (usage != null) 'usage': usage},
    });
    fa.flushMicrotasks();
  }

  /// The microphone while she speaks and the owner is silent: the room,
  /// plus her own voice coming back out of the speaker.
  void sheIsHeardFor(int ms) {
    for (var t = 0; t < ms; t += 40) {
      final from = _herFromUs;
      var level = floor;
      if (from != null && player.playing) {
        final into = (fa.elapsed.inMicroseconds - from) ~/ 1000;
        // 0.348 is her level out of the speaker (6000 × the player's gain).
        if (into >= 0 && into < _herMs && _herVoicedAt(into)) level = floor + leak * 0.348;
      }
      _frame(level);
    }
  }

  int get interruptions => events.whereType<LiveInterrupted>().length;
  bool get cancelSent => sent.any((e) => e['type'] == 'response.cancel');
}

void main() {
  setUp(BargeInWatch.detector.forget);
  tearDown(BargeInWatch.detector.forget);

  group('the echo reference after a reply is stopped', () {
    test('what was never played is forgotten, so the next reply is not hidden', () {
      var now = 0;
      final player = PcmPlayer(output: SilentOutput(), clockUs: () => now);
      double echoNow() {
        final heardUs = now - PcmPlayer.ringLatencyUs;
        return player.echo.maxBetween(heardUs - 340000, heardUs + 100000);
      }

      player.play(_herPcm(10000), sampleRate: 24000);
      now = 2000000;
      expect(echoNow(), greaterThan(0.2), reason: 'her first reply is known');
      player.stop(); // two seconds into a ten-second reply
      now = 3000000;
      player.play(_herPcm(6000), sampleRate: 24000);
      now = 3700000;
      expect(echoNow(), greaterThan(0.2),
          reason: 'her next reply is known too, while the cut one would still have been playing');
    });

    test('a reply filed before the ones it holds replaces them', () {
      final echo = EchoReference();
      echo.add(0, _herPcm(10000));
      final before = echo.length;
      echo.add(3000000, _herPcm(2000));
      expect(echo.length, lessThan(before), reason: 'the stale windows after 3 s are gone');
      expect(echo.maxBetween(3200000, 3600000), greaterThan(0.1));
      // In order again: nothing later than the newest reply is left behind it.
      expect(echo.maxBetween(5200000, 9000000), 0);
    });
  });

  group('a session that died while the app was away', () {
    test('a waiting session that still answers is kept: no new connection', () {
      fakeAsync((fa) {
        final call = _Call(fa)..connect();
        var ok = false;
        call.voice.verify().then((v) => ok = v);
        fa.elapse(const Duration(milliseconds: 200));
        expect(ok, isTrue);
        expect(call.opens, 1);
        expect(call.sent.where((e) => e['type'] == 'input_audio_buffer.clear'), hasLength(1));
        call.voice.stop();
        fa.flushMicrotasks();
      });
    });

    test('one that does not answer is replaced before anybody speaks to it', () {
      fakeAsync((fa) {
        final call = _Call(fa)..connect();
        call.dead = true; // the app was in the background; the socket is gone
        var ok = false;
        call.voice.verify().then((v) => ok = v);
        fa.elapse(const Duration(seconds: 2));
        expect(call.opens, 1, reason: 'given three seconds to answer');
        fa.elapse(const Duration(seconds: 2));
        expect(ok, isTrue, reason: 'a fresh session is ready');
        expect(call.opens, 2);
        expect(call.voice.connected, isTrue);
        // The conversation then runs on the fresh session, on the fast voice.
        call.ownerSpeaks();
        call.herReply(2000);
        expect(call.events.whereType<LiveSpeaking>(), hasLength(1));
        expect(call.events.whereType<LiveFallback>(), isEmpty);
        call.voice.stop();
        fa.flushMicrotasks();
      });
    });

    test('her hello to a dead session is said by a fresh one, not handed to the classic voice', () {
      fakeAsync((fa) {
        final call = _Call(fa)..connect();
        call.dead = true;
        bool? greeted;
        call.voice.greet('say hello', openingLine: 'Hello Sir.').then((v) => greeted = v);
        fa.elapse(const Duration(seconds: 2));
        expect(greeted, isNull);
        expect(call.opens, 1);
        fa.elapse(const Duration(seconds: 3));
        expect(call.opens, 2, reason: 'not one frame came back: a fresh session');
        expect(call.events.whereType<LiveSpeaking>(), hasLength(1), reason: 'the hello is heard');
        expect(greeted, isTrue);
        expect(call.events.whereType<LiveFallback>(), isEmpty);
        call.voice.stop();
        fa.flushMicrotasks();
      });
    });

    test('a live session says her hello at once, on the same connection', () {
      fakeAsync((fa) {
        final call = _Call(fa)..connect();
        bool? greeted;
        call.voice.greet('say hello', openingLine: 'Hello Sir.').then((v) => greeted = v);
        fa.elapse(const Duration(seconds: 2));
        expect(greeted, isTrue);
        expect(call.opens, 1);
        fa.elapse(const Duration(seconds: 5));
        expect(call.opens, 1, reason: 'the check does not replace a session that answered');
        call.voice.stop();
        fa.flushMicrotasks();
      });
    });
  });

  group('what a spoken turn cost reaches the server', () {
    const usage = {
      'total_tokens': 6550,
      'input_tokens': 6260,
      'output_tokens': 290,
      'input_token_details': {
        'text_tokens': 6200,
        'audio_tokens': 60,
        'cached_tokens': 6000,
        'cached_tokens_details': {'text_tokens': 6000, 'audio_tokens': 0},
      },
      'output_token_details': {'text_tokens': 50, 'audio_tokens': 240},
    };

    test('OpenAI\'s usage becomes the counts the server meters by', () {
      expect(OpenAiLiveSession.usageOf(usage),
          {'textIn': 6200, 'audioIn': 60, 'cachedTextIn': 6000, 'textOut': 50, 'audioOut': 240});
      expect(OpenAiLiveSession.usageOf(null), isNull);
      expect(OpenAiLiveSession.usageOf(const {'input_tokens': 0}), isNull);
      // No breakdown: counted as text.
      expect(OpenAiLiveSession.usageOf(const {'input_tokens': 900, 'output_tokens': 40}),
          {'textIn': 900, 'textOut': 40});
    });

    test('a turn is recorded with the counts of its replies', () {
      fakeAsync((fa) {
        final call = _Call(fa)..connect();
        call.ownerSpeaks();
        final id = call.herReply(2000, done: false);
        call.finishReply(id, usage: usage);
        call.sheIsHeardFor(2500);
        fa.elapse(const Duration(seconds: 1));
        expect(call.recorded, hasLength(1));
        expect(call.recorded.single['engine'], 'live');
        expect(call.recorded.single['usage'],
            {'textIn': 6200, 'audioIn': 60, 'cachedTextIn': 6000, 'textOut': 50, 'audioOut': 240});

        // The next turn carries only its own.
        call.ownerSpeaks(words: 'And tomorrow?');
        final next = call.herReply(2000, done: false, words: 'Cloudy.');
        call.finishReply(next, usage: const {
          'input_token_details': {'text_tokens': 6300, 'audio_tokens': 30, 'cached_tokens_details': {'text_tokens': 6200}},
          'output_token_details': {'text_tokens': 10, 'audio_tokens': 80},
        });
        call.sheIsHeardFor(2500);
        fa.elapse(const Duration(seconds: 1));
        expect(call.recorded, hasLength(2));
        expect(call.recorded.last['usage'],
            {'textIn': 6300, 'audioIn': 30, 'cachedTextIn': 6200, 'textOut': 10, 'audioOut': 80});
        call.voice.stop();
        fa.flushMicrotasks();
      });
    });
  });

  test('after the app is left mid-reply, her next reply is not taken for the owner', () {
    fakeAsync((fa) {
      final call = _Call(fa)..connect();
      call.ownerSpeaks();
      // Twelve seconds, with a long pause in the part that is never played.
      call.herReply(12000, pauseFromMs: 4500, pauseToMs: 10500);
      call.sheIsHeardFor(3000);
      expect(call.interruptions, 0, reason: 'her own voice never stops her');
      expect(BargeInWatch.detector.warm, isTrue, reason: 'this phone\'s leak is learnt');

      // The app goes to the background: the engine silences the player.
      call.player.stop();
      fa.elapse(const Duration(seconds: 1));

      // Back again, a new question, a new reply.
      call.ownerSpeaks(words: 'And what about tomorrow?');
      call.herReply(8000, words: 'Tomorrow will be cloudy with some rain.');
      call.sheIsHeardFor(6000);
      expect(call.interruptions, 0, reason: 'she must not cut herself off');
      expect(call.cancelSent, isFalse, reason: 'the model is not told to stop');
      call.voice.stop();
      fa.flushMicrotasks();
    });
  });

  test('after the Interrupt button, her next reply is not taken for the owner', () {
    fakeAsync((fa) {
      final call = _Call(fa)..connect();
      call.ownerSpeaks();
      call.herReply(15000, pauseFromMs: 4000, pauseToMs: 12000);
      call.sheIsHeardFor(3000);
      call.voice.interrupt();
      fa.flushMicrotasks();
      final before = call.interruptions;

      call.ownerSpeaks(words: 'Just tell me the temperature.');
      call.herReply(8000, words: 'It is twenty nine degrees.');
      call.sheIsHeardFor(6000);
      expect(call.interruptions, before, reason: 'she must not cut herself off');
      call.voice.stop();
      fa.flushMicrotasks();
    });
  });

  test('a reply cancelled while it was being made does not silence the next one', () {
    fakeAsync((fa) {
      final call = _Call(fa)..connect();
      call.ownerSpeaks();
      final first = call.herReply(4000, done: false); // the model is still making it
      call.sheIsHeardFor(1500);
      call.voice.interrupt();
      fa.flushMicrotasks();
      expect(call.cancelSent, isTrue);
      // OpenAI confirms the cancellation.
      call.finishReply(first, status: 'cancelled');

      final written = call.speaker.written.length;
      call.events.clear();
      call.ownerSpeaks(words: 'Just tell me the temperature.');
      call.herReply(3000, words: 'It is twenty nine degrees.');
      expect(call.speaker.written.length, greaterThan(written), reason: 'her next reply reaches the speaker');
      expect(call.events.whereType<LiveSpeaking>(), isNotEmpty);
      call.sheIsHeardFor(3500);
      final done = call.events.whereType<LiveTurnDone>().where((d) => d.reply.isNotEmpty).toList();
      expect(done, hasLength(1));
      expect(done.single.reply, 'It is twenty nine degrees.');
      expect(done.single.interrupted, isFalse);
      expect(call.events.whereType<LiveFallback>(), isEmpty, reason: 'the fast voice answered; nothing is handed on');
      call.voice.stop();
      fa.flushMicrotasks();
    });
  });

  test('the tail of a cancelled reply is never played', () {
    fakeAsync((fa) {
      final call = _Call(fa)..connect();
      call.ownerSpeaks();
      final first = call.herReply(4000, done: false);
      call.sheIsHeardFor(1500);
      call.voice.interrupt();
      fa.flushMicrotasks();
      final written = call.speaker.written.length;
      // More of the cancelled reply was already on its way.
      call._server({
        'type': 'response.output_audio.delta',
        'response_id': first,
        'item_id': 'item_$first',
        'delta': base64Encode(_herPcm(1000)),
      });
      fa.flushMicrotasks();
      expect(call.speaker.written.length, written, reason: 'what she was told to stop saying stays unsaid');
      call.finishReply(first, status: 'cancelled');
      call.voice.stop();
      fa.flushMicrotasks();
    });
  });

  test('talking over her while the reply is still being made: his words are answered aloud', () {
    fakeAsync((fa) {
      final call = _Call(fa)..connect();
      call.ownerSpeaks();
      final first = call.herReply(9000, done: false);
      call.sheIsHeardFor(2000);
      // The owner talks over her, clearly louder than her echo.
      for (var t = 0; t < 800; t += 40) {
        call._frame(0.9);
      }
      expect(call.interruptions, 1, reason: 'his voice stops her');
      expect(call.cancelSent, isTrue);
      call.finishReply(first, status: 'cancelled');
      for (var t = 0; t < 1000; t += 40) {
        call._frame(_Call.floor);
      }
      call._server({'type': 'conversation.item.input_audio_transcription.completed', 'transcript': 'No, tomorrow.'});
      fa.flushMicrotasks();

      final written = call.speaker.written.length;
      call.herReply(3000, words: 'Tomorrow will be cloudy.');
      expect(call.speaker.written.length, greaterThan(written), reason: 'her answer to his interruption is heard');
      call.sheIsHeardFor(3500);
      expect(call.interruptions, 1, reason: 'and she does not cut herself off afterwards');
      call.voice.stop();
      fa.flushMicrotasks();
    });
  });

  // THE SESSION CAP (cost plan 2026-12-17): the server's maxSessionSec ends
  // the fast voice after that long; the classic voice carries on quietly.
  group('the session cap', () {
    List<LiveFallback> fallbacks(_Call c) =>
        c.events.whereType<LiveFallback>().where((f) => f.reason.contains('session cap')).toList();

    test('at the cap the classic voice takes over, quietly', () {
      fakeAsync((fa) {
        final call = _Call(fa, live: const {'on': true, 'maxSessionSec': 60})..connect();
        call.ownerSpeaks();
        call.herReply(2000);
        call.sheIsHeardFor(2500);
        fa.elapse(const Duration(seconds: 40));
        expect(fallbacks(call), isEmpty, reason: 'not before the cap');
        fa.elapse(const Duration(seconds: 20));
        final f = fallbacks(call);
        expect(f, hasLength(1));
        expect(f.single.reason, contains('session cap'));
        expect(f.single.keepLive, isFalse, reason: 'the rest of the conversation is the classic voice');
        expect(f.single.words, isNull, reason: 'nothing is asked twice');
        expect(f.single.line, isNull, reason: 'nothing is said');
        expect(call.voice.connected, isFalse, reason: 'the realtime session is closed');
        fa.flushMicrotasks();
      });
    });

    test('her answer is never cut: the cap waits for it to finish', () {
      fakeAsync((fa) {
        final call = _Call(fa, live: const {'on': true, 'maxSessionSec': 60})..connect();
        call.ownerSpeaks(); // ~2.2 s
        fa.elapse(const Duration(seconds: 55));
        call.ownerSpeaks();
        call.herReply(8000); // still playing at the cap
        call.sheIsHeardFor(1000);
        expect(fallbacks(call), isEmpty);
        fa.elapse(const Duration(seconds: 2));
        expect(call.player.playing, isTrue);
        expect(fallbacks(call), isEmpty, reason: 'past the cap, but she is still speaking');
        fa.elapse(const Duration(seconds: 8));
        expect(fallbacks(call), hasLength(1), reason: 'once she has finished');
        fa.flushMicrotasks();
      });
    });

    test('no cap from the server: the fast voice runs on, as before', () {
      fakeAsync((fa) {
        final call = _Call(fa)..connect();
        call.ownerSpeaks();
        call.herReply(2000);
        call.sheIsHeardFor(2500);
        fa.elapse(const Duration(seconds: 700));
        expect(fallbacks(call), isEmpty);
        call.voice.stop();
        fa.flushMicrotasks();
      });
    });

    test('0 is no cap', () {
      fakeAsync((fa) {
        final call = _Call(fa, live: const {'on': true, 'maxSessionSec': 0}, key: const {'maxSessionSec': 60})
          ..connect();
        call.ownerSpeaks();
        fa.elapse(const Duration(seconds: 120));
        expect(fallbacks(call), isEmpty, reason: 'the served config wins over the key');
        call.voice.stop();
        fa.flushMicrotasks();
      });
    });

    test('the Live key\'s cap is used when the config does not say', () {
      fakeAsync((fa) {
        final call = _Call(fa, key: const {'maxSessionSec': 60})..connect();
        call.ownerSpeaks();
        fa.elapse(const Duration(seconds: 61));
        expect(fallbacks(call), hasLength(1));
        fa.flushMicrotasks();
      });
    });
  });
}
