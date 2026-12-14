// NOTIFICATIONS (2026-12-14): the optional ones switched per user.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/screens/notification_settings_screen.dart';

Map<String, dynamic> _prefs({Set<String> off = const {}}) => {
      'topics': [
        for (final t in const [
          ['brief', 'Morning Brief'],
          ['nudges', 'Suggestions'],
          ['offers', 'Offers and Cashback'],
        ])
          {'id': t[0], 'title': t[1], 'detail': 'about ${t[0]}', 'on': !off.contains(t[0])},
      ],
      'always': 'Reminders, messages, calls, payments and account notices are always delivered.',
    };

Future<void> _pump(WidgetTester tester, Widget w) async {
  tester.view.physicalSize = const Size(1080, 3200);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: w));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  test('topics are read defensively', () {
    expect(NotifyTopic.listOf(_prefs(off: {'offers'})).map((t) => t.on), [true, true, false]);
    expect(NotifyTopic.listOf({'topics': ['junk', {'id': 'x'}]}), isEmpty);
    expect(NotifyTopic.listOf(null), isEmpty);
  });

  testWidgets('every optional kind has a switch, and what always arrives is said', (tester) async {
    await _pump(tester, NotificationSettingsScreen(load: () async => _prefs(off: {'offers'})));
    expect(find.text('Morning Brief'), findsOneWidget);
    expect(find.text('Offers and Cashback'), findsOneWidget);
    expect(find.byType(Switch), findsNWidgets(3));
    expect(tester.widget<Switch>(find.byType(Switch).last).value, isFalse);
    expect(find.textContaining('always delivered'), findsOneWidget);
  });

  testWidgets('a switch is saved on the server; a failed save is put back and said', (tester) async {
    final saved = <String>[];
    var fail = false;
    await _pump(tester, NotificationSettingsScreen(
      load: () async => _prefs(),
      save: (id, on) async {
        saved.add('$id=$on');
        return fail ? null : _prefs(off: on ? {} : {id});
      },
    ));
    await tester.tap(find.byType(Switch).at(1));
    await tester.pump(const Duration(milliseconds: 300));
    expect(saved, ['nudges=false']);
    expect(tester.widget<Switch>(find.byType(Switch).at(1)).value, isFalse);

    fail = true;
    await tester.tap(find.byType(Switch).first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(saved.last, 'brief=false');
    expect(tester.widget<Switch>(find.byType(Switch).first).value, isTrue, reason: 'put back');
    expect(find.textContaining('Unable to save the setting'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('when it cannot load, it says so and offers Retry', (tester) async {
    var calls = 0;
    await _pump(tester, NotificationSettingsScreen(load: () async {
      calls++;
      return calls == 1 ? null : _prefs();
    }));
    expect(find.text('Unable to Load Your Notification Settings'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Morning Brief'), findsOneWidget);
  });
}
