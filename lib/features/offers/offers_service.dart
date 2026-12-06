import 'package:flutter/foundation.dart';

import '../../services/api_service.dart';

/// ─────────────────────────────────────────────────────────────────────────
///  OFFERS & SAVINGS (owner, 2026-12-06). The server (backend src/offers)
///  decides everything; the phone shows it:
///   - the guide: every way the app saves or earns the user money;
///   - Partner Offers, each labelled, matched on the server;
///   - Personalised Offers: off until the user says yes to the notice the
///     server sends (its version is recorded as proof);
///   - What We Know About You: every interest used, each deletable.
///  No interest is ever sent to a store: offers open through /go/<store>.
/// ─────────────────────────────────────────────────────────────────────────

int? _int(Object? v) => v is int ? v : (v is num ? v.round() : int.tryParse('${v ?? ''}'));

class OfferAction {
  const OfferAction({required this.kind, required this.target});
  final String kind; // screen | ask
  final String target;

  static OfferAction fromJson(Object? v) {
    final m = v is Map ? v : const {};
    return OfferAction(kind: '${m['kind'] ?? 'ask'}', target: '${m['target'] ?? ''}');
  }
}

class OfferGuideItem {
  const OfferGuideItem(
      {required this.id, required this.icon, required this.title, required this.body, required this.trySaying, required this.action});
  final String id;
  final String icon;
  final String title;
  final String body;
  final String trySaying;
  final OfferAction action;

  static OfferGuideItem? fromJson(Object? v) {
    if (v is! Map || v['id'] == null || v['title'] == null) return null;
    return OfferGuideItem(
      id: '${v['id']}',
      icon: '${v['icon'] ?? ''}',
      title: '${v['title']}',
      body: '${v['body'] ?? ''}',
      trySaying: '${v['trySaying'] ?? ''}',
      action: OfferAction.fromJson(v['action']),
    );
  }
}

class PartnerOffer {
  const PartnerOffer({
    required this.key,
    required this.label,
    required this.title,
    required this.body,
    required this.reason,
    required this.personal,
    required this.cashback,
    required this.merchantId,
    required this.merchantName,
  });
  final String key;

  /// Always shown on the card ("Partner Offer").
  final String label;
  final String title;
  final String body;

  /// Why this offer is shown ("Ravi's birthday is in 2 days"); empty when general.
  final String reason;
  final bool personal;
  final bool cashback;
  final String merchantId;
  final String merchantName;

  static PartnerOffer? fromJson(Object? v) {
    if (v is! Map || v['key'] == null || v['merchant'] is! Map) return null;
    final m = v['merchant'] as Map;
    if (m['id'] == null) return null;
    final label = '${v['label'] ?? ''}'.trim();
    return PartnerOffer(
      key: '${v['key']}',
      // Never shown without a label, whatever the server sent.
      label: label.isEmpty ? 'Partner Offer' : label,
      title: '${v['title'] ?? m['name'] ?? ''}',
      body: '${v['body'] ?? ''}',
      reason: '${v['reason'] ?? ''}',
      personal: v['personal'] == true,
      cashback: v['cashback'] == true,
      merchantId: '${m['id']}',
      merchantName: '${m['name'] ?? m['id']}',
    );
  }
}

class OfferInterest {
  const OfferInterest(
      {required this.id, required this.topic, required this.topicName, required this.detail, required this.byAssistant, this.at});
  final int id;
  final String topic;
  final String topicName;
  final String detail;

  /// Saved by the assistant when the user asked it to, else added by the user.
  final bool byAssistant;
  final DateTime? at;

  String get label => detail.isEmpty ? topicName : '$detail ($topicName)';

  static OfferInterest? fromJson(Object? v) {
    if (v is! Map) return null;
    final id = _int(v['id']);
    if (id == null) return null;
    final at = _int(v['at']) ?? 0;
    return OfferInterest(
      id: id,
      topic: '${v['topic'] ?? ''}',
      topicName: '${v['topicName'] ?? v['topic'] ?? ''}',
      detail: '${v['detail'] ?? ''}',
      byAssistant: v['source'] == 'assistant',
      at: at > 0 ? DateTime.fromMillisecondsSinceEpoch(at) : null,
    );
  }
}

class OffersNotice {
  const OffersNotice({required this.version, required this.title, required this.body});
  final String version;
  final String title;
  final String body;
}

class OffersSummary {
  const OffersSummary({
    required this.personal,
    required this.notice,
    required this.guide,
    required this.offers,
    required this.topics,
  });

  /// true / false, or null when the user was never asked.
  final bool? personal;
  final OffersNotice notice;
  final List<OfferGuideItem> guide;
  final List<PartnerOffer> offers;

  /// (id, name) of every topic an interest may use.
  final List<(String, String)> topics;

  bool get personalOn => personal == true;

  static OffersSummary fromJson(Map<String, dynamic> j) {
    final c = j['consent'] is Map ? j['consent'] as Map : const {};
    final n = j['notice'] is Map ? j['notice'] as Map : const {};
    List<T> list<T>(Object? v, T? Function(Object?) parse) =>
        [for (final x in (v is List ? v : const [])) parse(x)].whereType<T>().toList();
    return OffersSummary(
      personal: c['personal'] is bool ? c['personal'] as bool : null,
      notice: OffersNotice(
        version: '${n['version'] ?? ''}',
        title: '${n['title'] ?? 'Personalised Offers'}',
        body: '${n['body'] ?? ''}',
      ),
      guide: list(j['guide'], OfferGuideItem.fromJson),
      offers: list(j['offers'], PartnerOffer.fromJson),
      topics: [
        for (final t in (j['topics'] is List ? j['topics'] as List : const []))
          if (t is Map && t['id'] != null) ('${t['id']}', '${t['name'] ?? t['id']}'),
      ],
    );
  }
}

class OffersService {
  OffersService();
  static final OffersService instance = OffersService();

  @visibleForTesting
  Future<Map<String, dynamic>?> Function(String path) getJson = ApiService.getJson;
  @visibleForTesting
  Future<Map<String, dynamic>?> Function(String path, String method, Object body) send =
      (path, method, body) => ApiService.sendJson(path, method: method, body: body);
  @visibleForTesting
  Future<Map<String, dynamic>?> Function(String path) delete = ApiService.deleteJson;

  Future<OffersSummary?> load() async {
    final j = await getJson('/offers');
    return j == null ? null : OffersSummary.fromJson(j);
  }

  /// Records the user's choice against the notice they saw. Null on success,
  /// else words to show.
  Future<String?> setPersonal(bool on, {required String noticeVersion}) async {
    final j = await send('/offers/consent', 'PUT', {'on': on, 'noticeVersion': noticeVersion, 'source': 'offers_screen'});
    if (j == null) return 'Your choice could not be saved. Please check your connection and try again.';
    if (j['personal'] == on) return null;
    final said = '${j['error'] ?? ''}'.trim();
    return said.isEmpty ? 'Your choice could not be saved. Please try again.' : said;
  }

  Future<List<OfferInterest>?> interests() async {
    final j = await getJson('/offers/interests');
    if (j == null) return null;
    return [for (final x in (j['interests'] is List ? j['interests'] as List : const [])) OfferInterest.fromJson(x)]
        .whereType<OfferInterest>()
        .toList();
  }

  /// Null on success, else words to show (the server's own when it refused).
  Future<String?> addInterest(String topic, String detail) async {
    final j = await send('/offers/interests', 'POST', {'topic': topic, 'detail': detail.trim()});
    if (j == null) return 'The interest could not be saved. Please check your connection and try again.';
    if (j['interest'] is Map) return null;
    final said = '${j['error'] ?? ''}'.trim();
    return said.isEmpty ? 'The interest could not be saved. Please try again.' : said;
  }

  Future<bool> removeInterest(int id) async => (await delete('/offers/interests/$id'))?['ok'] == true;

  Future<bool> clearInterests() async => (await delete('/offers/interests'))?['ok'] == true;
}
