// THE PHONE'S OWN VOICE (2026-12-15): a sentence the server could not
// voice is said by the phone, in its place, instead of a silent gap.
import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/ai/hd_voice.dart';
import 'package:myassistant/ai/config.dart';
import 'package:myassistant/ai/phone_voice.dart';
import 'package:myassistant/ai/speech.dart';

import 'fakes.dart';

void main() {
  final said = <String>[];
  var stops = 0;
  setUp(() {
    said.clear();
    stops = 0;
    PhoneVoice.say = (t) async => said.add(t);
    PhoneVoice.stop = () async => stops++;
  });

  test('the phone speaks the language of the words', () {
    expect(PhoneVoice.localeFor('Your reminder is set.'), 'en-IN');
    expect(PhoneVoice.localeFor('ನಿಮ್ಮ ಜ್ಞಾಪನೆ ಸಿದ್ಧವಾಗಿದೆ'), 'kn-IN');
    expect(PhoneVoice.localeFor('आपका रिमाइंडर'), 'hi-IN');
    expect(PhoneVoice.localeFor('உங்கள்'), 'ta-IN');
    expect(PhoneVoice.localeFor('మీ'), 'te-IN');
    expect(PhoneVoice.localeFor('നിങ്ങളുടെ'), 'ml-IN');
    expect(PhoneVoice.clean('<sigh> Done, <short pause> it is set.'), 'Done, it is set.');
  });

  test('server speech for every sentence: the phone stays quiet', () async {
    final engine = SpeechEngine(port: FakeModel([audioResponse([1, 2, 3, 4]), audioResponse([5, 6, 7, 8])]),
        config: () => AiConfig.defaults);
    final sink = RecordingSink();
    await engine.speak('This is the first sentence of the reply. And this is the second sentence of it.', sink);
    expect(sink.played.length, 2);
    expect(said, isEmpty);
  });

  test('a sentence with no server speech is said by the phone, in order', () async {
    final engine = SpeechEngine(
        port: FakeModel([audioResponse([1, 2, 3, 4]), Exception('quota'), Exception('quota')]),
        config: () => AiConfig.defaults,
        parallel: 1);
    final sink = RecordingSink();
    await engine.speak('This is the first sentence of the reply. And this is the second sentence of it.', sink);
    expect(sink.played.length, 1);
    expect(said, ['And this is the second sentence of it.']);
  });

  test('all server speech gone: the phone says the whole reply', () async {
    final engine = SpeechEngine(port: FakeModel([for (var i = 0; i < 4; i++) Exception('out')]),
        config: () => AiConfig.defaults, parallel: 1);
    final sink = RecordingSink();
    await engine.speak('One. Two.', sink);
    expect(sink.played, isEmpty);
    expect(said.join(' '), contains('One'));
  });

  test('stopping the reply stops the phone too', () async {
    final engine = SpeechEngine(port: FakeModel([]), config: () => AiConfig.defaults);
    final s = engine.open();
    s.cancel();
    expect(stops, 1);
  });

  test('turned off (null): nothing is said by the phone', () async {
    PhoneVoice.say = null;
    final engine = SpeechEngine(port: FakeModel([Exception('x'), Exception('x')]),
        config: () => AiConfig.defaults, parallel: 1);
    await engine.speak('Hello there.', RecordingSink());
    expect(said, isEmpty);
  });

  test('the saver voice: the phone says every sentence; the server is never asked', () async {
    final model = FakeModel([]);
    final engine = SpeechEngine(port: model, config: () => const AiConfig(speak: 'phone'));
    final handed = await engine.speak('This is the first sentence of the reply. And this is the second sentence of it.', RecordingSink());
    expect(model.requests, isEmpty, reason: 'no paid speech');
    expect(said, ['This is the first sentence of the reply.', 'And this is the second sentence of it.']);
    expect(handed, 2, reason: 'spoken, so never "could not be spoken"');
  });

  test('the served setting: phone or cloud; an older server means cloud', () {
    expect(AiConfig.fromJson({'speak': 'phone'}).phoneSpeaks, isTrue);
    expect(AiConfig.fromJson({'speak': 'cloud'}).phoneSpeaks, isFalse);
    expect(AiConfig.fromJson(<String, dynamic>{}).phoneSpeaks, isFalse);
    expect(AiConfig.fromJson({'speak': 'phone'}).withVoice('ash').phoneSpeaks, isTrue);
  });

  test('HD Voice on: the server voice speaks even when the server chose the phone', () async {
    HdVoice.notifier.value = true;
    addTearDown(() => HdVoice.notifier.value = false);
    expect(const AiConfig(speak: 'phone').phoneSpeaks, isFalse);
    HdVoice.notifier.value = false;
    expect(const AiConfig(speak: 'phone').phoneSpeaks, isTrue);
  });
}
