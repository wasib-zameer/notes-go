import 'package:firebase_core/firebase_core.dart';

import '../../../core/config/app_config.dart';

/// Public web links, shown without the scheme:
///   {host}/@username          author page
///   {host}/@username/slug     one note
///
/// The host is [kPublicDomain] when set, else the Firebase Hosting site
/// ({projectId}.web.app). The web app routes these paths in app.dart.
class PublicLinks {
  PublicLinks._();

  static String get host {
    if (kPublicDomain.isNotEmpty) return kPublicDomain;
    try {
      return '${Firebase.app().options.projectId}.web.app';
    } catch (_) {
      return 'notesgo.web.app';
    }
  }

  static String profileLink(String username) => '$host/@$username';
  static String noteLink(String username, String slug) => '$host/@$username/$slug';
  static String https(String link) => 'https://$link';
}
