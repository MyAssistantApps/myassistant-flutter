// YOUR NAME (2026-12-14): the user's own name, changed in Settings.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/screens/your_name_sheet.dart';

Future<String?> _open(WidgetTester tester, Widget sheet) async {
  String? result;
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () async {
            result = await showModalBottomSheet<String>(context: context, isScrollControlled: true, builder: (_) => sheet);
          },
          child: const Text('open'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return result;
}

void main() {
  test('names in any script are fine; digits and symbols are not', () {
    expect(YourNameSheet.problemWithForTest('Asha Rao'), isNull);
    expect(YourNameSheet.problemWithForTest('ಆಶಾ'), isNull);
    expect(YourNameSheet.problemWithForTest("D'Souza-Pinto"), isNull);
    expect(YourNameSheet.problemWithForTest('A'), isNotNull);
    expect(YourNameSheet.problemWithForTest('Asha99'), isNotNull);
    expect(YourNameSheet.problemWithForTest('asha@x'), isNotNull);
    expect(YourNameSheet.problemWithForTest(''), isNull, reason: 'empty only disables Save');
  });

  testWidgets('the name is saved through the server, tidied', (tester) async {
    final sent = <String>[];
    await _open(tester, YourNameSheet(initial: 'Asha', save: (n) async {
      sent.add(n);
      return {'user': {'name': n}};
    }));
    await tester.enterText(find.byType(TextField), '  Asha   Rao ');
    await tester.pump();
    await tester.tap(find.text('Save Name'));
    await tester.pumpAndSettle();
    expect(sent, ['Asha Rao']);
    expect(find.byType(YourNameSheet), findsNothing);
  });

  testWidgets('when it cannot be saved, the sheet says so and stays', (tester) async {
    await _open(tester, YourNameSheet(initial: 'Asha', save: (n) async => null));
    await tester.enterText(find.byType(TextField), 'Asha Rao');
    await tester.pump();
    await tester.tap(find.text('Save Name'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Unable to save your name'), findsOneWidget);
    expect(find.byType(YourNameSheet), findsOneWidget);
  });
}
