// THE PHONE'S OWN EARS (owner, 2026-12-15): with the AI's credits gone the
// server cannot write spoken words down; the words are asked for again and
// the phone's own recogniser (free, offline) hears from then on.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/ai/config.dart';
import 'package:myassistant/ai/listen.dart';

import 'fakes.dart';

class _Ears implements RecognizerPort {
  _Ears(this.words);
  final String words;
  var listens = 0;
  @override
  Future<bool> initialize({required void Function(String) onStatus, required void Function(String, bool) onError}) async =>
      true;
  @override
  Future<List<String>> localeIds() async => ['en_IN'];
  @override
  Future<void> listen({
    required void Function(String words, bool isFinal) onResult,
    void Function(double level)? onLevel,
    String? localeId,
    required bool onDevice,
    required Duration listenFor,
    required Duration pauseFor,
  }) async {
    listens++;
    scheduleMicrotask(() => onResult(words, true));
  }

  @override
  Future<void> stop() async {}
  @override
  Future<void> cancel() async {}
}

class _Recorder implements RecorderPort {
  var starts = 0;
  final _levels = StreamController<double>.broadcast();
  @override
  Future<bool> start() async {
    starts++;
    // Speech, then quiet: the utterance ends by itself.
    Timer(const Duration(milliseconds: 20), () => _levels.add(0.9));
    Timer(const Duration(milliseconds: 40), () => _levels.add(0.0));
    Timer(const Duration(milliseconds: 100), () => _levels.add(0.0));
    return true;
  }

  @override
  Stream<double> get levels => _levels.stream;
  @override
  Future<RecordedAudio?> stop() async => RecordedAudio(Uint8List.fromList([1, 2, 3]), 'audio/wav');
  @override
  Future<void> cancel() async {}
}

void main() {
  const record = AiConfig(listen: AiListen(cloudStt: 'record'));
  setUp(() => CloudTranscriber.restUntil = null);

  test('the server cannot write the words: say again, then the phone listens', () async {
    final ears = _Ears('open swiggy');
    final rec = _Recorder();
    final listener = VoiceListener(
      recognizer: ears,
      recorder: rec,
      transcriber: CloudTranscriber(port: FakeModel([Exception('429 no credits')]), config: () => record),
      config: () => record,
      speechLevel: 0.5,
    );
    final first = await listener.listen(pauseFor: const Duration(milliseconds: 30)).toList();
    expect(first.whereType<HearError>().single.code, VoiceListener.sayAgain);
    expect(CloudTranscriber.resting, isTrue);

    final second = await listener.listen().toList();
    expect(second.whereType<HearFinal>().single.text, 'open swiggy');
    expect(ears.listens, 1, reason: "the phone's own recogniser heard it");
    expect(rec.starts, 1, reason: 'not recorded for the server again');
  });

  test('the server writes the words: record mode as before', () async {
    final rec = _Recorder();
    final listener = VoiceListener(
      recognizer: _Ears('unused'),
      recorder: rec,
      transcriber: CloudTranscriber(port: FakeModel([textChunk('open youtube')]), config: () => record),
      config: () => record,
      speechLevel: 0.5,
    );
    final heard = await listener.listen(pauseFor: const Duration(milliseconds: 30)).toList();
    expect(heard.whereType<HearFinal>().single.text, 'open youtube');
    expect(CloudTranscriber.resting, isFalse);
  });

  test('credits gone is recognised, and rests the cloud at once', () {
    expect(CloudTranscriber.creditsGone('insufficient_quota You have no credits remaining.'), isTrue);
    expect(CloudTranscriber.creditsGone('Server disconnected'), isFalse);
    expect(CloudTranscriber.resting, isFalse);
    CloudTranscriber.restNow();
    expect(CloudTranscriber.resting, isTrue);
  });
}
