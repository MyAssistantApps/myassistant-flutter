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
import '../cashback/cashback_screen.dart';
import '../premium/premium_screen.dart';
import 'wallet_service.dart';
import '../../services/auth_service.dart';
import 'play_billing.dart';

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

/// The You tab's row for the wallet. With credits on it opens the wallet
/// (balance, plans, packs and cashback) and says what is in it; with
/// credits off (no wallet yet) it is the Pro early-access list.
class WalletRow extends StatelessWidget {
  const WalletRow({super.key, this.service});
  final WalletService? service;

  @override
  Widget build(BuildContext context) {
    final svc = service ?? WalletService.instance;
    return ValueListenableBuilder<WalletSummary?>(
      valueListenable: svc.summary,
      builder: (context, s, _) {
        final on = s != null && s.enabled;
        return AppleRow(
          leading: IconTile(on ? Icons.account_balance_wallet_rounded : Icons.workspace_premium_rounded, AppleColors.purple),
          title: on ? 'Credits and Plans' : 'MyAssistant Premium',
          subtitle: on
              ? '${WalletService.count(s.total)} credits · ${s.planName} plan · Packs and cashback'
              : 'Join the Pro early-access list',
          trailing: Icon(Icons.chevron_right_rounded, color: Neon.textDim, size: 20),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => WalletEntry(service: svc))),
        );
      },
    );
  }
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

  /// Credit Packs showing (else Monthly Plans); the two folded lists.
  bool _packsTab = false;
  bool _prices = false;
  bool _allActivity = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_s == null) _load();
    if (widget.playBuild) {
      // Also picks up a purchase left unconfirmed last time (PlayBilling).
      PlayBilling.instance.onCredited = () {
        if (mounted) _load();
      };
      PlayBilling.instance.listen();
    }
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
    if (widget.playBuild) return _buyOnPlay(sku, label);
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

  /// The Play build: Google Play takes the payment, our server adds it.
  Future<void> _buyOnPlay(String sku, String label) async {
    final uid = AuthService.instance.user?.id;
    if (uid == null) return;
    setState(() => _buying = sku);
    final message = await PlayBilling.instance.buy(sku, userId: uid);
    if (!mounted) return;
    setState(() => _buying = null);
    if (message == null) {
      AppFeedback.show('$label is now in your wallet.', context: context);
      _load();
    } else {
      AppFeedback.show(message, context: context);
    }
  }

  /// THE PAGE, IN ORDER OF WHAT PEOPLE COME FOR (redesign, owner
  /// 2026-12-02: "overcrowded ... redesign that billing UI much more
  /// clearly"): what I have; how to get more (ONE of plans or packs on
  /// screen at a time); invite; and the reference lists folded away.
  Widget _body(WalletSummary s) {
    // The Play build sells through Google Play once this server can confirm
    // Play purchases; the other builds through the payment page.
    final sell = widget.playBuild ? s.playBilling : s.canBuy;
    final paid = s.plans.where((p) => p.pricePaise > 0).toList();
    final showPacks = _packsTab && s.packs.isNotEmpty || paid.isEmpty;
    final shown = _allActivity ? s.activity.take(30).toList() : s.activity.take(4).toList();
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16, 8, 16, 28 + MediaQuery.paddingOf(context).bottom),
      children: [
        _balance(s),
        // The cashback wallet: what partner stores owe the user.
        const SizedBox(height: 14),
        GroupedCard(children: [
          AppleRow(
            leading: IconTile(Icons.savings_rounded, AppleColors.green),
            title: 'Cashback Wallet',
            subtitle: 'Cashback from shopping at partner stores',
            trailing: Icon(Icons.chevron_right_rounded, color: Neon.textDim, size: 20),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CashbackScreen())),
          ),
        ]),
        if (s.low) _lowCard(s, sell),
        if (s.trialDays > 0) _trialCard(s),
        if (paid.isNotEmpty || s.packs.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text('Get More Credits', style: NeonType.manrope(18, FontWeight.w800).copyWith(color: Neon.textHi)),
          const SizedBox(height: 10),
          if (paid.isNotEmpty && s.packs.isNotEmpty) ...[
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Monthly Plans')),
                ButtonSegment(value: true, label: Text('Credit Packs')),
              ],
              selected: {_packsTab},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _packsTab = v.first),
            ),
            const SizedBox(height: 12),
          ],
          if (!showPacks)
            for (var i = 0; i < paid.length; i++)
              _planCard(s, paid[i], sell, popular: paid.length > 1 && i == 0)
          else
            for (var i = 0; i < s.packs.length; i++)
              _packCard(s, s.packs[i], sell, best: s.packs.length > 1 && i == s.packs.length - 1),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
                !sell
                    ? (widget.playBuild
                        ? 'Plans and credits will be available here through Google Play.'
                        : 'Recharges are not available yet. Your free credits return every day.')
                    : (showPacks
                        ? 'Bought credits do not expire.'
                        : 'A plan lasts 30 days and does not renew by itself.'),
                style: TextStyle(color: Neon.textLo, fontSize: 13, height: 1.4)),
          ),
        ],
        if (s.invite.code.isNotEmpty) ...[
          const SizedBox(height: 22),
          GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.group_add_rounded, color: Neon.violet, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Invite a Friend, Both Get ${WalletService.count(s.invite.friendCredits)}',
                      style: NeonType.manrope(16, FontWeight.w700).copyWith(color: Neon.textHi)),
                ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                        color: Neon.surfaceHigh,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Neon.line)),
                    child: Text('Your Code · ${s.invite.code}',
                        style: NeonType.manrope(15, FontWeight.w700).copyWith(color: Neon.textHi, letterSpacing: 0.5)),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(onPressed: () => _share(s.invite), child: const Text('Share')),
              ]),
              if (s.invite.joined > 0) ...[
                const SizedBox(height: 8),
                Text(
                    '${s.invite.joined} ${s.invite.joined == 1 ? 'friend has' : 'friends have'} joined · '
                    '${WalletService.count(s.invite.earned)} credits earned',
                    style: TextStyle(color: Neon.textLo, fontSize: 13)),
              ],
              if (s.invite.canRedeem)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: _enterCode,
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(48, 40)),
                    child: const Text('Enter a Friend\'s Code'),
                  ),
                ),
            ]),
          ),
        ],
        const SizedBox(height: 22),
        GroupedCard(children: [
          AppleRow(
            title: 'What Things Cost',
            subtitle: _prices ? null : 'Credits for a reply, a minute of voice, a picture',
            trailing: Icon(_prices ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: Neon.textLo),
            onTap: () => setState(() => _prices = !_prices),
          ),
          if (_prices)
            for (final e in _priceRows(s.prices))
              AppleRow(
                title: e.$1,
                subtitle: e.$2,
                trailing: Text('${WalletService.count(e.$3)} credits',
                    style: NeonType.manrope(14, FontWeight.w700).copyWith(color: Neon.textHi)),
              ),
        ]),
        if (s.activity.isNotEmpty) ...[
          const GroupLabel('Recent Activity'),
          GroupedCard(children: [
            for (final a in shown)
              AppleRow(
                title: a.what.isEmpty ? (a.credits >= 0 ? 'Credits added' : 'Credits used') : a.what,
                subtitle: a.at == null ? null : _date(a.at!),
                trailing: Text('${a.credits > 0 ? '+' : ''}${WalletService.count(a.credits)}',
                    style: NeonType.manrope(14, FontWeight.w700)
                        .copyWith(color: a.credits > 0 ? Neon.successInk : Neon.textHi)),
              ),
            if (s.activity.length > 4)
              AppleRow(
                title: _allActivity ? 'Show Less' : 'Show All',
                titleColor: Neon.violet,
                onTap: () => setState(() => _allActivity = !_allActivity),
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

  Widget _tag(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: Neon.violet.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(100)),
        child: Text(text, style: NeonType.manrope(11, FontWeight.w700).copyWith(color: Neon.textHi)),
      );

  Widget _planCard(WalletSummary s, WalletPlan p, bool sell, {required bool popular}) {
    final mine = p.id == s.planId;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        glow: popular ? Neon.violet : null,
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(p.name, style: NeonType.manrope(16, FontWeight.w700).copyWith(color: Neon.textHi)),
                if (mine) _tag('Your Plan') else if (popular) _tag('Most Popular'),
              ]),
              const SizedBox(height: 4),
              Text.rich(TextSpan(children: [
                TextSpan(
                    text: WalletService.rupees(p.pricePaise),
                    style: NeonType.manrope(22, FontWeight.w800).copyWith(color: Neon.textHi)),
                TextSpan(text: '  for 30 days', style: TextStyle(color: Neon.textLo, fontSize: 13)),
              ])),
              const SizedBox(height: 4),
              Text('${WalletService.count(p.credits)} credits${p.liveVoice ? ' · Live voice' : ''}',
                  style: TextStyle(color: Neon.textLo, fontSize: 13)),
            ]),
          ),
          if (sell) _buyButton(p.id, mine ? 'Renew' : 'Get', '${p.name} plan'),
        ]),
      ),
    );
  }

  Widget _packCard(WalletSummary s, WalletPack p, bool sell, {required bool best}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GlassCard(
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text('${WalletService.count(p.credits)} Credits',
                      style: NeonType.manrope(16, FontWeight.w700).copyWith(color: Neon.textHi)),
                  if (best) _tag('Best Value'),
                ]),
                const SizedBox(height: 4),
                Text(WalletService.rupees(p.pricePaise),
                    style: NeonType.manrope(22, FontWeight.w800).copyWith(color: Neon.textHi)),
              ]),
            ),
            if (sell) _buyButton(p.id, 'Buy', '${WalletService.count(p.credits)} credits'),
          ]),
        ),
      );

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
          if (s.streakDays > 0) ...[
            const SizedBox(height: 10),
            Row(children: [
              Icon(Icons.local_fire_department_rounded, size: 18, color: Neon.warning),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                    '${s.streakDays} ${s.streakDays == 1 ? 'day' : 'days'} in a row'
                    '${s.streakTomorrow > 0 ? ' · ${WalletService.count(s.streakTomorrow)} credits tomorrow' : ''}',
                    style: TextStyle(color: Neon.textLo, fontSize: 13)),
              ),
            ]),
          ],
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
