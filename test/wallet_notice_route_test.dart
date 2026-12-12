import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/features/wallet/wallet_screen.dart' show WalletNav;

/// The server's plan-ending and running-low notices (kind "wallet",
/// src/billing/notices.js) open the Wallet: tapped from the tray, on a cold
/// start, and when shown by the app itself in the foreground.
void main() {
  test('the wallet payload is the server kind', () {
    expect(WalletNav.payload, 'wallet');
  });

  test('every way a notice is opened routes kind "wallet" to the Wallet', () {
    final push = File('lib/services/push_service.dart').readAsStringSync();
    expect("m.data['kind'] == 'wallet') unawaited(WalletNav.open())".allMatches(push).length, 2,
        reason: 'tapped and cold start');
    expect(push, contains("kind == 'wallet' ? WalletNav.payload"), reason: 'foreground banner');
    final shell = File('lib/shell/home_shell.dart').readAsStringSync();
    expect(shell, contains('if (what == WalletNav.payload) return WalletNav.open();'));
  });
}
