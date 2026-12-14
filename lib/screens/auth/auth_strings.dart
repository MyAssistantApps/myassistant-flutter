import 'dart:ui' show PlatformDispatcher;

/// THE SIGN-IN SCREEN IN THE USER'S LANGUAGE (2026-12-12, backend
/// docs/README.md engineering 8). The screen is shown before there is an
/// account, so the language comes from the phone, and the picker on the
/// screen can change it. The same languages the assistant speaks
/// (assistant_setup_screen.dart). Messages the server sends stay as sent.
///
/// A link inside a sentence is given in parts (before, link, middle, link,
/// after) because the word order differs between languages.
class AuthStrings {
  const AuthStrings({
    required this.code,
    required this.nativeName,
    required this.meetTitle,
    required this.createTitle,
    required this.welcomeBack,
    required this.oneTap,
    required this.tagline,
    required this.signInToContinue,
    required this.continueGoogle,
    required this.orContinueWith,
    required this.continueEmail,
    required this.fullName,
    required this.enterName,
    required this.male,
    required this.female,
    required this.other,
    required this.email,
    required this.invalidEmail,
    required this.password,
    required this.showPassword,
    required this.hidePassword,
    required this.enterPassword,
    required this.min8,
    required this.consent,
    required this.createAccount,
    required this.signIn,
    required this.signingIn,
    required this.haveAccount,
    required this.newHere,
    required this.byContinuing,
    required this.signedOut,
    required this.unexpected,
    required this.acceptTerms,
    required this.forgotPassword,
    required this.resetTitle,
    required this.resetIntro,
    required this.sendCode,
    required this.code6,
    required this.newPassword,
    required this.setPassword,
    required this.resetDone,
  });

  final String code;
  final String nativeName;
  final String meetTitle, createTitle, welcomeBack;
  final String oneTap, tagline, signInToContinue;
  final String continueGoogle, orContinueWith, continueEmail;
  final String fullName, enterName, male, female, other;
  final String email, invalidEmail;
  final String password, showPassword, hidePassword, enterPassword, min8;

  /// "I have read and accept the [Terms & Conditions] and the [Privacy Policy]."
  final LinkedSentence consent;
  final String createAccount, signIn, signingIn, haveAccount, newHere;

  /// "By continuing you agree to our [Terms] and [Privacy Policy]."
  final LinkedSentence byContinuing;
  final String signedOut, unexpected, acceptTerms;

  /// Forgot password (2026-12-14): a code to the account's verified phone.
  final String forgotPassword, resetTitle, resetIntro, sendCode, code6, newPassword, setPassword, resetDone;

  /// Every language offered, English first.
  static const all = [en, kn, hi, ta, te, ml];

  /// The strings for a language code ("kn", "hi-IN"); English otherwise.
  static AuthStrings of(String? code) {
    final two = (code ?? '').toLowerCase().split(RegExp('[-_]')).first;
    for (final s in all) {
      if (s.code == two) return s;
    }
    return en;
  }

  /// The phone's own language, when it is one of ours.
  static AuthStrings fromPhone() => of(PlatformDispatcher.instance.locale.languageCode);

  static const en = AuthStrings(
    code: 'en',
    nativeName: 'English',
    meetTitle: 'Meet Your Assistant',
    createTitle: 'Create Your Account',
    welcomeBack: 'Welcome Back',
    oneTap: 'One tap and you are in. New or returning, it is the same button.',
    tagline: 'Your personal assistant — wherever you are.',
    signInToContinue: 'Sign in to continue.',
    continueGoogle: 'Continue with Google',
    orContinueWith: 'or continue with',
    continueEmail: 'Continue with Email',
    fullName: 'Full Name',
    enterName: 'Enter your name.',
    male: 'Male',
    female: 'Female',
    other: 'Other',
    email: 'Email',
    invalidEmail: 'Enter a valid email address.',
    password: 'Password',
    showPassword: 'Show Password',
    hidePassword: 'Hide Password',
    enterPassword: 'Enter your password.',
    min8: 'Use at least 8 characters.',
    consent: LinkedSentence('I have read and accept the ', 'Terms & Conditions', ' and the ', 'Privacy Policy', '.'),
    createAccount: 'Create Account',
    signIn: 'Sign In',
    signingIn: 'Signing in',
    haveAccount: 'Already have an account? Sign In',
    newHere: 'New to MyAssistant? Create Account',
    byContinuing: LinkedSentence('By continuing you agree to our ', 'Terms', ' and ', 'Privacy Policy', '.'),
    signedOut: 'For your security, you have been signed out. Sign in again to continue. All your data is intact.',
    unexpected: 'An unexpected error has occurred. Please try again.',
    acceptTerms: 'Please accept the Terms and Privacy Policy to create your account.',
    forgotPassword: 'Forgot Password?',
    resetTitle: 'Reset Your Password',
    resetIntro: 'Enter the email address of your account. We will send a 6-digit code to the phone number verified on it.',
    sendCode: 'Send Code',
    code6: '6-Digit Code',
    newPassword: 'New Password',
    setPassword: 'Set New Password',
    resetDone: 'Your password has been changed. You are signed in.',
  );

  static const kn = AuthStrings(
    code: 'kn',
    nativeName: 'ಕನ್ನಡ',
    meetTitle: 'ನಿಮ್ಮ ಸಹಾಯಕರನ್ನು ಭೇಟಿಯಾಗಿ',
    createTitle: 'ನಿಮ್ಮ ಖಾತೆ ರಚಿಸಿ',
    welcomeBack: 'ಮತ್ತೆ ಸ್ವಾಗತ',
    oneTap: 'ಒಂದೇ ಟ್ಯಾಪ್‌ನಲ್ಲಿ ಒಳಗೆ ಬನ್ನಿ. ಹೊಸಬರಾಗಲಿ ಹಳಬರಾಗಲಿ, ಬಟನ್ ಒಂದೇ.',
    tagline: 'ನಿಮ್ಮ ವೈಯಕ್ತಿಕ ಸಹಾಯಕ — ನೀವು ಎಲ್ಲೇ ಇರಲಿ.',
    signInToContinue: 'ಮುಂದುವರಿಯಲು ಸೈನ್ ಇನ್ ಮಾಡಿ.',
    continueGoogle: 'Google ಮೂಲಕ ಮುಂದುವರಿಯಿರಿ',
    orContinueWith: 'ಅಥವಾ ಇದರ ಮೂಲಕ ಮುಂದುವರಿಯಿರಿ',
    continueEmail: 'ಇಮೇಲ್ ಮೂಲಕ ಮುಂದುವರಿಯಿರಿ',
    fullName: 'ಪೂರ್ಣ ಹೆಸರು',
    enterName: 'ನಿಮ್ಮ ಹೆಸರನ್ನು ನಮೂದಿಸಿ.',
    male: 'ಪುರುಷ',
    female: 'ಮಹಿಳೆ',
    other: 'ಇತರೆ',
    email: 'ಇಮೇಲ್',
    invalidEmail: 'ಸರಿಯಾದ ಇಮೇಲ್ ವಿಳಾಸವನ್ನು ನಮೂದಿಸಿ.',
    password: 'ಪಾಸ್‌ವರ್ಡ್',
    showPassword: 'ಪಾಸ್‌ವರ್ಡ್ ತೋರಿಸಿ',
    hidePassword: 'ಪಾಸ್‌ವರ್ಡ್ ಮರೆಮಾಡಿ',
    enterPassword: 'ನಿಮ್ಮ ಪಾಸ್‌ವರ್ಡ್ ನಮೂದಿಸಿ.',
    min8: 'ಕನಿಷ್ಠ 8 ಅಕ್ಷರಗಳನ್ನು ಬಳಸಿ.',
    consent: LinkedSentence('ನಾನು ', 'ನಿಯಮಗಳು ಮತ್ತು ಷರತ್ತುಗಳು', ' ಹಾಗೂ ', 'ಗೌಪ್ಯತಾ ನೀತಿ', ' ಅನ್ನು ಓದಿ ಒಪ್ಪಿಕೊಂಡಿದ್ದೇನೆ.'),
    createAccount: 'ಖಾತೆ ರಚಿಸಿ',
    signIn: 'ಸೈನ್ ಇನ್',
    signingIn: 'ಸೈನ್ ಇನ್ ಆಗುತ್ತಿದೆ',
    haveAccount: 'ಈಗಾಗಲೇ ಖಾತೆ ಇದೆಯೇ? ಸೈನ್ ಇನ್',
    newHere: 'MyAssistant ಗೆ ಹೊಸಬರೇ? ಖಾತೆ ರಚಿಸಿ',
    byContinuing: LinkedSentence('ಮುಂದುವರಿಯುವ ಮೂಲಕ ನೀವು ನಮ್ಮ ', 'ನಿಯಮಗಳು', ' ಮತ್ತು ', 'ಗೌಪ್ಯತಾ ನೀತಿ', ' ಗೆ ಒಪ್ಪುತ್ತೀರಿ.'),
    signedOut: 'ನಿಮ್ಮ ಸುರಕ್ಷತೆಗಾಗಿ ನಿಮ್ಮನ್ನು ಸೈನ್ ಔಟ್ ಮಾಡಲಾಗಿದೆ. ಮುಂದುವರಿಯಲು ಮತ್ತೆ ಸೈನ್ ಇನ್ ಮಾಡಿ. ನಿಮ್ಮ ಎಲ್ಲಾ ಡೇಟಾ ಸುರಕ್ಷಿತವಾಗಿದೆ.',
    unexpected: 'ಅನಿರೀಕ್ಷಿತ ದೋಷ ಉಂಟಾಗಿದೆ. ದಯವಿಟ್ಟು ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ.',
    acceptTerms: 'ಖಾತೆ ರಚಿಸಲು ದಯವಿಟ್ಟು ನಿಯಮಗಳು ಮತ್ತು ಗೌಪ್ಯತಾ ನೀತಿಯನ್ನು ಒಪ್ಪಿಕೊಳ್ಳಿ.',
    forgotPassword: 'ಪಾಸ್‌ವರ್ಡ್ ಮರೆತಿರಾ?',
    resetTitle: 'ನಿಮ್ಮ ಪಾಸ್‌ವರ್ಡ್ ಮರುಹೊಂದಿಸಿ',
    resetIntro: 'ನಿಮ್ಮ ಖಾತೆಯ ಇಮೇಲ್ ವಿಳಾಸವನ್ನು ನಮೂದಿಸಿ. ಅದರಲ್ಲಿ ದೃಢೀಕರಿಸಿದ ಫೋನ್ ಸಂಖ್ಯೆಗೆ ನಾವು 6 ಅಂಕಿಯ ಕೋಡ್ ಕಳುಹಿಸುತ್ತೇವೆ.',
    sendCode: 'ಕೋಡ್ ಕಳುಹಿಸಿ',
    code6: '6 ಅಂಕಿಯ ಕೋಡ್',
    newPassword: 'ಹೊಸ ಪಾಸ್‌ವರ್ಡ್',
    setPassword: 'ಹೊಸ ಪಾಸ್‌ವರ್ಡ್ ಹೊಂದಿಸಿ',
    resetDone: 'ನಿಮ್ಮ ಪಾಸ್‌ವರ್ಡ್ ಬದಲಾಗಿದೆ. ನೀವು ಸೈನ್ ಇನ್ ಆಗಿದ್ದೀರಿ.',
  );

  static const hi = AuthStrings(
    code: 'hi',
    nativeName: 'हिन्दी',
    meetTitle: 'अपने असिस्टेंट से मिलिए',
    createTitle: 'अपना खाता बनाएँ',
    welcomeBack: 'फिर से स्वागत है',
    oneTap: 'एक टैप में शुरू करें। नए हों या पुराने, बटन वही है।',
    tagline: 'आपका निजी असिस्टेंट — आप जहाँ भी हों।',
    signInToContinue: 'जारी रखने के लिए साइन इन करें।',
    continueGoogle: 'Google से जारी रखें',
    orContinueWith: 'या इससे जारी रखें',
    continueEmail: 'ईमेल से जारी रखें',
    fullName: 'पूरा नाम',
    enterName: 'अपना नाम लिखें।',
    male: 'पुरुष',
    female: 'महिला',
    other: 'अन्य',
    email: 'ईमेल',
    invalidEmail: 'सही ईमेल पता लिखें।',
    password: 'पासवर्ड',
    showPassword: 'पासवर्ड दिखाएँ',
    hidePassword: 'पासवर्ड छिपाएँ',
    enterPassword: 'अपना पासवर्ड लिखें।',
    min8: 'कम से कम 8 अक्षर रखें।',
    consent: LinkedSentence('मैंने ', 'नियम और शर्तें', ' तथा ', 'गोपनीयता नीति', ' पढ़ ली है और स्वीकार की है।'),
    createAccount: 'खाता बनाएँ',
    signIn: 'साइन इन करें',
    signingIn: 'साइन इन हो रहा है',
    haveAccount: 'पहले से खाता है? साइन इन करें',
    newHere: 'MyAssistant पर नए हैं? खाता बनाएँ',
    byContinuing: LinkedSentence('जारी रखकर आप हमारी ', 'शर्तों', ' और ', 'गोपनीयता नीति', ' से सहमत होते हैं।'),
    signedOut: 'आपकी सुरक्षा के लिए आपको साइन आउट किया गया है। जारी रखने के लिए फिर से साइन इन करें। आपका सारा डेटा सुरक्षित है।',
    unexpected: 'कोई अनपेक्षित त्रुटि हुई। कृपया फिर से कोशिश करें।',
    acceptTerms: 'खाता बनाने के लिए कृपया नियम और गोपनीयता नीति स्वीकार करें।',
    forgotPassword: 'पासवर्ड भूल गए?',
    resetTitle: 'अपना पासवर्ड रीसेट करें',
    resetIntro: 'अपने खाते का ईमेल पता दर्ज करें। हम उस पर सत्यापित फ़ोन नंबर पर 6 अंकों का कोड भेजेंगे।',
    sendCode: 'कोड भेजें',
    code6: '6 अंकों का कोड',
    newPassword: 'नया पासवर्ड',
    setPassword: 'नया पासवर्ड सेट करें',
    resetDone: 'आपका पासवर्ड बदल दिया गया है। आप साइन इन हैं।',
  );

  static const ta = AuthStrings(
    code: 'ta',
    nativeName: 'தமிழ்',
    meetTitle: 'உங்கள் உதவியாளரைச் சந்தியுங்கள்',
    createTitle: 'உங்கள் கணக்கை உருவாக்குங்கள்',
    welcomeBack: 'மீண்டும் வருக',
    oneTap: 'ஒரே தட்டலில் உள்ளே வாருங்கள். புதியவரோ பழையவரோ, பொத்தான் ஒன்றுதான்.',
    tagline: 'உங்கள் தனிப்பட்ட உதவியாளர் — நீங்கள் எங்கிருந்தாலும்.',
    signInToContinue: 'தொடர உள்நுழையுங்கள்.',
    continueGoogle: 'Google மூலம் தொடருங்கள்',
    orContinueWith: 'அல்லது இதன் மூலம் தொடருங்கள்',
    continueEmail: 'மின்னஞ்சல் மூலம் தொடருங்கள்',
    fullName: 'முழுப் பெயர்',
    enterName: 'உங்கள் பெயரை உள்ளிடுங்கள்.',
    male: 'ஆண்',
    female: 'பெண்',
    other: 'மற்றவை',
    email: 'மின்னஞ்சல்',
    invalidEmail: 'சரியான மின்னஞ்சல் முகவரியை உள்ளிடுங்கள்.',
    password: 'கடவுச்சொல்',
    showPassword: 'கடவுச்சொல்லைக் காட்டு',
    hidePassword: 'கடவுச்சொல்லை மறை',
    enterPassword: 'உங்கள் கடவுச்சொல்லை உள்ளிடுங்கள்.',
    min8: 'குறைந்தது 8 எழுத்துகளைப் பயன்படுத்துங்கள்.',
    consent: LinkedSentence('', 'விதிமுறைகள் மற்றும் நிபந்தனைகள்', ', ', 'தனியுரிமைக் கொள்கை', ' ஆகியவற்றைப் படித்து ஏற்றுக்கொள்கிறேன்.'),
    createAccount: 'கணக்கை உருவாக்கு',
    signIn: 'உள்நுழை',
    signingIn: 'உள்நுழைகிறது',
    haveAccount: 'ஏற்கெனவே கணக்கு உள்ளதா? உள்நுழை',
    newHere: 'MyAssistant-க்குப் புதியவரா? கணக்கை உருவாக்கு',
    byContinuing: LinkedSentence('தொடர்வதன் மூலம் எங்கள் ', 'விதிமுறைகள்', ', ', 'தனியுரிமைக் கொள்கை', ' ஆகியவற்றை ஏற்கிறீர்கள்.'),
    signedOut: 'உங்கள் பாதுகாப்பிற்காக நீங்கள் வெளியேற்றப்பட்டுள்ளீர்கள். தொடர மீண்டும் உள்நுழையுங்கள். உங்கள் தரவு அனைத்தும் பாதுகாப்பாக உள்ளது.',
    unexpected: 'எதிர்பாராத பிழை ஏற்பட்டது. மீண்டும் முயற்சிக்கவும்.',
    acceptTerms: 'கணக்கை உருவாக்க விதிமுறைகளையும் தனியுரிமைக் கொள்கையையும் ஏற்றுக்கொள்ளுங்கள்.',
    forgotPassword: 'கடவுச்சொல் மறந்துவிட்டதா?',
    resetTitle: 'உங்கள் கடவுச்சொல்லை மீட்டமைக்கவும்',
    resetIntro: 'உங்கள் கணக்கின் மின்னஞ்சல் முகவரியை உள்ளிடவும். அதில் சரிபார்க்கப்பட்ட தொலைபேசி எண்ணுக்கு 6 இலக்கக் குறியீட்டை அனுப்புவோம்.',
    sendCode: 'குறியீட்டை அனுப்பு',
    code6: '6 இலக்கக் குறியீடு',
    newPassword: 'புதிய கடவுச்சொல்',
    setPassword: 'புதிய கடவுச்சொல்லை அமை',
    resetDone: 'உங்கள் கடவுச்சொல் மாற்றப்பட்டது. நீங்கள் உள்நுழைந்துள்ளீர்கள்.',
  );

  static const te = AuthStrings(
    code: 'te',
    nativeName: 'తెలుగు',
    meetTitle: 'మీ అసిస్టెంట్‌ను కలవండి',
    createTitle: 'మీ ఖాతాను సృష్టించండి',
    welcomeBack: 'మళ్లీ స్వాగతం',
    oneTap: 'ఒక్క ట్యాప్‌తో లోపలికి రండి. కొత్తవారైనా పాతవారైనా, బటన్ ఒక్కటే.',
    tagline: 'మీ వ్యక్తిగత అసిస్టెంట్ — మీరు ఎక్కడ ఉన్నా.',
    signInToContinue: 'కొనసాగించడానికి సైన్ ఇన్ చేయండి.',
    continueGoogle: 'Googleతో కొనసాగండి',
    orContinueWith: 'లేదా దీనితో కొనసాగండి',
    continueEmail: 'ఈమెయిల్‌తో కొనసాగండి',
    fullName: 'పూర్తి పేరు',
    enterName: 'మీ పేరు నమోదు చేయండి.',
    male: 'పురుషుడు',
    female: 'స్త్రీ',
    other: 'ఇతర',
    email: 'ఈమెయిల్',
    invalidEmail: 'సరైన ఈమెయిల్ చిరునామా నమోదు చేయండి.',
    password: 'పాస్‌వర్డ్',
    showPassword: 'పాస్‌వర్డ్ చూపించు',
    hidePassword: 'పాస్‌వర్డ్ దాచు',
    enterPassword: 'మీ పాస్‌వర్డ్ నమోదు చేయండి.',
    min8: 'కనీసం 8 అక్షరాలు ఉపయోగించండి.',
    consent: LinkedSentence('నేను ', 'నిబంధనలు & షరతులు', ' మరియు ', 'గోప్యతా విధానం', ' చదివి అంగీకరిస్తున్నాను.'),
    createAccount: 'ఖాతా సృష్టించండి',
    signIn: 'సైన్ ఇన్',
    signingIn: 'సైన్ ఇన్ అవుతోంది',
    haveAccount: 'ఇప్పటికే ఖాతా ఉందా? సైన్ ఇన్',
    newHere: 'MyAssistantకు కొత్తవారా? ఖాతా సృష్టించండి',
    byContinuing: LinkedSentence('కొనసాగించడం ద్వారా మీరు మా ', 'నిబంధనలు', ' మరియు ', 'గోప్యతా విధానం', 'కు అంగీకరిస్తున్నారు.'),
    signedOut: 'మీ భద్రత కోసం మిమ్మల్ని సైన్ అవుట్ చేశాము. కొనసాగించడానికి మళ్లీ సైన్ ఇన్ చేయండి. మీ డేటా అంతా సురక్షితంగా ఉంది.',
    unexpected: 'అనుకోని లోపం జరిగింది. దయచేసి మళ్లీ ప్రయత్నించండి.',
    acceptTerms: 'ఖాతా సృష్టించడానికి దయచేసి నిబంధనలు మరియు గోప్యతా విధానాన్ని అంగీకరించండి.',
    forgotPassword: 'పాస్‌వర్డ్ మర్చిపోయారా?',
    resetTitle: 'మీ పాస్‌వర్డ్‌ను రీసెట్ చేయండి',
    resetIntro: 'మీ ఖాతా ఇమెయిల్ చిరునామాను నమోదు చేయండి. దానిపై ధృవీకరించిన ఫోన్ నంబర్‌కు 6 అంకెల కోడ్ పంపుతాము.',
    sendCode: 'కోడ్ పంపండి',
    code6: '6 అంకెల కోడ్',
    newPassword: 'కొత్త పాస్‌వర్డ్',
    setPassword: 'కొత్త పాస్‌వర్డ్ సెట్ చేయండి',
    resetDone: 'మీ పాస్‌వర్డ్ మార్చబడింది. మీరు సైన్ ఇన్ అయ్యారు.',
  );

  static const ml = AuthStrings(
    code: 'ml',
    nativeName: 'മലയാളം',
    meetTitle: 'നിങ്ങളുടെ അസിസ്റ്റന്റിനെ പരിചയപ്പെടൂ',
    createTitle: 'നിങ്ങളുടെ അക്കൗണ്ട് സൃഷ്ടിക്കൂ',
    welcomeBack: 'വീണ്ടും സ്വാഗതം',
    oneTap: 'ഒറ്റ ടാപ്പിൽ അകത്ത് കയറാം. പുതിയവരായാലും പഴയവരായാലും ബട്ടൺ ഒന്നുതന്നെ.',
    tagline: 'നിങ്ങളുടെ സ്വകാര്യ അസിസ്റ്റന്റ് — നിങ്ങൾ എവിടെയായിരുന്നാലും.',
    signInToContinue: 'തുടരാൻ സൈൻ ഇൻ ചെയ്യൂ.',
    continueGoogle: 'Google വഴി തുടരുക',
    orContinueWith: 'അല്ലെങ്കിൽ ഇതുവഴി തുടരുക',
    continueEmail: 'ഇമെയിൽ വഴി തുടരുക',
    fullName: 'മുഴുവൻ പേര്',
    enterName: 'നിങ്ങളുടെ പേര് നൽകുക.',
    male: 'പുരുഷൻ',
    female: 'സ്ത്രീ',
    other: 'മറ്റുള്ളവ',
    email: 'ഇമെയിൽ',
    invalidEmail: 'ശരിയായ ഇമെയിൽ വിലാസം നൽകുക.',
    password: 'പാസ്‌വേഡ്',
    showPassword: 'പാസ്‌വേഡ് കാണിക്കുക',
    hidePassword: 'പാസ്‌വേഡ് മറയ്ക്കുക',
    enterPassword: 'നിങ്ങളുടെ പാസ്‌വേഡ് നൽകുക.',
    min8: 'കുറഞ്ഞത് 8 അക്ഷരങ്ങൾ ഉപയോഗിക്കുക.',
    consent: LinkedSentence('', 'നിബന്ധനകളും വ്യവസ്ഥകളും', ', ', 'സ്വകാര്യതാ നയം', ' എന്നിവ ഞാൻ വായിച്ച് അംഗീകരിക്കുന്നു.'),
    createAccount: 'അക്കൗണ്ട് സൃഷ്ടിക്കുക',
    signIn: 'സൈൻ ഇൻ',
    signingIn: 'സൈൻ ഇൻ ചെയ്യുന്നു',
    haveAccount: 'ഇതിനകം അക്കൗണ്ട് ഉണ്ടോ? സൈൻ ഇൻ',
    newHere: 'MyAssistant-ൽ പുതിയതാണോ? അക്കൗണ്ട് സൃഷ്ടിക്കുക',
    byContinuing: LinkedSentence('തുടരുന്നതിലൂടെ ഞങ്ങളുടെ ', 'നിബന്ധനകൾ', ', ', 'സ്വകാര്യതാ നയം', ' എന്നിവ നിങ്ങൾ അംഗീകരിക്കുന്നു.'),
    signedOut: 'നിങ്ങളുടെ സുരക്ഷയ്ക്കായി നിങ്ങളെ സൈൻ ഔട്ട് ചെയ്തു. തുടരാൻ വീണ്ടും സൈൻ ഇൻ ചെയ്യൂ. നിങ്ങളുടെ എല്ലാ ഡാറ്റയും സുരക്ഷിതമാണ്.',
    unexpected: 'അപ്രതീക്ഷിതമായ ഒരു പിശക് സംഭവിച്ചു. ദയവായി വീണ്ടും ശ്രമിക്കുക.',
    acceptTerms: 'അക്കൗണ്ട് സൃഷ്ടിക്കാൻ നിബന്ധനകളും സ്വകാര്യതാ നയവും അംഗീകരിക്കുക.',
    forgotPassword: 'പാസ്‌വേഡ് മറന്നോ?',
    resetTitle: 'നിങ്ങളുടെ പാസ്‌വേഡ് പുനഃസജ്ജമാക്കുക',
    resetIntro: 'നിങ്ങളുടെ അക്കൗണ്ടിന്റെ ഇമെയിൽ വിലാസം നൽകുക. അതിൽ സ്ഥിരീകരിച്ച ഫോൺ നമ്പറിലേക്ക് ഞങ്ങൾ 6 അക്ക കോഡ് അയയ്ക്കും.',
    sendCode: 'കോഡ് അയയ്ക്കുക',
    code6: '6 അക്ക കോഡ്',
    newPassword: 'പുതിയ പാസ്‌വേഡ്',
    setPassword: 'പുതിയ പാസ്‌വേഡ് സജ്ജമാക്കുക',
    resetDone: 'നിങ്ങളുടെ പാസ്‌വേഡ് മാറ്റി. നിങ്ങൾ സൈൻ ഇൻ ചെയ്തു.',
  );
}

/// A sentence with two links in it: before [first] middle [second] after.
class LinkedSentence {
  const LinkedSentence(this.before, this.first, this.middle, this.second, this.after);
  final String before, first, middle, second, after;

  /// The whole sentence as plain text (tests, screen readers).
  String get plain => '$before$first$middle$second$after';
}
