// The first minute (owner, 2026-12-02): registration is three steps, and
// what it used to ask up front is a Get Started card on Home. Also the
// consistency pass: one scale of text sizes and corner radii.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/services/contacts_consent.dart';
import 'package:myassistant/features/home/get_started_card.dart';
import 'package:myassistant/screens/auth/auth_screen.dart';
import 'package:myassistant/screens/auth/permissions_screen.dart';
import 'package:myassistant/services/assistant_identity.dart';
import 'package:myassistant/services/persona.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpCard(WidgetTester t, {required bool calling, List<String>? asked, String request = 'granted'}) async {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.625;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    home: Scaffold(
      body: GetStartedCard(
        callingGranted: () async => calling,
        requestCalling: () async => request,
        ask: (text) async => asked?.add(text),
      ),
    ),
  ));
  await t.pumpAndSettle();
}

void main() {
  setUp(() {
    AssistantIdentity.notifier.value = 'Zara';
    Persona.notifier.value = '';
  });
  tearDown(() {
    AssistantIdentity.notifier.value = AssistantIdentity.fallback;
    Persona.notifier.value = '';
  });

  test('the rows left to do, in order', () {
    expect(
        GetStarted.steps(fresh: true, reminderDone: false, callingGranted: false, professionChosen: false),
        ['reminder', 'calling', 'profession']);
    // Only a new account is offered the first reminder.
    expect(
        GetStarted.steps(fresh: false, reminderDone: false, callingGranted: false, professionChosen: true),
        ['calling']);
    expect(
        GetStarted.steps(fresh: true, reminderDone: true, callingGranted: true, professionChosen: true), isEmpty);
  });

  testWidgets('a new account sees three rows named after its assistant', (t) async {
    SharedPreferences.setMockInitialValues({GetStarted.freshKey: true});
    await pumpCard(t, calling: false);
    expect(find.text('GET STARTED WITH ZARA').evaluate().isNotEmpty || find.text('Get Started With Zara').evaluate().isNotEmpty, isTrue);
    expect(find.text('Set Your First Reminder'), findsOneWidget);
    expect(find.text('Let Zara Place Calls'), findsOneWidget);
    expect(find.text('Tell Zara What You Do'), findsOneWidget);
  });

  testWidgets('the first reminder is asked of the assistant once, then the row goes', (t) async {
    SharedPreferences.setMockInitialValues({GetStarted.freshKey: true});
    final asked = <String>[];
    await pumpCard(t, calling: true, asked: asked);
    await t.tap(find.text('Set Your First Reminder'));
    await t.pumpAndSettle();
    expect(asked, [GetStarted.reminderAsk]);
    expect(find.text('Set Your First Reminder'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(GetStarted.reminderDoneKey), isTrue);
  });

  testWidgets('allowing calls removes that row; nothing left hides the card', (t) async {
    SharedPreferences.setMockInitialValues({});
    Persona.notifier.value = 'personal';
    await pumpCard(t, calling: false);
    expect(find.text('Set Your First Reminder'), findsNothing, reason: 'not a new account');
    await t.tap(find.text('Let Zara Place Calls'));
    await t.pumpAndSettle();
    // The contact-upload disclosure comes first (Play User Data policy),
    // naming the user's own assistant.
    expect(find.text('Upload Your Contacts?'), findsOneWidget);
    expect(find.textContaining('Zara can upload'), findsOneWidget);
    await t.ensureVisible(find.text('Agree and Upload'));
    await t.pumpAndSettle();
    await t.tap(find.text('Agree and Upload'));
    await t.pumpAndSettle();
    expect(find.text('Let Zara Place Calls'), findsNothing);
    expect(find.byTooltip('Close'), findsNothing);
  });

  testWidgets('a refused permission keeps the row', (t) async {
    // Already answered the disclosure: straight to Android's prompt.
    SharedPreferences.setMockInitialValues({ContactsConsent.prefsKey: false});
    Persona.notifier.value = 'personal';
    await pumpCard(t, calling: false, request: 'denied');
    await t.tap(find.text('Let Zara Place Calls'));
    await t.pumpAndSettle();
    expect(find.text('Let Zara Place Calls'), findsOneWidget);
  });

  testWidgets('closing the card keeps it closed', (t) async {
    SharedPreferences.setMockInitialValues({GetStarted.freshKey: true});
    await pumpCard(t, calling: false);
    await t.tap(find.byTooltip('Close'));
    await t.pumpAndSettle();
    expect(find.text('Set Your First Reminder'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(GetStarted.dismissedKey), isTrue);
  });

  testWidgets('registration asks for the microphone only', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: PermissionsScreen(onDone: () {})));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Allow the Microphone'), findsOneWidget);
    expect(find.text('Allow Microphone'), findsOneWidget);
    for (final gone in ['Contacts', 'Phone', 'Camera', 'Location', 'Allow All', 'Recommended']) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
  });

  test("Google's mark is its four colours, leaving the opening", () {
    final colours = {for (final a in GoogleGPainter.arcs) a.$3};
    expect(colours, {0xFF4285F4, 0xFF34A853, 0xFFFBBC05, 0xFFEA4335});
    final swept = GoogleGPainter.arcs.fold<double>(0, (s, a) => s + a.$2);
    expect(swept, 315, reason: 'a 45 degree opening above the bar');
  });

  test('one scale: no half-point text sizes and no odd corner radii in lib/', () {
    const radii = {1, 2, 3, 4, 6, 8, 12, 16, 20, 24, 28, 32, 40, 100};
    final size = RegExp(r'fontSize: (\d+\.\d+)\b');
    final radius = RegExp(r'BorderRadius\.circular\((\d+(?:\.\d+)?)\)');
    final bad = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final s = f.readAsStringSync();
      for (final m in size.allMatches(s)) {
        bad.add('${f.path}: fontSize ${m.group(1)}');
      }
      for (final m in radius.allMatches(s)) {
        if (!radii.contains(num.parse(m.group(1)!))) bad.add('${f.path}: radius ${m.group(1)}');
      }
    }
    expect(bad, isEmpty,
        reason: 'Use a whole text size (NeonType) and a radius from the set '
            '(Neon.rSm 12, rMd 16, rLg 20, rCard 24, rXl 28).');
  });
}
