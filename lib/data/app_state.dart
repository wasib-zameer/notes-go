/// What is left of the old app-wide state: nothing. Every part has moved to
/// Riverpod (Phases 3–7); this file and app_container.dart go in Phase 8.
///
/// Realtime Database layout:
///   users/{uid}/profile            {name, username, bio, since}       (ProfileRepository)
///   users/{uid}/settings           {dark, grain, handTitles, …}       (SettingsRepository)
///   users/{uid}/notes/{noteId}     Note                               (NotesRepository)
///   users/{uid}/recent             [search, …]                        (SearchRepository)
///   users/{uid}/pro                {active, product, checkedAt}       (EntitlementRepository)
///   usernames/{username}           uid                                (ProfileRepository)
///   profiles/{username}            {name, bio, since, uid, look, notes/{slug}: summary}   (public)
///   publicNotes/{username}/{slug}  published copy                     (PublishingRepository)
///   lockedNotes/{username}/{slug}/{sha256(password)}  {content}       (PublishingRepository)
///   views/{username}/{slug}        read count                         (PublishingRepository)
class AppState {
  AppState._();
}
