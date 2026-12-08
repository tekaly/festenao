import 'package:festenao_common/festenao_firebase_rest.dart';
import 'package:http/http.dart' show Client;
import 'package:tkcms_common/tkcms_firebase.dart';

export '../src/firebase/festenao_service_account.dart'
    show
        festenaoServiceAccountEncMap,
        festenaoServiceAccountEncType,
        festenaoServiceAccountMapDecode,
        festenaoServiceAccountMapError,
        festenaoServiceAccountMapFromEncMap,
        festenaoServiceAccountMapFromText,
        festenaoServiceAccountMapIsEnc,
        festenaoServiceAccountTextError;

/// Initializes Firebase of [projectId] through the rest apis, as whoever
/// [client] authorizes its requests as: the Google OAuth token of a user
/// owning the project, no service account.
///
/// The client is typically a `GoogleAccessTokenClient`
/// (tekartik_firebase_tools_common) on the `firebase login` account or the
/// gcloud one. That user is an admin there through the Google apis:
/// firestore lists the documents that do not exist, auth lists, creates and
/// deletes users. [options] gives the storage bucket.
///
/// Returns an initialized [FirebaseContext] instance; deleting its app
/// leaves [client] open, its owner closes it.
Future<FirebaseContext> festenaoInitFirebaseWithClient({
  required String projectId,
  required Client client,
  FirebaseAppOptions? options,
}) async {
  var firebaseAdmin = firebaseRest;
  var firebaseApp = firebaseAdmin.initializeAppWithClient(
    client,
    projectId: projectId,
    options: options,
  );
  return FirebaseServicesContext(
    firebase: firebaseAdmin,
    firestoreService: firestoreServiceRest,
    storageService: storageServiceRest,
    // An admin: it lists the users.
    authService: firebaseAuthServiceRestAdmin,
    firebaseApp: firebaseApp,
  ).initContext();
}

/// Initializes Firebase using a service account credentials map [serviceAccountMap].
///
/// [serviceAccountMap] map containing service account credentials JSON.
///
/// Returns an initialized [FirebaseContext] instance.
Future<FirebaseContext> festenaoInitFirebaseWithServiceAccount({
  required Map serviceAccountMap,
}) async {
  var firebaseAdmin = firebaseRest;

  var firebaseApp = await firebaseAdmin.initializeAppWithServiceAccountMap(
    serviceAccountMap,
  );
  //await firebaseAdmin.credential.applicationDefault()?.getAccessToken();
  return FirebaseServicesContext(
    firebase: firebaseAdmin,
    firestoreService: firestoreServiceRest,
    storageService: storageServiceRest,
    // An admin: it lists the users.
    authService: firebaseAuthServiceRestAdmin,
    firebaseApp: firebaseApp,
  ).initContext();
}
