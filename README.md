# NotesGo

A handmade notebook for private thoughts — and a small stage for the ones you want to share.
Built with Flutter + Firebase (Auth with Google, Realtime Database, Hosting), following the
NotesGo design exactly (paper colours, wobbly edges, Patrick Hand + DM Sans, sketch icons).

Text, links, lists, headings and code only — **no image or file uploads**.

---

## 1. Firebase setup (one time)

1. Go to <https://console.firebase.google.com> → **Add project** (e.g. `notesgo`).
2. **Build → Authentication → Get started → Sign-in method → Google → Enable**.
3. **Build → Realtime Database → Create database** (pick a location, start in *locked mode*).
   Create the database **before** step 5 so its URL ends up in the config.
4. Install the tools (once):
   ```bash
   npm install -g firebase-tools
   dart pub global activate flutterfire_cli
   firebase login
   ```
5. In this folder:
   ```bash
   flutterfire configure --project=<your-project-id>
   ```
   Pick **android, ios, web**. This replaces `lib/firebase_options.dart`
   and adds `google-services.json` / `GoogleService-Info.plist`.
   If it rewrites `firebase.json`, make sure the `database` and `hosting` blocks below are still in it.
6. Upload the security rules:
   ```bash
   firebase deploy --only database
   ```

### Google sign-in on Android
Add your debug (and later release) **SHA-1 and SHA-256** in
Firebase console → Project settings → Your apps → Android app → *Add fingerprint*:
```bash
cd android && ./gradlew signingReport
```
Then run `flutterfire configure` again so `google-services.json` is refreshed.

### Google sign-in on iOS
Open `ios/Runner/GoogleService-Info.plist`, copy `REVERSED_CLIENT_ID`, and add it to
`ios/Runner/Info.plist` as a URL scheme (`CFBundleURLTypes`).

---

## 2. Run the app
```bash
flutter pub get
flutter run
```

## 3. Public links (Firebase Hosting)
Published notes get links like `https://<project-id>.web.app/@username/note-slug`.
The web build of this same app shows the reader page — no login needed.
```bash
flutter build web --release
firebase deploy --only hosting
```
Using your own domain later? Connect it in Firebase Hosting and set `kPublicDomain` in `lib/core/config/app_config.dart`.

---

## How data is stored (Realtime Database)

| Path | What | Who can read |
|---|---|---|
| `users/{uid}/profile` | name, username, bio | only you |
| `users/{uid}/settings` | dark mode, paper texture, handwritten titles, keep-offline, grid/list, next paper colour | only you |
| `users/{uid}/notes/{id}` | every note (markdown text, folder, tags, colour, pin, favourite, visibility, trash) | only you |
| `users/{uid}/recent` | recent searches | only you |
| `usernames/{username}` | claims a username | everyone |
| `profiles/{username}` | public page + list of **Public** notes | everyone |
| `publicNotes/{username}/{slug}` | published copy (Public or Unlisted) | anyone with the exact link |
| `lockedNotes/{username}/{slug}/{key}` | text of password-protected notes; the key is a hash of the password | only someone who knows the password |

Notes are written to the phone first (offline persistence) and sync when online —
the header chip shows **Synced / Saving… / Offline · N**.
Trash keeps notes for 30 days, then they're removed automatically.

## Project layout
```
lib/
  main.dart               app start: Firebase, ProviderScope, reminders, Pro, ads
  app/                    MaterialApp, auth gate, bottom-tab shell
  core/
    config/               app_config.dart — domain, version, ad + product ids, legal URLs
    theme/                colours (light + dark desk), fonts, theme provider
    services/             Firebase auth + database, billing, ads, notifications, storage
    utils/                markdown, export (.md/.txt/.pdf/.zip), text helpers
    widgets/              wobbly borders, paper grain, sketch icons, buttons, sheets
  features/               one folder per feature (MVVM + Riverpod):
                          auth, onboarding, notes, search, publishing, settings, pro
    <feature>/data/                     models + repository (Firebase reads/writes)
    <feature>/presentation/viewmodels/  UI state + actions
    <feature>/presentation/views/       screens
database.rules.json       security rules
firebase.json             rules + hosting config
```

## Reminders
- Open a note → **Remind me** chip (or ⋯ → Add a reminder): Later today, Tomorrow, Next week or any date & time, with repeat (daily / weekly / monthly / yearly).
- Rings as a **local notification** on the phone — no server, works offline, survives restarts.
- Times are stored as local clock times (e.g. 8:00 AM), so they ring at 8:00 AM in whatever timezone the phone is in.
- Saved with the note in Realtime Database, so every phone you sign in on schedules them too.
- Web shows reminders on notes but can't ring (browsers can't wake up when closed).
- Settings → Reminders: notification permission, exact times (Android 12+), default "Tomorrow" / "Later today" times.

## NotesGo Pro & ads
Pro (Google Play Billing via `in_app_purchase`): graph/dotted paper, 8 extra paper colours, kraft desk,
templates, checklists, public page look (colour + title font), view counts, password notes,
hiding "written in NotesGo", and no ads.
Free users see an adaptive AdMob banner on the Notes screen, under the New note button.

- Product ids live in `lib/core/config/app_config.dart` (`notesgo_pro_monthly`, `notesgo_pro_yearly`, `notesgo_pro_lifetime`).
- Ad ids: `lib/core/config/app_config.dart` (banner unit) + `AndroidManifest.xml` / `ios/Runner/Info.plist` (App ID).
  They are Google's test ids until you replace them.
- Debug builds have Settings → Account → "Debug: pretend Pro" to try the Pro features.
- New database rules for view counts: run `firebase deploy --only database` again.
