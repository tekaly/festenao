import 'package:festenao_firebase_auth_firestore_functions_flutter/festenao_firebase_auth_firestore_functions_flutter.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:idb_shim/sdb.dart';
import 'package:tekartik_firebase_auth_rest/auth_rest.dart';
import 'package:tekartik_firebase_storage_rest/storage_firebase_rest.dart'
    show FirebaseStorageFirebaseRest;
import 'package:tkcms_common/tkcms_firebase.dart' show FirebaseContext;

void main() {
  test('not flutterfire in a vm test', () {
    expect(firebaseAuthFirestoreFunctionsFlutterSupported, isFalse);
  });

  test('rest: auth, firestore and the functions call of the project', () async {
    var context = await initFirebaseAuthFirestoreFunctionsRest(
      options: const FirebaseOptions(
        apiKey: 'test-api-key',
        appId: '1:123:web:456',
        messagingSenderId: '123',
        projectId: 'demo-festenao-aff',
      ),
      functionsCallRegion: 'europe-west1',
      sdbFactory: newSdbFactoryMemory(),
    );
    expect(context.firebaseApp.options.projectId, 'demo-festenao-aff');
    expect(context.firestore, isNotNull);
    expect(context.functionsCall, isNotNull);
    expect(context.auth.currentUser, isNull);
    // Storage signed in as the user (none yet).
    expect(context.storageOrNull, isA<FirebaseStorageFirebaseRest>());
    await context.close();
  });

  test('rest: Google sign in with a desktop OAuth client', () async {
    var options = const FirebaseOptions(
      apiKey: 'test-api-key',
      appId: '1:123:web:456',
      messagingSenderId: '123',
      projectId: 'demo-festenao-aff',
    );
    List<AuthProviderRest> providersOf(FirebaseContext context) =>
        (context.auth as FirebaseAuthRest).providers;
    var context = await initFirebaseAuthFirestoreFunctionsRest(
      options: options,
      functionsCallRegion: 'europe-west1',
      sdbFactory: newSdbFactoryMemory(),
    );
    // Email (and anonymous) only by default.
    expect(providersOf(context).whereType<GoogleRestAuthProvider>(), isEmpty);
    await context.close();
    context = await initFirebaseAuthFirestoreFunctionsRest(
      options: options,
      functionsCallRegion: 'europe-west1',
      sdbFactory: newSdbFactoryMemory(),
      googleUserAuthOptions: GoogleAuthOptions(
        clientId: '123-abc.apps.googleusercontent.com',
        clientSecret: 'not-a-secret',
        projectId: 'demo-festenao-aff',
      ),
    );
    var providers = providersOf(context);
    expect(providers.whereType<BuiltInAuthProviderRest>(), hasLength(1));
    expect(providers.whereType<GoogleRestAuthProvider>(), hasLength(1));
    await context.close();
  });
}
