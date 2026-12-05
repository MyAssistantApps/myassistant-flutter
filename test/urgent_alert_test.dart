import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/widgets/chat_bubble.dart';

/// URGENT ALERTS (owner, 2026-12-05): one chime for both rings, our own
/// generated sound, and "Send as Urgent" by holding Send in a chat.
void main() {
  test('the urgent chime is our own generated sound, with its source recorded', () {
    for (final f in ['urgent_alert.wav', 'urgent_alert_long.wav']) {
      final file = File('android/app/src/main/res/raw/$f');
      expect(file.existsSync(), isTrue, reason: f);
      final head = file.readAsBytesSync().sublist(0, 4);
      expect(String.fromCharCodes(head), 'RIFF', reason: '$f is a WAV file');
    }
    expect(File('tool/make_urgent_chime.py').existsSync(), isTrue);
    expect(File('tool/URGENT_CHIME_CREDITS.md').readAsStringSync(),
        contains('Our own work'));
  });

  test('both rings use the same chime: no louder second ring', () {
    final push = File('lib/services/push_service.dart').readAsStringSync();
    expect(push, isNot(contains('loud: n >= 2')));
    expect(push, contains('ring: n'), reason: 'each ring is its own banner, so it sounds');
  });

  test('the alert channels are created at startup, before any push arrives', () {
    final shell = File('lib/shell/home_shell.dart').readAsStringSync();
    expect(shell, contains('unawaited(ReminderNotifications.instance.init());'));
  });

  test('a chat can send as urgent', () {
    final chat = File('lib/screens/chat_screen.dart').readAsStringSync();
    expect(chat, contains('onHoldSend: _sendUrgent'));
    expect(chat, contains("if (urgent) 'urgent': true"));
  });

  testWidgets('holding Send runs the hold action; a tap still sends', (tester) async {
    var sent = 0, held = 0;
    final c = TextEditingController(text: 'Please call me');
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ChatComposer(
          controller: c,
          onSend: () => sent++,
          onHoldSend: () => held++,
        ),
      ),
    ));
    final send = find.bySemanticsLabel('Send');
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(sent, 1);
    await tester.longPress(send);
    await tester.pumpAndSettle();
    expect(held, 1);
    expect(sent, 1);
  });
}
