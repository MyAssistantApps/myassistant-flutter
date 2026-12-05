import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/services/contacts_consent.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('nothing is agreed until the user answers', () async {
    expect(await ContactsConsent.decision(), isNull);
    expect(await ContactsConsent.granted(), isFalse);
  });

  test('an answer is remembered either way', () async {
    await ContactsConsent.record(false);
    expect(await ContactsConsent.granted(), isFalse);
    expect(await ContactsConsent.decision(), isFalse);
    await ContactsConsent.record(true);
    expect(await ContactsConsent.granted(), isTrue);
  });

  test('the disclosure says what leaves the phone, why, and the choice', () {
    final t = ContactsConsent.disclosureText('Nova');
    expect(t, contains('names and phone numbers'));
    expect(t, contains('servers'));
    expect(t, contains('never sold'));
    expect(t, contains('Keep on Phone'));
    expect(t, contains('Nova'));
  });
}
