import 'package:flutter/foundation.dart';

import '../../services/api_service.dart';

/// ─────────────────────────────────────────────────────────────────────────
///  OFFERS FOR YOU (owner, 2026-12-07: "just personal things is enough",
///  "everything should be automated"). The server (backend src/offers)
///  decides everything; the phone shows it:
///   - Partner Offers picked for this person, each for one thing they want
///     ("Running Shoes on Myntra"), learned automatically from what they
///     ask the assistant and add to their shopping list;
///   - their interests, each deletable;
///   - one switch, on by default.
///  Every offer opens through /go/<store>?url=<search>, so the server adds
///  the tracking and the store never learns who the user is.
/// ─────────────────────────────────────────────────────────────────────────

int? _int(Object? v) => v is int ? v : (v is num ? v.round() : int.tryParse('${v ?? ''}'));

/// One store an item can be bought at: a search for it there, opened
/// through /go so our affiliate tracking is added on the server.
class OfferStore {
  const OfferStore({required this.id, required this.name, this.color = '', this.target = '', this.cashback = false});
  final String id;
  final String name;
  final String color;
  final String target;
  final bool cashback;

  static OfferStore? fromJson(Object? v) {
    if (v is! Map || v['id'] == null) return null;
    return OfferStore(
      id: '${v['id']}',
      name: '${v['name'] ?? v['id']}',
      color: '${v['color'] ?? ''}',
      target: '${v['target'] ?? ''}',
      cashback: v['cashback'] == true,
    );
  }

  String get goPath => target.isEmpty ? '/go/$id' : '/go/$id?url=${Uri.encodeQueryComponent(target)}';
}

class PartnerOffer {
  const PartnerOffer({
    required this.key,
    required this.label,
    required this.title,
    required this.body,
    required this.reason,
    required this.cashback,
    required this.merchantId,
    required this.merchantName,
    this.merchantColor = '',
    this.topic = '',
    this.target = '',
    this.image = '',
    this.query = '',
    this.stores = const [],
    this.gender = 'u',
    this.action = '',
  });
  final String key;

  /// Who the pick is for: 'm' (men's), 'f' (women's) or 'u' (anyone).
  final String gender;

  /// 'set_gender': the card asks the user to set their gender instead of
  /// opening a store.
  final String action;
  bool get asksForGender => action == 'set_gender';

  /// Always shown on the card ("Partner Offer").
  final String label;

  /// The thing itself: "Running Shoes".
  final String title;

  /// Where: "On Myntra".
  final String body;

  /// Why it is shown: "Because you mentioned running shoes."
  final String reason;
  final bool cashback;
  final String merchantId;
  final String merchantName;

  /// The store's own colour ("#FF3F6C"), from the server.
  final String merchantColor;
  final String topic;

  /// A search for this item on the store's site; empty opens its home page.
  final String target;

  /// A photo of the item on our server ('/offer-img/<hash>.jpg'); empty
  /// until the server has made it.
  final String image;

  /// The words searched at each store ("watches for men").
  final String query;

  /// Where it can be bought, best first; the first is [merchantId].
  final List<OfferStore> stores;

  /// The photo's full address, or null when there is none.
  String? get imageUrl => image.startsWith('/') ? '${ApiService.baseUrl}$image' : null;

  static PartnerOffer? fromJson(Object? v) {
    if (v is! Map || v['key'] == null) return null;
    final action = '${v['action'] ?? ''}';
    // A product needs a store; the card that asks for the gender has none.
    if (action != 'set_gender' && (v['merchant'] is! Map || (v['merchant'] as Map)['id'] == null)) return null;
    final m = v['merchant'] is Map ? v['merchant'] as Map : const {};
    final label = '${v['label'] ?? ''}'.trim();
    return PartnerOffer(
      key: '${v['key']}',
      // Never shown without a label, whatever the server sent.
      label: label.isEmpty ? 'Partner Offer' : label,
      title: '${v['title'] ?? m['name'] ?? ''}',
      body: '${v['body'] ?? ''}',
      reason: '${v['reason'] ?? ''}',
      cashback: v['cashback'] == true,
      merchantId: '${m['id'] ?? ''}',
      merchantName: '${m['name'] ?? m['id']}',
      merchantColor: '${m['color'] ?? ''}',
      topic: '${v['topic'] ?? ''}',
      target: '${v['target'] ?? ''}',
      image: '${v['image'] ?? ''}',
      query: '${v['query'] ?? ''}',
      stores: [for (final x in (v['stores'] is List ? v['stores'] as List : const [])) OfferStore.fromJson(x)]
          .whereType<OfferStore>()
          .toList(),
      gender: const {'m', 'f', 'u'}.contains(v['gender']) ? '${v['gender']}' : 'u',
      action: action,
    );
  }

  /// The path that returns this offer's tracked link.
  String get goPath =>
      target.isEmpty ? '/go/$merchantId' : '/go/$merchantId?url=${Uri.encodeQueryComponent(target)}';
}

class OfferInterest {
  const OfferInterest({required this.id, required this.topic, required this.topicName, required this.detail, this.source = 'you'});
  final int id;
  final String topic;
  final String topicName;
  final String detail;

  /// 'auto' (learned), 'assistant' (saved when asked) or 'you'.
  final String source;

  String get label => detail.isEmpty ? topicName : detail;

  static OfferInterest? fromJson(Object? v) {
    if (v is! Map) return null;
    final id = _int(v['id']);
    if (id == null) return null;
    return OfferInterest(
      id: id,
      topic: '${v['topic'] ?? ''}',
      topicName: '${v['topicName'] ?? v['topic'] ?? ''}',
      detail: '${v['detail'] ?? ''}',
      source: '${v['source'] ?? 'you'}',
    );
  }
}

class OffersSummary {
  const OffersSummary({
    required this.personal,
    required this.noticeVersion,
    required this.offers,
    required this.interests,
  });

  /// On unless the user turned it off (the server's default is on).
  final bool personal;
  final String noticeVersion;
  final List<PartnerOffer> offers;
  final List<OfferInterest> interests;

  static OffersSummary fromJson(Map<String, dynamic> j) {
    final c = j['consent'] is Map ? j['consent'] as Map : const {};
    final n = j['notice'] is Map ? j['notice'] as Map : const {};
    List<T> list<T>(Object? v, T? Function(Object?) parse) =>
        [for (final x in (v is List ? v : const [])) parse(x)].whereType<T>().toList();
    return OffersSummary(
      personal: c['personal'] != false,
      noticeVersion: '${n['version'] ?? ''}',
      offers: list(j['offers'], PartnerOffer.fromJson),
      interests: list(j['interests'], OfferInterest.fromJson),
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

  /// The last summary loaded: Home's cards and the Offers screen share it.
  final ValueNotifier<OffersSummary?> current = ValueNotifier<OffersSummary?>(null);
  DateTime? _loadedAt;

  Future<OffersSummary?> load() async {
    final j = await getJson('/offers');
    if (j == null) return null;
    final s = OffersSummary.fromJson(j);
    current.value = s;
    _loadedAt = DateTime.now();
    return s;
  }

  /// Loads when nothing is held or it is older than [maxAge] (Home calls
  /// this on every build; it costs nothing when fresh).
  Future<void> ensureFresh({Duration maxAge = const Duration(minutes: 10)}) async {
    final at = _loadedAt;
    if (at != null && DateTime.now().difference(at) < maxAge) return;
    _loadedAt = DateTime.now(); // one request at a time
    if (await load() == null) _loadedAt = null;
  }

  /// Null on success, else words to show.
  Future<String?> setPersonal(bool on, {required String noticeVersion}) async {
    final j = await send('/offers/consent', 'PUT', {'on': on, 'noticeVersion': noticeVersion, 'source': 'offers_screen'});
    if (j == null) return 'Your choice could not be saved. Please check your connection and try again.';
    if (j['personal'] == on) {
      await load();
      return null;
    }
    final said = '${j['error'] ?? ''}'.trim();
    return said.isEmpty ? 'Your choice could not be saved. Please try again.' : said;
  }

  Future<bool> removeInterest(int id) async {
    final ok = (await delete('/offers/interests/$id'))?['ok'] == true;
    if (ok) await load();
    return ok;
  }
}
