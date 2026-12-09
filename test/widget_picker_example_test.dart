// Phone sweep on build 266 (2026-12-09): the My Day widget preview showed
// made-up numbers and "Team standup" as if they were the user's own day.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/features/widgets/widget_picker.dart';

void main() {
  testWidgets('the My Day preview is labelled as an example, with no made-up meeting name', (tester) async {
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (c) => TextButton(onPressed: () => showWidgetPicker(c), child: const Text('Open')),
    ))));
    await tester.tap(find.text('Open'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('EXAMPLE'), findsWidgets);
    expect(find.textContaining('Team standup'), findsNothing);
  });
}
