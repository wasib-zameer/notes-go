/// Public links look like  <host>/@username/note-slug
///
/// Leave empty to use your Firebase Hosting address automatically
/// (https://<project-id>.web.app). If you connect your own domain in
/// Firebase Hosting later, put it here without "https://", e.g. 'notesgo.com'.
const String kPublicDomain = 'notesgo.web.app';

const String kAppVersion = '1.0';

/// Whole-app size on phones (1.0 = the design's full size).
const double kCompactScale = 0.86;

// ───────────────────────────── Ads (AdMob) ─────────────────────────────
// These are Google's official TEST ids — safe while developing.
// Replace them with your own from admob.google.com before releasing
// (and the App ID in AndroidManifest.xml / ios Info.plist too).
const String kAdBannerAndroid = 'ca-app-pub-3940256099942544/9214589741';
const String kAdBannerIos = 'ca-app-pub-3940256099942544/2435281174';

// ───────────────────────────── NotesGo Pro ─────────────────────────────
// Product ids — create these exactly in Google Play Console.
const String kProMonthly = 'notesgo_pro_monthly'; // subscription
const String kProYearly = 'notesgo_pro_yearly'; // subscription
const String kProLifetime = 'notesgo_pro_lifetime'; // one-time product
const Set<String> kProProducts = {kProMonthly, kProYearly, kProLifetime};
