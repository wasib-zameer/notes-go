import 'package:flutter/foundation.dart' show kDebugMode;

/// Public links look like  `<host>/@username/note-slug`
///
/// Leave empty to use your Firebase Hosting address automatically
/// (`https://<project-id>.web.app`). If you connect your own domain in
/// Firebase Hosting later, put it here without "https://", e.g. 'notesgo.com'.
const String kPublicDomain = 'notesgo.web.app';

const String kAppVersion = '1.0.5';

/// Whole-app size on phones (1.0 = the design's full size).
const double kCompactScale = 0.86;

// ───────────────────────────── Ads (AdMob) ─────────────────────────────
// Debug builds always use Google's TEST ad unit, so tapping ads while you
// develop never breaks AdMob's rules. Release builds use NotesGo's own unit.
// (The AdMob App ID lives in android/app/src/main/AndroidManifest.xml.)
const String _testBannerAndroid = 'ca-app-pub-3940256099942544/9214589741';
const String _testBannerIos = 'ca-app-pub-3940256099942544/2435281174';

const String kAdBannerAndroid = kDebugMode ? _testBannerAndroid : 'ca-app-pub-9889452025818043/2407078898';
// No iOS ad unit yet — iOS keeps the test unit until one is created in AdMob.
const String kAdBannerIos = _testBannerIos;

// ───────────────────────────── NotesGo Pro ─────────────────────────────
// Product ids — create these exactly in Google Play Console.
const String kProMonthly = 'notesgo_pro_monthly'; // subscription
const String kProYearly = 'notesgo_pro_yearly'; // subscription
const String kProLifetime = 'notesgo_pro_lifetime'; // one-time product
const Set<String> kProProducts = {kProMonthly, kProYearly, kProLifetime};

// Legal pages (served from web/ by Firebase Hosting, cleanUrls on).
const String kPrivacyUrl = 'https://$kPublicDomain/privacy';
const String kTermsUrl = 'https://$kPublicDomain/terms';
const String kDeleteAccountUrl = 'https://$kPublicDomain/delete-account';
const String kSupportEmail = 'wasibhussain3@gmail.com';

// Google accounts that always get Pro for free (store review / test accounts).
// Emails come from Google sign-in, so they can't be faked. Keep lowercase.
const Set<String> kProGrantEmails = {'playreview.onthego@gmail.com'};
