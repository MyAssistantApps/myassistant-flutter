import 'package:flutter/foundation.dart';

import '../../services/api_service.dart';

/// ─────────────────────────────────────────────────────────────────────────
///  THE WALLET (owner, 2026-11-28): credits for the month by plan, and
///  recharge packs for more. The server keeps the wallet and decides what
///  everything costs (backend src/billing/); the phone reads GET /wallet
///  and starts a recharge with POST /wallet/buy, which answers with the
///  payment page to open. Credits appear when the payment is confirmed to
///  the server, never because the phone says so.
///
///  `enabled: false` (the server's default) means there is no wallet yet:
///  the old plans screen is shown instead.
/// ─────────────────────────────────────────────────────────────────────────

class WalletPlan {
  const WalletPlan({required this.id, required this.name, required this.pricePaise, required this.credits,
      required this.freeDaily, required this.liveVoice, required this.blurb});
  final String id;
  final String name;
  final int pricePaise;
  final int credits;
  final int freeDaily;
  final bool liveVoice;
  final String blurb;

  static WalletPlan? fromJson(Object? v) {
    if (v is! Map || v['id'] == null) return null;
    return WalletPlan(
      id: '${v['id']}',
      name: '${v['name'] ?? v['id']}',
      pricePaise: _int(v['pricePaise']) ?? 0,
      credits: _int(v['credits']) ?? 0,
      freeDaily: _int(v['freeDaily']) ?? 0,
      liveVoice: v['liveVoice'] == true,
      blurb: '${v['blurb'] ?? ''}',
    );
  }
}

class WalletPack {
  const WalletPack({required this.id, required this.credits, required this.pricePaise});
  final String id;
  final int credits;
  final int pricePaise;

  static WalletPack? fromJson(Object? v) {
    if (v is! Map || v['id'] == null) return null;
    final credits = _int(v['credits']), price = _int(v['pricePaise']);
    if (credits == null || price == null) return null;
    return WalletPack(id: '${v['id']}', credits: credits, pricePaise: price);
  }
}

class WalletEntryRow {
  const WalletEntryRow({required this.at, required this.kind, required this.credits, required this.what});
  final DateTime? at;

  /// grant | purchase | spend
  final String kind;
  final int credits;
  final String what;

  static WalletEntryRow? fromJson(Object? v) {
    if (v is! Map) return null;
    final credits = _int(v['credits']);
    if (credits == null) return null;
    final at = _int(v['at']) ?? 0;
    return WalletEntryRow(
      at: at > 0 ? DateTime.fromMillisecondsSinceEpoch(at) : null,
      kind: '${v['kind'] ?? 'spend'}',
      credits: credits,
      what: '${v['what'] ?? ''}',
    );
  }
}

class WalletSummary {
  const WalletSummary({
    required this.enabled,
    this.enforced = false,
    this.canBuy = false,
    this.planId = 'free',
    this.planName = 'Free',
    this.periodEnd,
    this.free = 0,
    this.freeDaily = 0,
    this.monthly = 0,
    this.pack = 0,
    this.prices = const {},
    this.plans = const [],
    this.packs = const [],
    this.activity = const [],
  });

  static const off = WalletSummary(enabled: false);

  final bool enabled;

  /// The server refuses what the wallet cannot cover (otherwise it only counts).
  final bool enforced;

  /// Recharges are on sale on this server.
  final bool canBuy;
  final String planId;
  final String planName;
  final DateTime? periodEnd;
  final int free;
  final int freeDaily;
  final int monthly;
  final int pack;
  final Map<String, int> prices;
  final List<WalletPlan> plans;
  final List<WalletPack> packs;
  final List<WalletEntryRow> activity;

  int get total => free + monthly + pack;

  static WalletSummary fromJson(Map<String, dynamic> j) {
    if (j['enabled'] != true) return off;
    final plan = j['plan'] is Map ? j['plan'] as Map : const {};
    final c = j['credits'] is Map ? j['credits'] as Map : const {};
    final end = _int(plan['periodEnd']) ?? 0;
    List<T> list<T>(Object? v, T? Function(Object?) parse) =>
        [for (final x in (v is List ? v : const [])) parse(x)].whereType<T>().toList();
    return WalletSummary(
      enabled: true,
      enforced: j['enforced'] == true,
      canBuy: j['canBuy'] == true,
      planId: '${plan['id'] ?? 'free'}',
      planName: '${plan['name'] ?? 'Free'}',
      periodEnd: end > 0 ? DateTime.fromMillisecondsSinceEpoch(end) : null,
      free: _int(c['free']) ?? 0,
      freeDaily: _int(c['freeDaily']) ?? 0,
      monthly: _int(c['monthly']) ?? 0,
      pack: _int(c['pack']) ?? 0,
      prices: {
        if (j['prices'] is Map)
          for (final e in (j['prices'] as Map).entries)
            if (_int(e.value) != null) '${e.key}': _int(e.value)!,
      },
      plans: list(j['plans'], WalletPlan.fromJson),
      packs: list(j['packs'], WalletPack.fromJson),
      activity: list(j['activity'], WalletEntryRow.fromJson),
    );
  }
}

int? _int(Object? v) => v is int ? v : (v is num ? v.round() : int.tryParse('${v ?? ''}'));

class WalletService {
  WalletService();
  static final WalletService instance = WalletService();

  @visibleForTesting
  Future<Map<String, dynamic>?> Function(String path) getJson = ApiService.getJson;
  @visibleForTesting
  Future<Map<String, dynamic>?> Function(String path, Object body) send =
      (path, body) => ApiService.sendJson(path, body: body);

  final ValueNotifier<WalletSummary?> summary = ValueNotifier(null);

  Future<WalletSummary?> load() async {
    final j = await getJson('/wallet');
    if (j == null) return null;
    final s = WalletSummary.fromJson(j);
    summary.value = s;
    return s;
  }

  /// Starts a recharge. `url` is the payment page to open; otherwise
  /// `message` says why it could not start.
  Future<({String? url, String? message})> buy(String sku) async {
    final j = await send('/wallet/buy', {'sku': sku});
    if (j == null) {
      return (url: null, message: 'Unable to start the recharge. Please check your connection and try again.');
    }
    final url = j['url'];
    if (url is String && url.startsWith('https://')) return (url: url, message: null);
    final said = '${j['error'] ?? ''}'.trim();
    return (url: null, message: said.isEmpty ? 'The recharge could not be started. Please try again.' : said);
  }

  void reset() => summary.value = null;

  /// 12,500 — credits with Indian grouping.
  static String count(int n) {
    var digits = '${n.abs()}';
    var out = '';
    if (digits.length > 3) {
      out = ',${digits.substring(digits.length - 3)}';
      digits = digits.substring(0, digits.length - 3);
      while (digits.length > 2) {
        out = ',${digits.substring(digits.length - 2)}$out';
        digits = digits.substring(0, digits.length - 2);
      }
    }
    return '${n < 0 ? '-' : ''}$digits$out';
  }

  /// ₹199 — whole rupees unless there are paise.
  static String rupees(int paise) =>
      paise % 100 == 0 ? '₹${count(paise ~/ 100)}' : '₹${count(paise ~/ 100)}.${(paise % 100).toString().padLeft(2, '0')}';
}
