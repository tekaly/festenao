import 'package:festenao_common/festenao_firebase.dart';
import 'package:tekartik_common_utils/env_utils.dart';
import 'package:tekartik_firebase_functions_call_rest/functions_call_rest.dart';

import '../festenao_firebase_rest.dart';

export 'package:tekartik_firebase_auth_rest/auth_rest.dart';
export 'package:tekartik_firebase_firestore_rest/firestore_rest.dart';
export 'package:tekartik_firebase_rest/firebase_rest.dart';
export 'package:tekartik_firebase_storage_rest/storage_rest.dart';

/// Initializes Firebase IO with a service account map.
///
/// Returns a [FirebaseContext] containing the initialized Firebase services.
Future<FirebaseContext> festenaoInitFirebaseRest({
  /// Optional Firebase app options.
  FirebaseAppOptions? options,
}) async {
  var firebase = firebaseRest;

  return FirebaseServicesContext(
    firebase: firebase,
    appOptions: options,
    firestoreService: firestoreServiceRest,
    authService: firebaseAuthServiceRest,
    storageService: storageServiceRest,
  ).init();
}

/// festenao services
///
/// [googleAuthOptions] signs a Google account in as itself (a developer
/// tool: the Google id as uid, the security rules bypassed,
/// [GoogleAuthProviderRestIo]). [googleUserAuthOptions], the id and secret
/// of a "Desktop app" OAuth client of the firebase project, signs the users
/// of an app in with Google from a desktop (the same firebase user as a
/// Google sign in on the web, the rules applied,
/// [GoogleIdpAuthProviderRestIo]): the basic sign in screen then offers
/// Google. Both are left out on the web.
Future<FirebaseServicesContext> festenaoInitFirebaseServicesContextRest({
  required FirebaseAppOptions appOptions,
  GoogleAuthOptions? googleAuthOptions,
  GoogleAuthOptions? googleUserAuthOptions,
}) async {
  var firebase = firebaseRest;
  var firestoreService = firestoreServiceRest;
  var storageService = storageServiceRest;
  var functionsCallService = firebaseFunctionsCallServiceRest;
  var authService = FirebaseAuthServiceRest(
    persistence: FirebaseRestAuthPersistenceFile(),
    providers: () => <AuthProviderRest>[
      // Email and password, and the user a Google sign in of
      // [googleUserAuthOptions] gives.
      BuiltInAuthProviderRest(),
      if (!kDartIsWeb && (googleAuthOptions != null))
        GoogleAuthProviderRestIo(
          options: googleAuthOptions,
          credentialPath:
              '.local/google_auth_firebase_${appOptions.projectId}.json',
        ),
      if (!kDartIsWeb && (googleUserAuthOptions != null))
        GoogleIdpAuthProviderRestIo(options: googleUserAuthOptions),
    ],
  );
  var firebaseServicesContext = FirebaseServicesContext(
    appOptions: appOptions,
    firebase: firebase,
    authService: authService,
    firestoreService: firestoreService,
    storageService: storageService,
    functionsCallService: functionsCallService,
    functionsCallRegion: regionBelgium,
  );
  return firebaseServicesContext;
}

/// Festenao rest app ([festenaoInitFirebaseServicesContextRest] for
/// [googleAuthOptions] and [googleUserAuthOptions]).
Future<FirebaseContext> festenaoInitFirebaseRestApp({
  required FirebaseAppOptions appOptions,
  GoogleAuthOptions? googleAuthOptions,
  GoogleAuthOptions? googleUserAuthOptions,
}) async {
  var firebaseServicesContext = await festenaoInitFirebaseServicesContextRest(
    appOptions: appOptions,
    googleAuthOptions: googleAuthOptions,
    googleUserAuthOptions: googleUserAuthOptions,
  );
  return await firebaseServicesContext.init();
}
