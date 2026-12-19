import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:shared_preferences/shared_preferences.dart';

import '../design/apple_kit.dart';
import '../design/dock_metrics.dart';
import '../design/motion.dart';
import '../design/neon_tokens.dart';
import '../features/home/try_now_cards.dart';
import '../features/shopping/shopping_list_screen.dart';
import '../features/wallet/wallet_screen.dart';
import '../services/app_feedback.dart';
import '../services/notification_service.dart';
import '../services/persona.dart';
import 'calendar_screen.dart';
import 'clients_screen.dart';
import 'connect/assistants_screen.dart';
import 'documents_screen.dart';
import 'features_screen.dart';
import 'listing/my_listing_screen.dart';
import 'listing/nearby_pros_screen.dart';
import 'news_screen.dart';
import 'pro_assistant_screen.dart';
import 'reminders_screen.dart';
import 'shortcuts_screen.dart';
import 'studio/studio_screen.dart';
import 'workspace/workspace_screen.dart';

/// HUB TAB: every feature as a front door.
///
/// THE QUIET HUB (owner, 2026-12-19): drawn in the same quiet style as
/// the You and Chats tabs. Plain cards, monochrome line icons, a solid
/// title, with no coloured tiles, rim or halo. Top to bottom:
///  * the title and the search;
///  * Quick Access: four doors chosen by the user (hold a row to pin);
///  * five short groups with one-line subtitles.
/// Try Now's sliding cards open the page (also in Style Studio).
/// Removed from the Hub by the owner: the games, Calls, Call Notes, Email,
/// Connected Apps and Markets. Finance was removed from the app.
class HubScreen extends StatefulWidget {
  const HubScreen({super.key});

  @override
  State<HubScreen> createState() => _HubScreenState();
}

class _HubScreenState extends State<HubScreen> {
  static const _pinsKey = 'hub.pins.v2';
  static const _maxPins = 4;
  static const _defaultPins = ['calendar', 'reminders', 'documents', 'studio'];

  final _featureQuery = TextEditingController();
  List<String> _pins = _defaultPins;

  // The Hub lives in the tab stack, so a profession changed in Settings
  // must rebuild it here rather than on the next cold start.
  void _onPersona() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    Persona.notifier.addListener(_onPersona);
    _loadPins();
  }

  @override
  void dispose() {
    Persona.notifier.removeListener(_onPersona);
    _featureQuery.dispose();
    super.dispose();
  }

  Future<void> _loadPins() async {
    final saved =
        (await SharedPreferences.getInstance()).getStringList(_pinsKey);
    if (saved != null && mounted) setState(() => _pins = saved);
  }

  Future<void> _togglePin(_Dest d) async {
    HapticFeedback.mediumImpact();
    final pinned = _pins.contains(d.id);
    if (!pinned && _pins.length >= _maxPins) {
      AppFeedback.show(
          'Quick Access is full. Hold an item there to remove it first.',
          context: context);
      return;
    }
    setState(() {
      _pins = pinned ? [..._pins.where((p) => p != d.id)] : [..._pins, d.id];
    });
    AppFeedback.show(
        pinned
            ? '${d.title} removed from Quick Access.'
            : '${d.title} added to Quick Access.',
        context: context);
    await (await SharedPreferences.getInstance())
        .setStringList(_pinsKey, _pins);
  }

  void _open(_Dest d) {
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(MaterialPageRoute(builder: d.builder));
  }

  // ─── the destinations ────────────────────────────────────────────────

  List<_Group> _groups() {
    final pro = _proKind();
    return [
      _Group('Assistant', [
        if (pro != null)
          _Dest(
            'pro',
            switch (pro) {
              ProKind.doctor => 'Clinic Assistant',
              ProKind.advocate => 'Chambers Assistant',
              ProKind.business => 'Business Assistant',
            },
            switch (pro) {
              ProKind.doctor => 'Appointments, notes and dues',
              ProKind.advocate => 'Cases, hearings and invoices',
              ProKind.business => 'Invoices, leads and follow-ups',
            },
            Icons.work_outline_rounded,
            (c) => ProAssistantScreen(kind: pro),
          )
        else
          _Dest('workspace', 'Your Workspace', 'Routines and your day plan',
              Icons.dashboard_customize_outlined,
              (c) => const WorkspaceScreen()),
        _Dest('assistants', 'Talk to an Assistant',
            "Reach a contact's assistant", Icons.forum_outlined,
            (c) => const AssistantsScreen()),
      ]),
      _Group('Your Day', [
        _Dest('calendar', 'Calendar', 'Events, reminders, birthdays',
            Icons.calendar_month_outlined, (c) => const CalendarScreen()),
        _Dest('reminders', 'Reminders', 'Everything you have scheduled',
            Icons.notifications_none_rounded, (c) => const RemindersScreen(),
            trailing: const _DueTodayCount()),
        _Dest('shortcuts', 'Shortcuts', 'One word, many actions',
            Icons.bolt_outlined, (c) => const ShortcutsScreen()),
        // Kept on the owner's word (2026-12-19), as a list of things to buy.
        _Dest('shopping', 'Shopping List', 'Things you want to buy',
            Icons.shopping_bag_outlined, (c) => const ShoppingListScreen(),
            trailing: const ShoppingCountBadge()),
      ]),
      _Group('Discover', [
        _Dest('news', 'News', "Today's headlines by topic",
            Icons.newspaper_outlined, (c) => const NewsScreen()),
        _Dest('nearby', 'Professionals Near You', 'Doctors, advocates, shops',
            Icons.storefront_outlined, (c) => const NearbyProsScreen()),
        _Dest('studio', 'Style Studio', 'Try on outfits and haircuts',
            Icons.auto_awesome_outlined, (c) => const StudioScreen()),
      ]),
      _Group(Persona.usesCaseFiles ? 'Practice' : 'Files', [
        // Case files only for professions that keep them (2026-11-13).
        if (Persona.usesCaseFiles)
          _Dest(
              'clients',
              Persona.isDoctor ? 'Patients' : 'Clients',
              Persona.isDoctor
                  ? 'Case files and visit notes'
                  : 'Case files and notes',
              Icons.folder_shared_outlined,
              (c) => const ClientsScreen()),
        if (Persona.proKind != null)
          _Dest('listing', 'Your Public Page', 'Be found nearby and on Google',
              Icons.campaign_outlined, (c) => const MyListingScreen()),
        _Dest('documents', 'My Documents', 'Scans, IDs and files',
            Icons.description_outlined, (c) => const DocumentsScreen()),
      ]),
      _Group('App', [
        _Dest('wallet', 'Wallet and Plans', 'Credits, plans and payments',
            Icons.workspace_premium_outlined, (c) => const WalletEntry()),
        _Dest('features', 'Features', 'Live, in progress and planned',
            Icons.new_releases_outlined, (c) => const FeaturesScreen()),
      ]),
    ];
  }

  // ─── build ───────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final groups = _groups();
    final query = _featureQuery.text.trim().toLowerCase();
    // The You tab's quiet style: the kit below draws flat and monochrome.
    return QuietSettings(
      child: SafeArea(
        bottom: false,
        child: ListView(
          // Scrolling the list puts the keyboard away, as on iOS.
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          // The last row clears the dock and the mic on every phone.
          padding: EdgeInsets.fromLTRB(16, 18, 16, Dock.clearance(context)),
          children: [
            const LargeTitle('Hub'),
            // TRY NOW back on top (owner, 2026-12-19: the page needs its
            // sliding cards). Its own lit look, as before; hidden while
            // searching. It stays in Style Studio too.
            if (query.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: TryNowSection(
                    badge: true,
                    onOpen: (page) => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => page))),
              ),
            _search(),
            if (query.isEmpty) ...[
              _quickAccess(groups),
              for (final g in groups) _group(g.title, g.rows),
            ] else
              ..._results(groups, query),
          ],
        ),
      ),
    );
  }

  Widget _search() {
    OutlineInputBorder edge(Color c) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(Neon.rMd),
          borderSide: BorderSide(color: c),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: TextField(
        controller: _featureQuery,
        onChanged: (_) => setState(() {}),
        textInputAction: TextInputAction.search,
        style: TextStyle(color: Neon.textHi, fontSize: 16),
        decoration: InputDecoration(
          hintText: 'Find a feature',
          hintStyle: TextStyle(color: Neon.textDim),
          prefixIcon: Icon(Icons.search_rounded, color: Neon.textLo),
          suffixIcon: _featureQuery.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear Search',
                  icon: Icon(Icons.close_rounded, color: Neon.textLo),
                  onPressed: () {
                    FocusScope.of(context).unfocus();
                    _featureQuery.clear();
                    setState(() {});
                  },
                ),
          filled: true,
          fillColor: Neon.isDark
              ? Neon.surface.withValues(alpha: 0.82)
              : Neon.surface,
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(vertical: 13, horizontal: 14),
          border: edge(Neon.line),
          enabledBorder: edge(Neon.line),
          focusedBorder: edge(Neon.lineBright),
        ),
      ),
    );
  }

  // QUICK ACCESS: four doors in plain circles, as the avatars on Chats.
  // Hold a row below to add it; hold a circle to take it off.
  Widget _quickAccess(List<_Group> groups) {
    final byId = {
      for (final g in groups)
        for (final r in g.rows) r.id: r,
    };
    final pins = [
      for (final id in _pins)
        if (byId[id] != null) byId[id]!
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const GroupLabel('Quick Access'),
          if (pins.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
              child: Text('Hold any row below to add it here.',
                  style: TextStyle(
                      color: Neon.textLo, fontSize: NeonType.footnote)),
            )
          else
            Row(
              children: [
                for (var i = 0; i < _maxPins; i++)
                  Expanded(
                    child: i < pins.length
                        ? _quickTile(pins[i])
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _quickTile(_Dest d) {
    return Semantics(
      button: true,
      label: d.title,
      hint: 'Hold to remove from Quick Access',
      excludeSemantics: true,
      child: PressScale(
        child: InkWell(
          borderRadius: BorderRadius.circular(Neon.rMd),
          onTap: () => _open(d),
          onLongPress: () => _togglePin(d),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Neon.isDark
                        ? Neon.surface.withValues(alpha: 0.82)
                        : Neon.surface,
                    border: Border.all(color: Neon.lineBright),
                  ),
                  child: Icon(d.icon, color: Neon.textHi, size: 24),
                ),
                const SizedBox(height: 8),
                Text(
                  d.short,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Neon.textLo, fontSize: NeonType.footnote),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // SEARCH RESULTS: one flat list.
  List<Widget> _results(List<_Group> groups, String query) {
    final hits = [
      for (final g in groups)
        for (final r in g.rows)
          if ('${r.title} ${r.subtitle}'.toLowerCase().contains(query)) r,
    ];
    if (hits.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
          child: Text(
            'No features found. Try a shorter search.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Neon.textLo, fontSize: 14),
          ),
        ),
      ];
    }
    return [
      GroupedCard(
        dividerInset: 60,
        children: [for (final r in hits) _rowTile(r)],
      ),
    ];
  }

  Widget _group(String title, List<_Dest> rows) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GroupLabel(title),
          GroupedCard(
            dividerInset: 60,
            children: [for (final r in rows) _rowTile(r)],
          ),
        ],
      ),
    );
  }

  Widget _rowTile(_Dest r) {
    final pinned = _pins.contains(r.id);
    return Semantics(
      onLongPressHint:
          pinned ? 'Remove from Quick Access' : 'Add to Quick Access',
      child: PressScale(
        scale: 0.985,
        child: InkWell(
          onTap: () => _open(r),
          onLongPress: () => _togglePin(r),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: [
                // Quiet: a plain line icon in the secondary ink.
                IconTile(r.icon, Neon.textLo),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // The same words become the page's title: they fly
                      // into its bar as it pushes in (motion.dart).
                      Hero(
                        tag: titleHeroTag(r.title),
                        flightShuttleBuilder: titleFlight,
                        child: Text(
                          r.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: NeonType.row.copyWith(color: Neon.textHi),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        r.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: Neon.textLo,
                            fontSize: NeonType.footnote,
                            height: 1.3),
                      ),
                    ],
                  ),
                ),
                if (r.trailing != null) ...[
                  const SizedBox(width: 8),
                  r.trailing!,
                ],
                Icon(Icons.chevron_right_rounded,
                    color: Neon.textDim, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Group {
  final String title;
  final List<_Dest> rows;
  const _Group(this.title, this.rows);
}

class _Dest {
  /// Stable key for Quick Access (saved in prefs); never shown.
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget Function(BuildContext) builder;

  /// A live value beside the chevron.
  final Widget? trailing;
  const _Dest(this.id, this.title, this.subtitle, this.icon, this.builder,
      {this.trailing});

  /// The name under a Quick Access circle, short enough for a quarter row.
  String get short => switch (id) {
        'documents' => 'Documents',
        'shopping' => 'Shopping',
        'studio' => 'Studio',
        'assistants' => 'Assistants',
        'workspace' => 'Workspace',
        'nearby' => 'Nearby',
        'wallet' => 'Wallet',
        'listing' => 'My Page',
        'pro' => 'Assistant',
        _ => title,
      };
}

/// Reminders still to come today, as a plain value beside the chevron
/// (the way You shows "Marin" or "None").
class _DueTodayCount extends StatelessWidget {
  const _DueTodayCount();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: ReminderNotifications.instance.synced,
      builder: (context, list, _) {
        final now = DateTime.now();
        final n = list.where((r) {
          final due = r.dueAt?.toLocal();
          return !r.done &&
              due != null &&
              due.isAfter(now) &&
              due.year == now.year &&
              due.month == now.month &&
              due.day == now.day;
        }).length;
        if (n == 0) return const SizedBox.shrink();
        return Text('$n today',
            style: TextStyle(color: Neon.textLo, fontSize: 15));
      },
    );
  }
}

/// The signed-in profession as the Pro assistant it opens, or null.
ProKind? _proKind() => switch (Persona.proKind) {
      'doctor' => ProKind.doctor,
      'advocate' => ProKind.advocate,
      'business' => ProKind.business,
      _ => null,
    };
