import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/apple_kit.dart';
import '../../design/motion.dart' show showAppSheet;
import '../../design/neon_tokens.dart';
import '../../services/api_service.dart';
import '../../services/app_feedback.dart';
import '../../services/auth_service.dart';
import 'offers_service.dart';

/// ─────────────────────────────────────────────────────────────────────────
///  WHO TO SHOP FOR (owner, 2026-12-08: "If the user is male, only suggest
///  male shopping things. If female, only female things.").
///
///  The profile's gender, given at sign-up, decides the For You picks on
///  the server. This lets anyone set or change it from the You tab, or from
///  the For You card that asks for it. After a change For You is loaded
///  again at once, so the row follows straight away.
/// ─────────────────────────────────────────────────────────────────────────
class GenderChoice {
  GenderChoice._();

  static const options = <(String, String, IconData)>[
    ('male', 'Male', Icons.male_rounded),
    ('female', 'Female', Icons.female_rounded),
    ('other', 'Prefer Not to Say', Icons.person_outline_rounded),
  ];

  static String labelOf(String? g) {
    for (final o in options) {
      if (o.$1 == g) return o.$2;
    }
    return 'Not Set';
  }

  /// Test seam: saves the gender, returning the server's answer.
  @visibleForTesting
  static Future<Map<String, dynamic>?> Function(String gender) save =
      (g) => ApiService.sendJson('/auth/me', method: 'PATCH', body: {'gender': g});

  /// Saves [gender]; on success the profile and For You follow at once.
  static Future<bool> set(String gender, {OffersService? offers}) async {
    final r = await save(gender);
    if (r == null) return false;
    AuthService.instance.applyGender(gender);
    // Bust the cached row: the picks depend on this.
    await (offers ?? OffersService.instance).load();
    return true;
  }

  /// The sheet with the three choices. Returns true when one was saved.
  static Future<bool> pick(BuildContext context, {OffersService? offers}) async {
    final current = AuthService.instance.user?.gender;
    final chosen = await showAppSheet<String>(
      context: context,
      backgroundColor: Neon.surface,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Shopping Picks For',
                style: NeonType.manrope(20, FontWeight.w800).copyWith(color: Neon.textHi)),
            const SizedBox(height: 4),
            Text('For You shows picks that suit you. You can change this at any time under You.',
                style: TextStyle(color: Neon.textDim, fontSize: NeonType.caption, height: 1.4)),
            const SizedBox(height: 14),
            GroupedCard(children: [
              for (final o in options)
                AppleRow(
                  leading: Icon(o.$3, color: Neon.violet),
                  title: o.$2,
                  trailing: current == o.$1 ? Icon(Icons.check_rounded, color: Neon.violet) : null,
                  onTap: () => Navigator.of(ctx).pop(o.$1),
                ),
            ]),
          ]),
        ),
      ),
    );
    if (chosen == null || chosen == current) return false;
    HapticFeedback.selectionClick();
    final ok = await set(chosen, offers: offers);
    if (context.mounted) {
      AppFeedback.show(ok ? 'Saved. Your picks are updated.' : 'Unable to save. Please try again.',
          context: context, tone: ok ? FeedbackTone.success : FeedbackTone.error);
    }
    return ok;
  }
}

/// The row on the You tab.
class GenderRow extends StatelessWidget {
  const GenderRow({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AuthService.instance,
      builder: (context, _) => AppleRow(
        leading: IconTile(Icons.shopping_bag_rounded, AppleColors.orange),
        title: 'Shopping Picks For',
        subtitle: GenderChoice.labelOf(AuthService.instance.user?.gender),
        trailing: Icon(Icons.chevron_right_rounded, color: Neon.textDim, size: 20),
        onTap: () => GenderChoice.pick(context),
      ),
    );
  }
}
