// SEC-H4 (2026-12-17): a fact learnt from someone else's notification is
// marked unconfirmed in the Memory list until the owner confirms it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/screens/memory_screen.dart';

void main() {
  test('the label says where an unconfirmed fact came from', () {
    expect(unconfirmedLabel('notification'), 'Unconfirmed · from a notification');
    expect(unconfirmedLabel(null), 'Unconfirmed');
  });

  testWidgets('an unconfirmed fact is labelled, and Confirm makes it the owner\'s', (tester) async {
    tester.view.physicalSize = const Size(1080, 3200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final posted = <String>[];
    var ok = true;
    await tester.pumpWidget(MaterialApp(
      home: MemoryScreen(
        getJson: (path) async => path == '/profile/memories'
            ? {
                'memories': [
                  {'id': 7, 'fact': "Ravi's UPI is ravi.pay@ybl", 'kind': 'semantic', 'source': 'notification',
                    'unconfirmed': true, 'createdAt': 0},
                  {'id': 8, 'fact': 'I am vegetarian', 'kind': 'preference', 'source': null,
                    'unconfirmed': false, 'createdAt': 0},
                ],
              }
            : {'instructions': []},
        postJson: (path, body) async {
          posted.add(path);
          return ok ? {'ok': true, 'confirmed': 1} : null;
        },
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Unconfirmed · from a notification'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Confirm'), findsOneWidget, reason: 'only on the unconfirmed one');

    ok = false;
    await tester.tap(find.widgetWithText(TextButton, 'Confirm'));
    await tester.pump();
    expect(find.textContaining('Unconfirmed · from a notification'), findsOneWidget, reason: 'a failure changes nothing');

    ok = true;
    await tester.tap(find.widgetWithText(TextButton, 'Confirm'));
    await tester.pump();
    expect(posted, ['/profile/memories/7/confirm', '/profile/memories/7/confirm']);
    expect(find.textContaining('Unconfirmed'), findsNothing);
    expect(find.widgetWithText(TextButton, 'Confirm'), findsNothing);
    await tester.pump(const Duration(seconds: 8));
  });
}
