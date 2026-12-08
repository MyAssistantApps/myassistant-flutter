import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/api_service.dart';

const _intent = MethodChannel('hari/intent');

/// OPEN A PARTNER'S OWN APP (2026-11-13: "open the app if it is installed,
/// else the Play Store"). [pkg] is its Android package, from GET /go.
///
/// Installed → the app opens. Not installed → its Play Store page. Either
/// way GET /go/:id is still called, so the click is counted on the server.
/// Returns false when there is no [pkg] (the caller opens the website).
///
/// A PARTNER THAT EARNS CASHBACK IS NEVER OPENED THIS WAY (2026-11-27).
/// A purchase is tracked only when the user arrives through the partner's
/// link from GET /go/:id, which carries the click's own id; launching the
/// installed app directly skips that link, and the purchase would earn the
/// user nothing. [opensInstalledAppFirst] is the one place that decides.
///
/// NOR IS ONE THAT EARNS US COMMISSION (owner, 2026-12-03). [earns] is
/// GET /go's "earns": the partner's link carries our affiliate tracking.
/// Opening the installed app directly skipped it, so a purchase earned
/// nothing even with cashback switched off.
bool opensInstalledAppFirst(
        {required String? pkg, required bool cashback, bool earns = false}) =>
    !cashback && !earns && pkg != null && pkg.isNotEmpty;

Future<bool> openPartnerApp(String id, String? pkg) async {
  if (pkg == null || pkg.isEmpty) return false;
  // Count the click; the link itself is not needed here.
  ApiService.getJson('/go/$id').ignore();
  try {
    // Exact package only (name ''), so a lookalike label can never win.
    final opened =
        await _intent.invokeMethod<String>('launchApp', {'name': '', 'pkg': pkg});
    if (opened != null && opened.isNotEmpty) return true;
  } catch (_) {}
  final market = Uri.parse('market://details?id=$pkg');
  if (await launchUrl(market, mode: LaunchMode.externalApplication)) return true;
  return launchUrl(
      Uri.parse('https://play.google.com/store/apps/details?id=$pkg'),
      mode: LaunchMode.externalApplication);
}

/// Opens a partner through its tracked link (GET /go/:id). False when the
/// link could not be fetched or opened.
Future<bool> openPartnerLink(String id) => openTrackedPath('/go/$id');

/// Opens the link a /go path returns: '/go/myntra?url=<a search>' lands on
/// that search at Myntra with our tracking (Offers for You, 2026-12-07).
Future<bool> openTrackedPath(String path) async {
  final j = await ApiService.getJson(path);
  final url = j?['url'] as String?;
  if (url == null || url.isEmpty) return false;
  return launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
}

/// ─────────────────────────────────────────────────────────────────────────
///  ANY STORE LINK THROUGH OUR TRACKING (owner, 2026-12-08). Price compare
///  builds a store's own search or product link on the phone; opened as is
///  (in the shop browser, or in the store's app), a purchase earned us
///  nothing and was never matched to the user. POST /shopping/track returns
///  the link with our affiliate tracking when it is on a partner we earn on
///  (the click counted on the server), and that link opens OUTSIDE the
///  app: never the store's app by package (that skips the redirect), never
///  the in-app browser (Amazon forbids it; networks track best outside).
/// ─────────────────────────────────────────────────────────────────────────

/// The tracked link in a POST /shopping/track reply, or null when the link
/// is not tracked (or the reply is missing or malformed: an older server).
String? trackedUrlOf(Map<String, dynamic>? reply) {
  if (reply == null || reply['tracked'] != true) return null;
  final url = reply['url'];
  if (url is! String) return null;
  final u = Uri.tryParse(url);
  return u != null && u.scheme == 'https' && u.host.isNotEmpty ? url : null;
}

/// Asks the server for [url]'s tracked form (tests swap it).
@visibleForTesting
Future<Map<String, dynamic>?> Function(String url) trackLookup = (url) =>
    ApiService.postJson('/shopping/track', {'url': url}, timeout: const Duration(seconds: 5));

/// Opens a tracked link outside the app (tests swap it).
@visibleForTesting
Future<bool> Function(String url) trackedOpener =
    (url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

/// Opens [url] through our tracking when we earn on it. True when it was
/// opened that way; false when it is not tracked (or could not be opened),
/// so the caller opens [url] its usual way.
Future<bool> openIfTracked(String url) async {
  final u = Uri.tryParse(url);
  if (u == null || u.scheme != 'https') return false;
  final tracked = trackedUrlOf(await trackLookup(url));
  if (tracked == null) return false;
  try {
    return await trackedOpener(tracked);
  } catch (_) {
    return false;
  }
}
