import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/store_build.dart';
import '../../design/apple_kit.dart';
import '../../design/neon_tokens.dart';
import '../../design/neon_widgets.dart';
import '../../services/app_feedback.dart';
import '../../widgets/neon_cards.dart';
import '../premium/premium_screen.dart';
import 'wallet_service.dart';

/// THE WAY IN: the Wallet when the server has one, else the plans screen
/// that was there before (an older server, or the wallet switched off).
class WalletEntry extends StatefulWidget {
  const WalletEntry({super.key, this.service});
  final WalletService? service;

  @override
  State<WalletEntry> createState() => _WalletEntryState();
}

class _WalletEntryState extends State<WalletEntry> {
  WalletService get _service => widget.service ?? WalletService.instance;
  late final Future<WalletSummary?> _first = _service.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<WalletSummary?>(
        future: _first,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return NeonScaffold(
              appBar: appleAppBar(context, 'Wallet'),
              body: const Center(child: NeonLoader.inline(size: 28, semanticLabel: 'Loading')),
            );
          }
          final s = snap.data;
          if (s != null && s.enabled) return WalletScreen(service: _service, initial: s);
          return const PremiumScreen();
        },
      );
}

/// ─────────────────────────────────────────────────────────────────────────
///  WALLET (owner, 2026-11-28). What the user has, what things cost, and
///  how to get more: a plan for the month, or a pack of credits.
/// ─────────────────────────────────────────────────────────────────────────
class WalletScreen extends StatefulWidget {
  const WalletScreen(
      {super.key, this.service, this.initial, this.openUrl, this.share, this.playBuild = kPlayStoreBuild});
  final WalletService? service;
  final WalletSummary? initial;

  /// Test seam: opens the payment page.
  final Future<bool> Function(String url)? openUrl;

  /// Test seam: hands the invite text to the share sheet.
  final Future<void> Function(String text)? share;

  /// A Google Play build may not sell credits through our own payment page.
  final bool playBuild;

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> with WidgetsBindingObserver {
  WalletService get _service => widget.service ?? WalletService.instance;
  late WalletSummary? _s = widget.initial;
  bool _failed = false;
  String? _buying;
  bool _awaitingPayment = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_s == null) _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from the payment page: the credits arrive when the payment is
  /// confirmed to the server, so look again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _awaitingPayment) {
      _awaitingPayment = false;
      _load();
    }
  }

  Future<void> _load() async {
    final s = await _service.load();
    if (!mounted) return;
    setState(() {
      _failed = s == null && _s == null;
      if (s != null) _s = s;
    });
  }

  Future<void> _buy(String sku, String label) async {
    if (_buying != null) return;
    HapticFeedback.selectionClick();
    setState(() => _buying = sku);
    final r = await _service.buy(sku);
    if (!mounted) return;
    setState(() => _buying = null);
    if (r.url == null) {
      AppFeedback.show(r.message ?? 'The recharge could not be started. Please try again.',
          context: context, tone: FeedbackTone.error);
      return;
    }
    final open = widget.openUrl ?? (u) => launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
    final ok = await open(r.url!);
    if (!mounted) return;
    if (ok) {
      _awaitingPayment = true;
      AppFeedback.show('Complete the payment for $label. Your credits appear here as soon as it is confirmed.',
          context: context);
    } else {
      AppFeedback.show('Unable to open the payment page. Please try again.',
          context: context, tone: FeedbackTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return NeonScaffold(
      appBar: appleAppBar(context, 'Wallet'),
      body: s == null
          ? (_failed
              ? NeonErrorState(
                  message: 'Unable to Load Your Wallet',
                  onRetry: () {
                    setState(() => _failed = false);
                    _load();
                  })
              : const Center(child: NeonLoader.inline(size: 28, semanticLabel: 'Loading')))
          : RefreshIndicator(onRefresh: _load, child: _body(s)),
    );
  }

  Widget _body(WalletSummary s) {
    final sell = s.canBuy && !widget.playBuild;
    final paid = s.plans.where((p) => p.pricePaise > 0).toList();
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16, 8, 16, 28 + MediaQuery.paddingOf(context).bottom),
      children: [
        _balance(s),
        if (s.low) _lowCard(s, sell),
        if (s.trialDays > 0) _trialCard(s),
        const GroupLabel('What Things Cost'),
        GroupedCard(children: [
          for (final e in _priceRows(s.prices))
            AppleRow(
              title: e.$1,
              subtitle: e.$2,
              trailing: Text('${WalletService.count(e.$3)} credits',
                  style: NeonType.manrope(14, FontWeight.w700).copyWith(color: Neon.textHi)),
            ),
        ]),
        if (paid.isNotEmpty) ...[
          const GroupLabel('Plans for 30 Days'),
          GroupedCard(children: [
            for (final p in paid)
              AppleRow(
                title: '${p.name} · ${WalletService.rupees(p.pricePaise)}',
                subtitle: '${WalletService.count(p.credits)} credits for the month'
                    '${p.liveVoice ? ', live voice' : ''}'
                    '${p.id == s.planId ? ' · your plan' : ''}',
                titleMaxLines: 2,
                trailing: sell ? _buyButton(p.id, p.id == s.planId ? 'Renew' : 'Get', '${p.name} plan') : null,
              ),
          ]),
        ],
        if (s.packs.isNotEmpty) ...[
          const GroupLabel('Extra Credits'),
          GroupedCard(children: [
            for (final p in s.packs)
              AppleRow(
                title: '${WalletService.count(p.credits)} credits · ${WalletService.rupees(p.pricePaise)}',
                subtitle: 'Bought credits do not expire.',
                trailing: sell ? _buyButton(p.id, 'Buy', '${WalletService.count(p.credits)} credits') : null,
              ),
          ]),
        ],
        if (!sell)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
                widget.playBuild
                    ? 'Plans and credits will be available here through Google Play.'
                    : 'Recharges are not available yet. Your free credits return every day.',
                style: TextStyle(color: Neon.textLo, fontSize: 13, height: 1.4)),
          ),
        if (s.invite.code.isNotEmpty) ...[
          const GroupLabel('Invite Friends'),
          GroupedCard(children: [
            AppleRow(
              title: 'Your Code · ${s.invite.code}',
              subtitle: 'You get ${WalletService.count(s.invite.yourCredits)} credits and your friend gets '
                  '${WalletService.count(s.invite.friendCredits)} when they join with it.'
                  '${s.invite.joined > 0 ? ' Joined so far: ${s.invite.joined}.' : ''}',
              titleMaxLines: 2,
              trailing: FilledButton(
                onPressed: () => _share(s.invite),
                style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), minimumSize: const Size(64, 36)),
                child: const Text('Share'),
              ),
            ),
            if (s.invite.canRedeem)
              AppleRow(
                title: 'Enter a Friend\'s Code',
                subtitle: 'Add ${WalletService.count(s.invite.friendCredits)} credits to your wallet.',
                trailing: Icon(Icons.chevron_right_rounded, color: Neon.textLo),
                onTap: _enterCode,
              ),
          ]),
        ],
        if (s.activity.isNotEmpty) ...[
          const GroupLabel('Activity'),
          GroupedCard(children: [
            for (final a in s.activity.take(20))
              AppleRow(
                title: a.what.isEmpty ? (a.credits >= 0 ? 'Credits added' : 'Credits used') : a.what,
                subtitle: a.at == null ? null : _date(a.at!),
                trailing: Text('${a.credits > 0 ? '+' : ''}${WalletService.count(a.credits)}',
                    style: NeonType.manrope(14, FontWeight.w700)
                        .copyWith(color: a.credits > 0 ? Neon.successInk : Neon.textHi)),
              ),
          ]),
        ],
        const SizedBox(height: 18),
        Text(
            s.enforced
                ? 'Credits are used free ones first, then your plan\'s, then bought ones. '
                    'When they run out, live voice changes to standard voice until you add more.'
                : 'Credits are used free ones first, then your plan\'s, then bought ones. '
                    'For now nothing stops when they run out.',
            style: TextStyle(color: Neon.textDim, fontSize: 12, height: 1.45)),
      ],
    );
  }

  Future<void> _share(WalletInvite invite) async {
    HapticFeedback.selectionClick();
    final share = widget.share ?? (t) async => Share.share(t);
    try {
      await share(invite.shareText);
    } catch (_) {
      if (mounted) {
        AppFeedback.show('Unable to open sharing. Please try again.', context: context, tone: FeedbackTone.error);
      }
    }
  }

  Future<void> _enterCode() async {
    final field = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Enter Invite Code'),
        content: TextField(
          controller: field,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(hintText: 'Your friend\'s code'),
          onSubmitted: (v) => Navigator.of(c).pop(v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(c).pop(field.text), child: const Text('Apply')),
        ],
      ),
    );
    if (code == null || code.trim().isEmpty || !mounted) return;
    final err = await _service.redeem(code);
    if (!mounted) return;
    if (err == null) {
      setState(() => _s = _service.summary.value ?? _s);
      AppFeedback.show('Invite code applied. Credits were added to your wallet.',
          context: context, tone: FeedbackTone.success);
    } else {
      AppFeedback.show(err, context: context, tone: FeedbackTone.error);
    }
  }

  Future<void> _startTrial() async {
    if (_buying != null) return;
    setState(() => _buying = 'trial');
    final err = await _service.startTrial();
    if (!mounted) return;
    setState(() {
      _buying = null;
      if (err == null) _s = _service.summary.value ?? _s;
    });
    AppFeedback.show(err ?? 'Your Professional trial has started.',
        context: context, tone: err == null ? FeedbackTone.success : FeedbackTone.error);
  }

  Widget _lowCard(WalletSummary s, bool sell) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: GlassCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('You Are Running Low', style: NeonType.manrope(16, FontWeight.w700).copyWith(color: Neon.textHi)),
            const SizedBox(height: 4),
            Text(
                sell
                    ? 'Add credits below to keep going today, or invite a friend for more.'
                    : 'Your free credits return tomorrow. Invite a friend for more today.',
                style: TextStyle(color: Neon.textLo, fontSize: 13, height: 1.4)),
          ]),
        ),
      );

  Widget _trialCard(WalletSummary s) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: GlassCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Try Professional Free for ${s.trialDays} Days',
                style: NeonType.manrope(16, FontWeight.w700).copyWith(color: Neon.textHi)),
            const SizedBox(height: 4),
            Text(
                '${WalletService.count(s.trialCredits)} credits, live voice and reminder calls for your practice. '
                'No payment is taken; it returns to Free when the trial ends.',
                style: TextStyle(color: Neon.textLo, fontSize: 13, height: 1.4)),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: _buying == null ? _startTrial : null,
              child: Text(_buying == 'trial' ? '…' : 'Start Free Trial'),
            ),
          ]),
        ),
      );

  Widget _balance(WalletSummary s) => GlassCard(
        glow: Neon.violet,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('CREDITS', style: NeonType.eyebrow.copyWith(color: Neon.textLo)),
          const SizedBox(height: 4),
          Semantics(
            label: '${WalletService.count(s.total)} credits',
            excludeSemantics: true,
            child: Text(WalletService.count(s.total),
                style: NeonType.manrope(40, FontWeight.w800).copyWith(color: Neon.textHi, letterSpacing: -1)),
          ),
          const SizedBox(height: 4),
          Text(
              s.periodEnd == null
                  ? '${s.planName} plan'
                  : '${s.planName} plan until ${_date(s.periodEnd!)}',
              style: TextStyle(color: Neon.textLo, fontSize: 13)),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: _pot('Free Today', s.free)),
            Expanded(child: _pot('This Month', s.monthly)),
            Expanded(child: _pot('Bought', s.pack)),
          ]),
        ]),
      );

  Widget _pot(String label, int n) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(color: Neon.textLo, fontSize: 12)),
        const SizedBox(height: 2),
        Text(WalletService.count(n), style: NeonType.manrope(16, FontWeight.w700).copyWith(color: Neon.textHi)),
      ]);

  Widget _buyButton(String sku, String label, String name) => FilledButton(
        onPressed: _buying == null ? () => _buy(sku, name) : null,
        style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), minimumSize: const Size(64, 36)),
        child: Text(_buying == sku ? '…' : label),
      );

  /// The price list in the order people meet the things.
  static List<(String, String, int)> _priceRows(Map<String, int> p) => [
        if (p['typed_turn'] != null) ('A Typed Reply', 'One question and its answer', p['typed_turn']!),
        if (p['standard_minute'] != null) ('Standard Voice', 'Per minute of speech', p['standard_minute']!),
        if (p['live_minute'] != null) ('Live Voice', 'Per minute of speech', p['live_minute']!),
        if (p['web_search'] != null) ('A Web Search', 'Looking something up online', p['web_search']!),
        if (p['image'] != null) ('A Picture', 'Created or edited for you', p['image']!),
        if (p['call_minute'] != null) ('An AI Phone Call', 'Per minute, placed for you', p['call_minute']!),
      ];

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static String _date(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';
}
