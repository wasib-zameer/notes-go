# NotesGo — Refactor Plan (Feature-first · MVVM · Riverpod)

Ye file NotesGo ko phase by phase naye structure pe le jane ke liye hai.
Har phase alag se karwao: neeche wala **"Prompt"** copy kar ke Claude ko do, kaam hone ke baad
**"Done when"** aur **QA checklist** check karo, phir agla phase.

> Golden rule: **har phase ke baad app bilkul pehle jaisi chale.** Koi naya feature nahi,
> koi design change nahi, koi database path change nahi. Sirf code ki banawat badlegi.

---

## 1. Decisions

| Topic | Choice | Why |
|---|---|---|
| State management | **Riverpod** (`flutter_riverpod` ^3) — `Notifier`, `AsyncNotifier`, `StreamProvider`, no codegen | State + DI + testing in one package, no `BuildContext` needed in services |
| Pattern | **MVVM** | Flutter UI is declarative; ViewModel exposes state, View just renders |
| Folders | **Feature-first** + shared `core/` | Each feature owns its data, viewmodels and views |
| Navigation | Keep current `Navigator` (go_router optional, Phase 9) | Avoid changing behaviour during refactor |
| Models | Plain immutable classes with `copyWith` (freezed optional, Phase 9) | No build_runner for now |

### MVVM layers

```
View (ConsumerWidget)  →  ViewModel (Notifier)  →  Repository  →  Service
   UI only                 UI state + actions        feature data      Firebase / Billing / Ads / Notifications
```

- **View** — widgets only. Reads state with `ref.watch`, calls `ref.read(vm.notifier).action()`. No Firebase imports.
- **ViewModel** — immutable state class + actions. No `BuildContext`, no widgets. Talks only to repositories.
- **Repository** — one per feature. Maps Firebase data ↔ models. Owns offline/sync details for that feature.
- **Service** — thin reusable wrappers in `core/services` (auth, database, billing, ads, notifications).

---

## 2. Target folder structure

```
lib/
├── main.dart                       init Firebase/services, runApp(ProviderScope(child: NotesGoApp()))
├── firebase_options.dart           ⚠ stays here (flutterfire + firebase.json point to this path)
├── app/
│   ├── app.dart                    MaterialApp, theme, builder (UiScale + BannerLayer), observers
│   ├── auth_gate.dart              splash → onboarding → login → setup → shell
│   └── shell/shell_view.dart       bottom tabs
├── core/
│   ├── config/app_config.dart      domain, version, ad IDs, product IDs, legal URLs, support email, pro-grant emails
│   ├── theme/                      app_colors.dart, app_text_styles.dart, app_theme.dart, theme_provider.dart
│   ├── services/
│   │   ├── firebase/               auth_service.dart, database_service.dart
│   │   ├── billing/                billing_service.dart, billing_store.dart, billing_stub.dart, billing_types.dart
│   │   ├── ads/                    ads_service.dart, ads_mobile.dart, ads_stub.dart, ads_types.dart
│   │   └── notifications/          notification_service.dart
│   ├── utils/                      markdown.dart, text.dart, export.dart
│   └── widgets/                    wobbly.dart, grain.dart, icons.dart, common.dart (split later), ui_scale.dart
└── features/
    ├── auth/                       login + username setup
    ├── onboarding/
    ├── notes/                      home, editor, trash, reminders, templates
    ├── search/
    ├── publishing/                 published list, public note, author page, report
    ├── settings/                   settings, themes & style, account
    └── pro/                        pro screen, entitlement
```

Every feature uses the same inside layout:

```
features/<name>/
├── data/
│   ├── models/…
│   └── <name>_repository.dart
└── presentation/
    ├── viewmodels/<screen>_viewmodel.dart
    ├── views/<screen>_view.dart
    └── widgets/…
```

### Naming

| Kind | File | Class |
|---|---|---|
| Screen | `editor_view.dart` | `EditorView` |
| ViewModel | `editor_viewmodel.dart` | `EditorViewModel` + `EditorState` + `editorViewModelProvider` |
| Repository | `notes_repository.dart` | `NotesRepository` + `notesRepositoryProvider` |
| Service | `database_service.dart` | `DatabaseService` + `databaseServiceProvider` |

Providers live in the same file as the class they provide.

---

## 3. Current → new file map

| Current | New |
|---|---|
| `main.dart` | `main.dart` + `app/app.dart` + `app/auth_gate.dart` |
| `config.dart` | `core/config/app_config.dart` |
| `theme/ng_theme.dart` | `core/theme/*` |
| `util/markdown.dart`, `util/text.dart`, `util/export.dart` | `core/utils/*` |
| `util/reminders.dart` | `core/services/notifications/notification_service.dart` (scheduling) + `features/notes` (reminder rules) |
| `util/templates.dart` | `features/notes/data/templates.dart` |
| `widgets/wobbly, grain, icons, common, ui_scale` | `core/widgets/*` |
| `widgets/note_cards.dart`, `widgets/reminder_sheet.dart` | `features/notes/presentation/widgets/*` |
| `widgets/page_look.dart` | `features/publishing/presentation/widgets/page_look.dart` |
| `services/billing_*`, `services/ads_*` | `core/services/billing/*`, `core/services/ads/*` |
| `services/pro_service.dart` | `features/pro/…` (viewmodel + repository) |
| `data/models.dart` → `Note` | `features/notes/data/models/note.dart` |
| `data/models.dart` → `AppSettings` | `features/settings/data/models/app_settings.dart` |
| `data/models.dart` → `PublicNote`, `PublicProfile`, `PageLook` | `features/publishing/data/models/*` |
| `data/app_state.dart` | split into repositories + viewmodels (Phases 2–8), then deleted |
| `screens/shell.dart` | `app/shell/shell_view.dart` |
| `screens/splash, onboarding` | `features/onboarding/presentation/views/*` |
| `screens/auth_screen.dart` | `features/auth/presentation/views/login_view.dart`, `setup_profile_view.dart` |
| `screens/home, editor, trash` | `features/notes/presentation/views/*` |
| `screens/search_screen.dart` | `features/search/presentation/views/search_view.dart` |
| `screens/published, public_note, author` | `features/publishing/presentation/views/*` |
| `screens/settings, themes` | `features/settings/presentation/views/*` |
| `screens/pro_screen.dart` | `features/pro/presentation/views/pro_view.dart` |

---

## 4. Rules for every phase

1. **No behaviour change.** Same screens, same text, same design, same Firebase paths (`users/`, `usernames/`, `profiles/`, `publicNotes/`, `lockedNotes/`, `views/`), same public URLs.
2. **Do not touch:** `android/` signing, `key.properties`, `google-services.json`, `firebase_options.dart`, `database.rules.json`, `web/*.html`.
3. Keep: offline persistence + `keepSynced`, optimistic writes, reminder rescheduling, ads hidden for Pro, Pro grant emails, debug "pretend Pro".
4. `flutter analyze` must have **no new errors/warnings** after each phase.
5. While migrating, `AppState` may still exist; new code must **not** add anything new to it.
6. One git commit per phase: `refactor(phase-N): <title>`.
7. Don't bump the app version during refactor phases (only in Phase 8).

---

## 5. Phases

### Phase 0 — Baseline
**Goal:** safe starting point.
- New branch `refactor/mvvm-riverpod`, tag current code `pre-refactor`.
- Run `flutter analyze`, save the warning count as baseline.
- Run the QA checklist (section 6) once on the current app.

**Prompt:**
> Read `REFACTOR_PLAN.md`. Do Phase 0 only: tell me the git commands to create branch `refactor/mvvm-riverpod` and tag `pre-refactor`, and list every place that uses `AppState.I` grouped by feature, so we know the size of the migration. Don't change any code.

---

### Phase 1 — Core folders + Riverpod setup
**Goal:** move shared code into `core/`, add Riverpod. Logic stays the same.
- Add `flutter_riverpod` to `pubspec.yaml`; wrap `runApp` in `ProviderScope`.
- Split `main.dart` into `main.dart`, `app/app.dart`, `app/auth_gate.dart`; move shell to `app/shell/`.
- Move config, theme, utils, shared widgets, billing/ads services to `core/` as per the file map. Update all imports.
- `firebase_options.dart` stays at `lib/`.

**Done when:** app builds, every screen works exactly as before, no file left in old `config.dart`, `theme/`, `util/`, `widgets/` (except feature widgets still waiting for their phase), `services/`.

**Prompt:**
> Read `REFACTOR_PLAN.md` and follow its rules. Do **Phase 1 only**: add flutter_riverpod, wrap the app in ProviderScope, split main.dart into app/app.dart and app/auth_gate.dart, and move config, theme, utils, shared widgets and billing/ads services into `core/` exactly as in the file map. Pure moves + import fixes, no logic changes. Keep `lib/firebase_options.dart` where it is. At the end list every moved file (old → new).

---

### Phase 2 — Core services as providers
**Goal:** Firebase and platform code behind services.
- `AuthService` (Google sign-in, sign-out, reauth, auth state stream, delete user).
- `DatabaseService` (RTDB instance, persistence/keepSynced setup, ref helpers, multi-path update).
- `NotificationService` (init, permissions, schedule/cancel; iOS 60 / Android 300 cap stays).
- Providers for billing and ads services.
- `AppState` starts using these services internally (so behaviour stays the same).

**Done when:** no `FirebaseAuth.instance`, `FirebaseDatabase.instance` or `FlutterLocalNotificationsPlugin` used outside `core/services/`.

**Prompt:**
> Read `REFACTOR_PLAN.md`. Do **Phase 2 only**: create AuthService, DatabaseService and NotificationService in `core/services/` with Riverpod providers, plus providers for the existing billing and ads services. Move the Firebase/notification calls out of AppState and util/reminders into these services and make AppState call them, so behaviour is unchanged. No screen changes.

---

### Phase 3 — Settings + theme
**Goal:** first full feature on MVVM.
- `features/settings/data/models/app_settings.dart`, `settings_repository.dart` (read/write `users/{uid}/settings`).
- `SettingsViewModel` (desk/theme, fonts, card style, defaults, morning/evening times, large layout).
- `core/theme/theme_provider.dart` derives palette + fonts from settings; `app.dart` watches it.
- Move `settings_screen` and `themes_screen` to `features/settings/presentation/views/` as `ConsumerWidget`s.
- Pro-gated theme options read Pro from the existing source for now (Phase 7 replaces it).

**Done when:** changing theme/fonts/defaults works and syncs like before; settings code removed from `AppState`.

**Prompt:**
> Read `REFACTOR_PLAN.md`. Do **Phase 3 only**: move settings and theme to MVVM — AppSettings model, SettingsRepository, SettingsViewModel, theme_provider, and SettingsView / ThemesView as ConsumerWidgets. Remove the settings parts from AppState. Same UI, same Firebase paths.

---

### Phase 4 — Auth + onboarding + profile
**Goal:** sign-in flow on MVVM.
- `AuthRepository` (sign in/out, current user stream), `ProfileRepository` (username check/claim, create/update profile, delete account — keep the multi-path delete).
- `authStateProvider` (stream), `LoginViewModel`, `SetupProfileViewModel`, `OnboardingViewModel` (seen flag in SharedPreferences).
- `auth_gate.dart` decides the screen with `ref.watch` instead of `AppState`.
- Keep the error code toast on sign-in failure.

**Done when:** fresh install → splash → onboarding → Google login → username → notes works; logout and delete account work.

**Prompt:**
> Read `REFACTOR_PLAN.md`. Do **Phase 4 only**: move auth, onboarding and profile setup to MVVM (AuthRepository, ProfileRepository, authStateProvider, LoginViewModel, SetupProfileViewModel, OnboardingViewModel) and make auth_gate use Riverpod. Keep the sign-in error code toast and the account-delete behaviour exactly as now. Remove these parts from AppState.

---

### Phase 5 — Notes (biggest phase)
**Goal:** notes, editor, trash, search, reminders on MVVM.
- `Note` model, `NotesRepository` (stream of notes, create/update/trash/restore/delete, 30-day trash cleanup, offline + optimistic writes).
- ViewModels: `NotesListViewModel` (home: filters, folders, sort), `EditorViewModel` (draft, autosave, markdown, checklist, paper/pattern, templates), `TrashViewModel`, `SearchViewModel`.
- Reminders: `RemindersController` (provider) listens to notes and calls `NotificationService` to reschedule (same rules, same cap, same queue).
- Move views + `note_cards`, `reminder_sheet`, templates into `features/notes` / `features/search`.

**Done when:** create/edit/delete/restore notes, checklist, templates, search, reminders (one-time + repeat) all work, offline edit syncs later.

**Prompt:**
> Read `REFACTOR_PLAN.md`. Do **Phase 5 only**: move notes, editor, trash, search and reminders to MVVM (Note model, NotesRepository, NotesListViewModel, EditorViewModel, TrashViewModel, SearchViewModel, RemindersController using NotificationService). Keep offline/optimistic writes, the 30-day trash rule and reminder rescheduling exactly as now. Remove these parts from AppState. Split into several commits if large.

---

### Phase 6 — Publishing
**Goal:** public notes on MVVM.
- Models `PublicNote`, `PublicProfile`, `PageLook`; `PublishingRepository` (publish/unpublish, public/unlisted/password, locked notes, page look, views +1, public page data).
- ViewModels: `PublishedViewModel`, `PublicNoteViewModel` (incl. unlock + report link), `AuthorViewModel`.
- Move views + `page_look` widget.

**Done when:** publish/unpublish, password notes, public page, view counts, report link work on both app and `notesgo.web.app`.

**Prompt:**
> Read `REFACTOR_PLAN.md`. Do **Phase 6 only**: move publishing to MVVM (PublishingRepository, PublishedViewModel, PublicNoteViewModel, AuthorViewModel, related models and views). Firebase paths and public URLs must stay the same; web build must still work. Remove these parts from AppState.

---

### Phase 7 — Pro + ads
**Goal:** one source of truth for Pro.
- `EntitlementRepository` (store purchases, restore/verify, offline-safe — no revoke when offline).
- `proProvider` = store **or** granted email (`kProGrantEmails`) **or** debug pretend-Pro.
- `ProViewModel` (products, buy, restore, messages); move `pro_screen` + `requirePro`/`ProTag` to `features/pro`.
- Ads visibility watches `proProvider`; route-aware banner logic unchanged.

**Done when:** buying/restoring works (license tester), `playreview.onthego@gmail.com` gets Pro, ads hidden for Pro, Pro features gated as before.

**Prompt:**
> Read `REFACTOR_PLAN.md`. Do **Phase 7 only**: move Pro and ads to MVVM — EntitlementRepository, proProvider (store + granted emails + debug), ProViewModel, ProView, and make ads and all Pro gates watch proProvider. Behaviour must stay the same. Remove pro/ads parts from AppState.

---

### Phase 8 — Remove AppState + release
**Goal:** finish.
- Delete `data/app_state.dart` and any leftover old folders.
- `flutter analyze` clean, run full QA checklist (Android + web).
- Bump version in `pubspec.yaml` + `app_config.dart`, build AAB.

**Prompt:**
> Read `REFACTOR_PLAN.md`. Do **Phase 8 only**: remove AppState and all leftover old folders, fix anything still using them, make `flutter analyze` clean, and bump the version (patch + build number) in pubspec.yaml and app_config.dart. Then give me the final folder tree.

---

### Phase 9 — Optional extras
- **go_router** for clean web URLs (`/@user`, `/@user/slug`) and deep links.
- **freezed** for models/states.
- **Tests:** unit tests for repositories (fake services) and viewmodels.

---

## 6. QA checklist (run after every phase)

- [ ] Fresh install: splash → onboarding → Google sign-in → username setup
- [ ] Create, edit, delete, restore a note; empty trash
- [ ] Folders, tags, colours, markdown, links
- [ ] Search finds notes
- [ ] Reminder: one-time + daily, rings on time (release build)
- [ ] Offline: airplane mode, edit a note, back online → syncs
- [ ] Publish public + unlisted + password note; open on notesgo.web.app; view count goes up; Report link opens email
- [ ] Unpublish → link stops working
- [ ] Light/dark + Pro themes, fonts, card styles
- [ ] Pro screen loads prices, restore works; Pro features unlocked for Pro, locked for free
- [ ] Banner ad shows for free, hidden for Pro
- [ ] Export all notes (.zip)
- [ ] Settings links: Privacy, Terms, Contact
- [ ] Logout and log back in; delete account (test account only)
- [ ] `flutter build web --release` works
- [ ] `flutter analyze` — no new issues

---

## 7. Progress

| Phase | Status | Commit |
|---|---|---|
| 0 Baseline | ✅ (analyze baseline: 14 infos, 0 warnings, 0 errors) | `cc9a5fe` · tag `pre-refactor` |
| 1 Core + Riverpod | ✅ | `f647f00` |
| 2 Core services | ✅ | `4e789c7` |
| 3 Settings + theme | ✅ | `1944eb3` |
| 4 Auth + onboarding | ✅ | `6a462ee` |
| 5 Notes | ✅ | `6e82ce7` · `9731c77` |
| 6 Publishing | ✅ | `5b49108` |
| 7 Pro + ads | ✅ | `cf5a28f` |
| 8 Remove AppState | ✅ (analyze: no issues · v1.0.5+6) | `dea8147` |
| 9 Optional | ⬜ | |
