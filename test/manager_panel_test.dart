// "Call your manager" (owner, 2026-12-02): the Manager answers in his own
// voice, his panel shows while he does, and the assistant carries on after.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/ai/live_voice.dart';
import 'package:myassistant/features/assistant/state/assistant_engine.dart';
import 'package:myassistant/widgets/manager_panel.dart';

void main() {
  final engine = AssistantEngine.instance;
  tearDown(() => engine.managerOn.value = false);

  testWidgets('his panel takes the title\'s place only while he speaks', (t) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ManagerPanel(engine: engine, otherwise: const Text('Session Title')),
      ),
    ));
    expect(find.text('Session Title'), findsOneWidget);
    expect(find.text('Manager'), findsNothing);

    engine.managerOn.value = true;
    await t.pumpAndSettle();
    expect(find.text('Manager'), findsOneWidget);
    expect(find.text('Answering You in Person'), findsOneWidget);
    expect(find.text('Session Title'), findsNothing);

    engine.managerOn.value = false;
    await t.pumpAndSettle();
    expect(find.text('Manager'), findsNothing);
    expect(find.text('Session Title'), findsOneWidget);
  });

  group('what hand_to_manager answered', () {
    test('his words, his voice and his name are read from it', () {
      final m = LiveVoice.managerOf({
        'ok': true,
        'result': ' Manager here. He consults at Leeds. ',
        'data': {
          'manager': {'label': 'Manager', 'voice': 'ash'}
        },
        'note': 'The Manager has ALREADY said this…',
      });
      expect(m, isNotNull);
      expect(m!.line, 'Manager here. He consults at Leeds.');
      expect(m.voice, 'ash');
      expect(m.label, 'Manager');
    });

    test('a refusal, or an answer without him, is left to the assistant', () {
      expect(LiveVoice.managerOf({'ok': false, 'error': 'could not be reached'}), isNull);
      expect(LiveVoice.managerOf({'ok': true, 'result': 'done'}), isNull);
      expect(
          LiveVoice.managerOf({
            'ok': true,
            'result': '',
            'data': {
              'manager': {'voice': 'ash'}
            }
          }),
          isNull);
    });

    test('not heard on this phone: the assistant is told to say it herself', () {
      final answer = LiveVoice.notHeard({
        'ok': true,
        'result': 'Manager here.',
        'note': 'Do not repeat it.',
      });
      expect(answer['result'], 'Manager here.');
      expect('${answer['note']}', contains('Say his answer'));
      expect('${answer['note']}', isNot(contains('Do not repeat')));
    });

    test('the tool is the one the server registers', () {
      expect(LiveVoice.managerTool, 'hand_to_manager');
    });
  });
}
