import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/apple_kit.dart';
import '../../design/neon_tokens.dart';
import '../../design/neon_widgets.dart';
import '../../screens/listing/nearby_pros_screen.dart';
import '../../services/app_feedback.dart';
import '../../widgets/neon_cards.dart';
import '../assistant/state/assistant_engine.dart';
import '../cashback/cashback_screen.dart';
import '../home/partner_app.dart';
import '../home/services_screen.dart';
import '../pricecompare/price_compare_screen.dart';
import '../wallet/wallet_screen.dart';
import 'interests_screen.dart';
import 'offers_service.dart';

/// ─────────────────────────────────────────────────────────────────────────
///  OFFERS & SAVINGS (owner, 2026-12-06): "as a normal user they might be
///  able to know that this many features are available".
///
///  In order: the Personalised Offers switch (off until the user agrees to
///  the server's notice), Partner Offers (each labelled), every way the app
///  saves money with what to say, and What We Know About You.
/// ─────────────────────────────────────────────────────────────────────────
class OffersScreen extends StatefulWidget {
  const OffersScreen({super.key, this.service, this.openStore, this.ask, this.open});
  final OffersService? service;

  /// Test seams: open a partner's tracked link, hand words to the assistant,
  /// and push a screen.
  final Future<bool> Function(String merchantId)? openStore;
  final Future<void> Function(String request)? ask;
  final void Function(BuildContext context, Widget page)? open;

  @override
  State<OffersScreen> createState() => _OffersScreenState();
}

class _OffersScreenState extends State<OffersScreen> {
  OffersService get _service => widget.service ?? OffersService.instance;
  OffersSummary? _s;
  bool _failed = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await _service.load();
    if (!mounted) return;
    setState(() {
      _failed = s == null && _s == null;
      if (s != null) _s = s;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return NeonScaffold(
      appBar: appleAppBar(context, 'Offers & Savings'),
      body: s == null
          ? (_failed
              ? NeonErrorState(
                  message: 'Unable to Load Offers',
                  onRetry: () {
                    setState(() => _failed = false);
                    _load();
                  })
              : const Center(child: NeonLoader.inline(size: 28, semanticLabel: 'Loading')))
          : RefreshIndicator(onRefresh: _load, child: _body(s)),
    );
  }

  Widget _body(OffersSummary s) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 8, 16, 28 + MediaQuery.paddingOf(context).bottom),
        children: [
          _consentCard(s),
          if (s.offers.isNotEmpty) ...[
            GroupLabel(s.personalOn ? 'Partner Offers for You' : 'Partner Offers'),
            for (final o in s.offers) _offerCard(o),
          ],
          if (s.guide.isNotEmpty) ...[
            const GroupLabel('Ways to Save With the App'),
            GroupedCard(children: [for (final g in s.guide) _guideRow(g)]),
          ],
          const GroupLabel('Your Data'),
          GroupedCard(children: [
            AppleRow(
              leading: Icon(Icons.manage_search_rounded, color: Neon.violet),
              title: 'What We Know About You',
              subtitle: 'See and delete everything used for offers',
              trailing: Icon(Icons.chevron_right_rounded, color: Neon.textLo),
              onTap: () => _openInterests(s),
            ),
          ]),
          const SizedBox(height: 18),
          Text(
              'Offers marked Partner Offer may earn us a commission at no extra cost to you. '
              'Stores never receive your name, number or interests.',
              style: TextStyle(color: Neon.textDim, fontSize: 12, height: 1.45)),
        ],
      );

  Widget _consentCard(OffersSummary s) => GlassCard(
        glow: s.personalOn ? Neon.violet : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(s.notice.title,
                  style: NeonType.manrope(16, FontWeight.w700).copyWith(color: Neon.textHi)),
            ),
            Switch(
              value: s.personalOn,
              onChanged: _saving ? null : (v) => _setPersonal(s, v),
            ),
          ]),
          const SizedBox(height: 4),
          Text(
              s.personalOn
                  ? 'On. Offers are picked for your interests and upcoming birthdays, on our servers only.'
                  : 'Off. Everyone sees the same partner stores and nothing about you is used.',
              style: TextStyle(color: Neon.textLo, fontSize: 13, height: 1.4)),
        ]),
      );

  /// Turning on needs a clear yes to the notice; turning off says what goes.
  Future<void> _setPersonal(OffersSummary s, bool on) async {
    HapticFeedback.selectionClick();
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(on ? 'Turn On ${s.notice.title}?' : 'Turn Off ${s.notice.title}?'),
        content: SingleChildScrollView(
          child: Text(on
              ? s.notice.body
              : 'Your offer interests will be deleted straight away, and offers will no longer be picked for you.'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Not Now')),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: Text(on ? 'Turn On' : 'Turn Off')),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _saving = true);
    final err = await _service.setPersonal(on, noticeVersion: s.notice.version);
    if (!mounted) return;
    setState(() => _saving = false);
    if (err != null) {
      AppFeedback.show(err, context: context, tone: FeedbackTone.error);
      return;
    }
    AppFeedback.show(on ? 'Personalised Offers is on.' : 'Personalised Offers is off and your interests were deleted.',
        context: context, tone: FeedbackTone.success);
    await _load();
  }

  Widget _chip(String text, {bool strong = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
            color: strong ? Neon.violet.withValues(alpha: 0.16) : Neon.surfaceHigh,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: Neon.line)),
        child: Text(text, style: NeonType.manrope(11, FontWeight.w700).copyWith(color: Neon.textHi)),
      );

  Widget _offerCard(PartnerOffer o) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _openOffer(o),
            child: GlassCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, runSpacing: 4, children: [
              _chip(o.label, strong: true),
              if (o.cashback) _chip('Cashback'),
            ]),
            const SizedBox(height: 8),
            Text(o.title, style: NeonType.manrope(16, FontWeight.w700).copyWith(color: Neon.textHi)),
            if (o.body.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(o.body, style: TextStyle(color: Neon.textLo, fontSize: 13, height: 1.4)),
            ],
            if (o.reason.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Why you see this: ${o.reason}', style: TextStyle(color: Neon.textDim, fontSize: 12, height: 1.4)),
            ],
          ]),
            ),
          ),
        ),
      );

  Future<void> _openOffer(PartnerOffer o) async {
    HapticFeedback.selectionClick();
    final ok = await (widget.openStore ?? openPartnerLink)(o.merchantId);
    if (!ok && mounted) {
      AppFeedback.show('Unable to open ${o.merchantName}. Please try again.', context: context, tone: FeedbackTone.error);
    }
  }

  static IconData _icon(String name) => switch (name) {
        'savings' => Icons.savings_rounded,
        'compare' => Icons.compare_arrows_rounded,
        'gift' => Icons.card_giftcard_rounded,
        'travel' => Icons.flight_takeoff_rounded,
        'bill' => Icons.receipt_long_rounded,
        'offer' => Icons.local_offer_rounded,
        'local' => Icons.storefront_rounded,
        'invite' => Icons.group_add_rounded,
        _ => Icons.star_rounded,
      };

  Widget _guideRow(OfferGuideItem g) => AppleRow(
        leading: Icon(_icon(g.icon), color: Neon.violet),
        title: g.title,
        titleMaxLines: 2,
        subtitle: g.trySaying.isEmpty ? g.body : '${g.body}\nTry saying: "${g.trySaying}"',
        trailing: Icon(Icons.chevron_right_rounded, color: Neon.textLo),
        onTap: () => _act(g),
      );

  /// A screen the app knows, or the words handed to the assistant.
  Widget? screenFor(String target) => switch (target) {
        'cashback' => const CashbackScreen(),
        'price_compare' => const PriceCompareScreen(),
        'professionals_near' => const NearbyProsScreen(),
        'wallet' => const WalletEntry(),
        'stores' => const ServicesScreen(),
        _ => null,
      };

  Future<void> _act(OfferGuideItem g) async {
    HapticFeedback.selectionClick();
    if (g.action.kind == 'screen') {
      if (g.action.target == 'interests') return _openInterests(_s!);
      final page = screenFor(g.action.target);
      if (page != null) return _push(page);
    }
    final words = g.action.kind == 'ask' && g.action.target.isNotEmpty ? g.action.target : g.trySaying;
    if (words.isEmpty) return;
    final ask = widget.ask ?? (r) => AssistantEngine.instance.askAssistant(r);
    try {
      await ask(words);
    } catch (_) {
      if (mounted) {
        AppFeedback.show('Unable to submit the request. Please try again.', context: context, tone: FeedbackTone.error);
      }
    }
  }

  void _push(Widget page) {
    if (widget.open != null) return widget.open!(context, page);
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> _openInterests(OffersSummary s) async {
    final page = InterestsScreen(service: _service, personalOn: s.personalOn, topics: s.topics);
    if (widget.open != null) return widget.open!(context, page);
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    // Back from the list: the offers may have changed.
    if (mounted) unawaited(_load());
  }
}
