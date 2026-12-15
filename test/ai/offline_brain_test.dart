// The brain hands a turn to the offline helper when the AI cannot answer
// (credits or wallet exhausted, no internet), and only then.
import 'dart:convert';
import 'dart:io';

import 'package:firebase_ai/firebase_ai.dart' show GenerateContentResponse;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:myassistant/ai/brain.dart';
import 'package:myassistant/ai/cloud.dart';
import 'package:myassistant/ai/config.dart';
import 'package:myassistant/ai/model_port.dart';
import 'package:myassistant/ai/offline_helper.dart';
import 'package:myassistant/ai/server_model_port.dart';
import 'package:myassistant/ai/tool_server.dart';

class _FailingModel implements ModelPort {
  _FailingModel(this.error);
  final Object error;
  @override
  Stream<GenerateContentResponse> stream(ModelRequest request) => Stream.error(error);
  @override
  Future<GenerateContentResponse> generate(ModelRequest request) => Future.error(error);
  @override
  Future<void> warmUp() async {}
}

AssistantBrain _brain(Object error) {
  final server = ToolServer(
    client: MockClient((req) async => http.Response(
        jsonEncode({'ok': true, 'sessionId': 's1', 'turnId': 't1', 'system': 'Be brief.', 'tools': []}), 200,
        headers: {'content-type': 'application/json'})),
    baseUrl: () => 'https://example.test',
    headers: () => const {},
    onStatus: (_) {},
  );
  return AssistantBrain(
      server: server, configs: AiConfigStore(fetch: () async => {}), cloud: CloudEngine(_FailingModel(error)));
}

void main() {
  final asked = <(String, OfflineReason)>[];
  setUp(() {
    asked.clear();
    AssistantBrain.offlineAnswer = (w, r) async {
      asked.add((w, r));
      return 'Opening Swiggy.';
    };
  });
  tearDown(() => AssistantBrain.offlineAnswer = null);

  test('the reason for each failure', () {
    expect(AssistantBrain.offlineReasonFor(ServerModelException(429, 'insufficient_quota')), OfflineReason.unavailable);
    expect(AssistantBrain.offlineReasonFor(ServerModelException(402, 'wallet')), OfflineReason.unavailable);
    expect(AssistantBrain.offlineReasonFor(ServerModelException(502, 'bad gateway')), OfflineReason.unavailable);
    expect(AssistantBrain.offlineReasonFor(const SocketException('no route')), OfflineReason.offline);
    expect(AssistantBrain.offlineReasonFor(ServerModelException(400, 'bad request')), isNull);
    expect(AssistantBrain.offlineReasonFor(StateError('bug')), isNull);
  });

  test('credits exhausted: the phone answers, no error is shown', () async {
    final events = await _brain(ServerModelException(429, 'insufficient_quota')).turn(text: 'open swiggy').toList();
    expect(asked, [('open swiggy', OfflineReason.unavailable)]);
    expect(events.whereType<BrainFinalText>().single.text, 'Opening Swiggy.');
    expect(events.whereType<BrainError>(), isEmpty);
  });

  test('no internet: the phone answers with the offline reason', () async {
    final events = await _brain(const SocketException('offline')).turn(text: 'open swiggy').toList();
    expect(asked.single.$2, OfflineReason.offline);
    expect(events.whereType<BrainFinalText>(), isNotEmpty);
  });

  test('another failure keeps its plain error', () async {
    final events = await _brain(ServerModelException(400, 'bad request')).turn(text: 'open swiggy').toList();
    expect(asked, isEmpty);
    expect(events.whereType<BrainError>(), isNotEmpty);
  });

  test('no helper installed: the plain error', () async {
    AssistantBrain.offlineAnswer = null;
    final events = await _brain(ServerModelException(429, 'quota')).turn(text: 'open swiggy').toList();
    expect(events.whereType<BrainError>().single.code, 'quota');
  });
}
