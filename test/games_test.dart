// The Games Hub (client, 2026-11-01): the games play to the end without an
// error, and Aira plays tic-tac-toe properly (wins, blocks) yet can lose.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/features/games/games.dart';
import 'package:myassistant/services/assistant_identity.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('tic-tac-toe knows a win, a draw and an open board', () {
    expect(ticWinner(['X', 'X', 'X', null, 'O', 'O', null, null, null]), 'X');
    expect(ticWinner(['X', 'O', 'X', 'X', 'O', 'O', 'O', 'X', 'X']), 'draw');
    expect(ticWinner(List.filled(9, null)), isNull);
  });

  test('Aira takes a win, blocks a loss, and takes the centre', () {
    final r = math.Random(1);
    expect(assistantMove(['O', 'O', null, 'X', 'X', null, null, null, null], r, slip: 0), 2, reason: 'win');
    expect(assistantMove(['X', 'X', null, null, 'O', null, null, null, null], r, slip: 0), 2, reason: 'block');
    expect(assistantMove(['X', null, null, null, null, null, null, null, null], r, slip: 0), 4, reason: 'centre');
  });

  testWidgets('tic-tac-toe names the opponent with the name the user chose', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    AssistantIdentity.notifier.value = 'Zara';
    addTearDown(() => AssistantIdentity.notifier.value = AssistantIdentity.fallback);
    await t.pumpWidget(const MaterialApp(home: TicTacToeScreen()));
    expect(find.text('Tic-Tac-Toe with Zara'), findsOneWidget);
    expect(find.text('Zara'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('memory pairs: every pair found ends the game', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: MemoryPairsScreen(seed: 7)));
    // The same deal the screen makes from seed 7.
    final deal = [for (var i = 0; i < 8; i++) ...[i, i]]..shuffle(math.Random(7));
    final tiles = find.descendant(of: find.byType(GridView), matching: find.byType(GestureDetector));
    expect(tiles, findsNWidgets(16));
    for (var v = 0; v < 8; v++) {
      final at = [for (var i = 0; i < 16; i++) if (deal[i] == v) i];
      await t.tap(tiles.at(at[0]));
      await t.pump();
      await t.tap(tiles.at(at[1]));
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pump(const Duration(seconds: 1));
    expect(find.text('All Pairs Found'), findsOneWidget);
    expect(find.textContaining('8 moves'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('quick maths: a round starts, scores and ends', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: QuickMathsScreen(seconds: 3, seed: 3)));
    await t.tap(find.text('Play Again'));
    await t.pump();
    expect(find.text('correct'), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
    await t.pump();
    expect(find.text('Time Up'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('tic-tac-toe: a game plays to its end', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: TicTacToeScreen(seed: 2)));
    for (var i = 0; i < 9; i++) {
      if (find.text('New Game').evaluate().isNotEmpty) break;
      final squares = find.bySemanticsLabel(RegExp(r'empty$'));
      if (squares.evaluate().isEmpty) break;
      await t.tap(squares.first);
      await t.pump(const Duration(milliseconds: 600));
    }
    expect(find.text('New Game'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('light trail: repeat the trail, then a wrong pad ends it', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: LightTrailScreen(seed: 3)));
    await t.tap(find.text('Play Again'));
    await t.pump(const Duration(seconds: 2));
    // The same trail the screen makes from seed 3.
    final r = math.Random(3);
    final first = r.nextInt(4);
    final second = r.nextInt(4);
    final pads = find.descendant(of: find.byType(GridView), matching: find.byType(GestureDetector));
    expect(pads, findsNWidgets(4));
    await t.tap(pads.at(first));
    await t.pump(const Duration(seconds: 3));
    expect(find.text('Your turn: 2 remaining'), findsOneWidget);
    await t.tap(pads.at((first + 1) % 4));
    await t.pumpAndSettle();
    expect(find.text('Trail Broken'), findsOneWidget);
    expect(find.text('You cleared 1 round.'), findsOneWidget);
    expect(second, inInclusiveRange(0, 3));
  });
}
