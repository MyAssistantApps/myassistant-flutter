import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../../core/log.dart';
import '../../services/api_service.dart';

/// GOOGLE PLAY BILLING (2026-12-03). The Play build may not sell digital
/// goods through our own payment page, so plans and packs are bought here.
///
/// Every product is a one-time, consumable product whose id is the server's
/// sku (plus, pro, professional, pack_1000, pack_5000, pack_10000). Play
/// takes the payment; the server checks the token with Google, adds the
/// credits once and consumes the purchase (POST /wallet/play,
/// billing/play.js). The account id rides along as Play's obfuscated
/// account id, so a token cannot be redeemed by another account.
///
/// A purchase that is still unconfirmed when the app closes (a pending UPI
/// payment, a lost connection) is delivered again on the next listen, and
/// the server's answer is idempotent, so nothing is lost or doubled.
class PlayBilling {
  PlayBilling._();
  static final PlayBilling instance = PlayBilling._();

  @visibleForTesting
  InAppPurchase Function() store = () => InAppPurchase.instance;

  @visibleForTesting
  Future<Map<String, dynamic>?> Function(String path, Object body) send =
      (path, body) => ApiService.sendJson(path, body: body);

  /// Called after the server confirmed a purchase, to refresh the wallet.
  VoidCallback? onCredited;

  StreamSubscription<List<PurchaseDetails>>? _sub;
  Completer<String?>? _waiting;

  /// Starts listening for purchase updates (and redelivered unfinished
  /// ones). Safe to call more than once.
  void listen() {
    if (_sub != null) return;
    try {
      _sub = store().purchaseStream.listen(_onUpdates,
          onError: (Object e) => AppLog.add('play', 'purchase stream: $e'));
    } catch (e) {
      AppLog.add('play', 'billing unavailable: $e');
    }
  }

  /// Buys [sku] for the signed-in account [userId]. Resolves to null when
  /// the credits were added, otherwise to a sentence for the user.
  Future<String?> buy(String sku, {required int userId}) async {
    if (_waiting != null) return 'A purchase is already in progress.';
    try {
      final iap = store();
      if (!await iap.isAvailable()) {
        return 'Google Play is not available on this phone. Please check that the Play Store is installed and signed in.';
      }
      final r = await iap.queryProductDetails({sku});
      if (r.productDetails.isEmpty) {
        return 'This plan is not available on Google Play yet. Please try again later.';
      }
      listen();
      final waiting = _waiting = Completer<String?>();
      final started = await iap.buyConsumable(
        purchaseParam: PurchaseParam(
            productDetails: r.productDetails.first,
            applicationUserName: '$userId'),
        // The server consumes it once the credits are added.
        autoConsume: false,
      );
      if (!started) {
        _waiting = null;
        return 'The purchase could not be started. Please try again.';
      }
      return await waiting.future.timeout(const Duration(minutes: 10),
          onTimeout: () => 'Your purchase is still being confirmed. Your credits appear in the wallet as soon as Google Play confirms it.');
    } catch (e) {
      AppLog.add('play', 'buy $sku: $e');
      return 'The purchase could not be completed. Please try again.';
    } finally {
      _waiting = null;
    }
  }

  void _finish(String? message) {
    final w = _waiting;
    if (w != null && !w.isCompleted) w.complete(message);
  }

  Future<void> _onUpdates(List<PurchaseDetails> updates) async {
    for (final p in updates) {
      switch (p.status) {
        case PurchaseStatus.pending:
          AppLog.add('play', '${p.productID} pending');
          _finish('Your payment is pending. Your credits appear in the wallet as soon as Google Play confirms it.');
        case PurchaseStatus.canceled:
          _finish('The purchase was cancelled.');
        case PurchaseStatus.error:
          AppLog.add('play', '${p.productID} error: ${p.error?.code}');
          _finish('The purchase could not be completed. Please try again.');
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          _finish(await redeem(p));
      }
    }
  }

  /// Sends one purchase to the server. Null when it is credited (now or
  /// before); otherwise the reason, and the purchase is left for a retry.
  @visibleForTesting
  Future<String?> redeem(PurchaseDetails p) async {
    final j = await send('/wallet/play', {
      'productId': p.productID,
      'purchaseToken': p.verificationData.serverVerificationData,
    });
    if (j == null) {
      return 'Your payment was received, but the credits could not be added yet. They are added automatically the next time you open the wallet.';
    }
    if (j['ok'] == true) {
      if (p.pendingCompletePurchase) {
        try {
          await store().completePurchase(p);
        } catch (e) {
          AppLog.add('play', 'complete ${p.productID}: $e');
        }
      }
      onCredited?.call();
      return null;
    }
    final said = '${j['error'] ?? ''}'.trim();
    return said.isEmpty ? 'The purchase could not be confirmed. Please try again.' : said;
  }
}
