// The phone's own voice for people without a plan (owner, 2026-12-05):
// the server's ttsEngine is honoured, the cloud speech model is not asked,
// the Manager is deeper, and a phone that cannot speak falls back to the
// cloud voice so a reply is never silent.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/ai/config.dart';
import 'package:myassistant/ai/device_voice.dart';
import 'package:myassistant/ai/speech.dart';

import 'fakes.dart';

class FakeSynth implements DeviceSynth {
  FakeSynth({this.fail = false});
  final bool fail;
  final asked = <(String, String, double)>[];

  @override
  Future<(Uint8List, int)?> synth(String text, {required String language, double pitch = 1.0}) async {
    asked.add((text, language, pitch));
    return fail ? null : (Uint8List.fromList([1, 2, 3, 4]), 22050);
  }
}

AiConfig cfg(String engine) =>
    AiConfig.fromJson({'models': {'ttsEngine': engine, 'ttsLanguage': 'en-IN'}});

Uint8List wav({int channels = 1, int bits = 16, int rate = 16000, List<int> samples = const [100, -100]}) {
  final data = ByteData(samples.length * 2);
  for (var i = 0; i < samples.length; i++) {
    data.setInt16(i * 2, samples[i], Endian.little);
  }
  final body = data.buffer.asUint8List();
  final h = ByteData(44);
  void tag(int at, String s) {
    for (var i = 0; i < 4; i++) {
      h.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  h.setUint32(4, 36 + body.length, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  h.setUint32(16, 16, Endian.little);
  h.setUint16(20, 1, Endian.little);
  h.setUint16(22, channels, Endian.little);
  h.setUint32(24, rate, Endian.little);
  h.setUint32(28, rate * channels * bits ~/ 8, Endian.little);
  h.setUint16(32, channels * bits ~/ 8, Endian.little);
  h.setUint16(34, bits, Endian.little);
  tag(36, 'data');
  h.setUint32(40, body.length, Endian.little);
  return Uint8List.fromList([...h.buffer.asUint8List(), ...body]);
}

void main() {
  test('the server decides: only "device" turns the phone voice on', () {
    expect(cfg('device').models.deviceVoice, isTrue);
    expect(cfg('server').models.deviceVoice, isFalse);
    expect(AiConfig.fromJson({'models': {}}).models.deviceVoice, isFalse, reason: 'an older server');
    expect(cfg('device').withVoice('ash').models.deviceVoice, isTrue);
  });

  test('device: the phone speaks and the cloud speech model is never asked', () async {
    final model = FakeModel();
    final synth = FakeSynth();
    final sink = RecordingSink();
    final engine = SpeechEngine(port: model, config: () => cfg('device'), device: synth);
    final n = await engine.speak('Your reminder is set for five. <sigh> Anything else?', sink);
    expect(n, greaterThan(0));
    expect(model.requests, isEmpty);
    expect(sink.rates.toSet(), {22050});
    expect(synth.asked.first.$2, 'en-IN');
    expect(synth.asked.every((a) => a.$3 == 1.0), isTrue);
  });

  test('the Manager is deeper than the assistant', () async {
    final synth = FakeSynth();
    final engine = SpeechEngine(port: FakeModel(), config: () => cfg('device'), device: synth);
    await engine.synthesizeChunks('Hello, I am the manager.', voice: 'ash').toList();
    expect(synth.asked.single.$3, DeviceVoice.managerPitch);
    expect(DeviceVoice.managerPitch, lessThan(1.0));
  });

  test('a phone that cannot speak falls back to the cloud voice', () async {
    final model = FakeModel([audioResponse([9, 9, 9, 9])]);
    final sink = RecordingSink();
    final engine = SpeechEngine(port: model, config: () => cfg('device'), device: FakeSynth(fail: true));
    expect(await engine.speak('Your reminder is set for five.', sink), 1);
    expect(model.requests, hasLength(1));
  });

  test('server: the phone voice is not used', () async {
    final synth = FakeSynth();
    final model = FakeModel([audioResponse([9, 9, 9, 9])]);
    final engine = SpeechEngine(port: model, config: () => cfg('server'), device: synth);
    await engine.speak('Your reminder is set for five.', RecordingSink());
    expect(synth.asked, isEmpty);
  });

  test('vocal expressions are not read out, and Indian scripts pick their language', () {
    expect(DeviceVoice.plain('Oh <sigh> that is late.'), 'Oh that is late.');
    expect(DeviceVoice.languageFor('ನಮಸ್ಕಾರ', 'en-IN'), 'kn-IN');
    expect(DeviceVoice.languageFor('नमस्ते', 'en-IN'), 'hi-IN');
    expect(DeviceVoice.languageFor('Hello', 'ml-IN'), 'en-IN');
    expect(DeviceVoice.languageFor('Hello', 'en-GB'), 'en-GB');
  });

  test('the phone\'s WAV is read as PCM16 mono; stereo is mixed down; others refused', () {
    final mono = DeviceVoice.pcmOfWav(wav())!;
    expect(mono.$2, 16000);
    expect(mono.$1.length, 4);
    final stereo = DeviceVoice.pcmOfWav(wav(channels: 2, samples: [100, 300, -100, -300]))!;
    expect(ByteData.sublistView(stereo.$1).getInt16(0, Endian.little), 200);
    expect(stereo.$1.length, 4);
    expect(DeviceVoice.pcmOfWav(wav(bits: 8)), isNull);
    expect(DeviceVoice.pcmOfWav(Uint8List.fromList([1, 2, 3])), isNull);
  });
}
