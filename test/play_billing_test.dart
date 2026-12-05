import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:myassistant/features/wallet/play_billing.dart';
import 'package:myassistant/features/wallet/wallet_service.dart';

PurchaseDetails purchase(String sku, String token) => PurchaseDetails(
      productID: sku,
      verificationData: PurchaseVerificationData(
          localVerificationData: '{}', serverVerificationData: token, source: 'google_play'),
      transactionDate: '0',
      status: PurchaseStatus.purchased,
    );

void main() {
  final billing = PlayBilling.instance;

  test('a purchase is sent to the server with its token, and credited', () async {
    Object? sent;
    var refreshed = false;
    billing.send = (path, body) async {
      expect(path, '/wallet/play');
      sent = body;
      return {'ok': true, 'credited': true};
    };
    billing.onCredited = () => refreshed = true;
    expect(await billing.redeem(purchase('pack_5000', 'tok-1')), isNull);
    expect(sent, {'productId': 'pack_5000', 'purchaseToken': 'tok-1'});
    expect(refreshed, isTrue);
  });

  test('the server refusing a purchase shows its reason', () async {
    billing.send = (path, body) async => {'error': 'This purchase belongs to another account.', 'rejected': true};
    expect(await billing.redeem(purchase('plus', 'tok-2')), 'This purchase belongs to another account.');
  });

  test('no answer leaves the purchase for a retry and says so', () async {
    billing.send = (path, body) async => null;
    expect(await billing.redeem(purchase('plus', 'tok-3')), contains('added automatically'));
  });

  test('the wallet knows whether this server confirms Play purchases', () {
    expect(WalletSummary.fromJson({'enabled': true, 'playBilling': true}).playBilling, isTrue);
    expect(WalletSummary.fromJson({'enabled': true}).playBilling, isFalse);
  });
}
