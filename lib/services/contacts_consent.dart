import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/motion.dart';
import '../design/neon_tokens.dart';
import 'funnel.dart';

/// CONTACT UPLOAD CONSENT (2026-12-03, Play User Data policy and DPDP).
///
/// ContactsSyncService uploads the address book (names and numbers) so the
/// server can resolve "call Alan" and deliver messages between users. Google
/// Play requires a prominent in-app disclosure, and the user's agreement,
/// BEFORE personal data like contacts leaves the device. This is that
/// disclosure. Declining keeps contact search on the phone only.
///
/// The answer is stored on this install; nothing is uploaded until it is
/// `true`. Undecided users (including everyone who used the app before this
/// screen existed) are asked once, the next time Contacts is in play.
class ContactsConsent {
  ContactsConsent._();

  static const prefsKey = 'contacts_upload_consent_v1';

  /// true = agreed, false = declined, null = never asked.
  static Future<bool?> decision() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(prefsKey);
    } catch (_) {
      return null;
    }
  }

  static Future<bool> granted() async => (await decision()) == true;

  static Future<void> record(bool agreed) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefsKey, agreed);
    } catch (_) {}
    Funnel.step(agreed ? 'contacts_agreed' : 'contacts_declined');
  }

  /// Shows the disclosure if the user has not answered yet and returns the
  /// decision. Never shows it twice. [assistantName] is the user's own name
  /// for the assistant (never a hard-coded one).
  static Future<bool> ask(BuildContext context,
      {required String assistantName}) async {
    final prior = await decision();
    if (prior != null) return prior;
    if (!context.mounted) return false;
    final agreed = await showAppSheet<bool>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Neon.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => PopScope(
        canPop: false,
        // Scrolls on small screens and large text sizes instead of overflowing.
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(Icons.contacts_rounded, color: Neon.violet, size: 20),
                const SizedBox(width: 9),
                Expanded(
                  child: Text('Upload Your Contacts?',
                      style: TextStyle(
                          color: Neon.textHi,
                          fontSize: 17,
                          fontWeight: FontWeight.w700)),
                ),
              ]),
              const SizedBox(height: 10),
              Text(
                disclosureText(assistantName),
                style: TextStyle(color: Neon.textLo, fontSize: 13, height: 1.45),
              ),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Keep on Phone'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Agree and Upload'),
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
    if (agreed == null) return false; // not answered: ask again next time
    await record(agreed);
    return agreed;
  }

  /// The disclosure itself, kept separate so a test can check what it says.
  static String disclosureText(String assistantName) =>
      'To call and message people by name, $assistantName can upload the '
      'names and phone numbers in your contacts to MyAssistant\'s servers.\n\n'
      '• They are used only to find the person you ask for and to deliver '
      'messages from other MyAssistant users to you.\n'
      '• They are never sold or used for advertising.\n'
      '• They are refreshed about twice a day while the permission is on, '
      'and deleted when you delete your account.\n'
      '• If you choose Keep on Phone, nothing is uploaded and $assistantName '
      'searches your contacts on this phone only.';
}
