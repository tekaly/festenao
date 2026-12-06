@TestOn('vm')
library;

import 'dart:io';

import 'package:festenao_common/api/festenao_api_client.dart';
import 'package:festenao_common/api/festenao_api_fs_entity.dart';
import 'package:festenao_common/api/festenao_api_fs_entity_client.dart';
import 'package:festenao_common/auth/festenao_auth.dart';
import 'package:festenao_common/festenao_firebase_rest.dart';
import 'package:festenao_common/festenao_flavor.dart';
import 'package:festenao_common/festenao_quizz.dart';
import 'package:festenao_common/firebase/firestore_database.dart';
import 'package:festenao_common/test/festenao_doc_test_server_test_runner.dart';
import 'package:festenao_common/test/festenao_test_server_emulator_helper.dart';
import 'package:festenao_common/test/festenao_test_server_test_runner.dart';
import 'package:festenao_common/test/quizz_server_test_runner.dart';
import 'package:festenao_form_common/test/form_server_test_runner.dart';
import 'package:tekartik_firebase_emulator/firebase_emulator.dart';
import 'package:tekartik_firebase_functions_call_rest/functions_call_rest.dart';
import 'package:test/test.dart';
import 'package:tkcms_common/tkcms_common.dart';
import 'package:tkcms_common/tkcms_firestore.dart';
import 'package:tkcms_common/tkcms_server.dart';

var defaultRegion = regionBelgium;

/// Run from this folder whatever the current directory.
late FirebaseEmulatorService emulatorService;

Future<FirebaseEmulator> startServer(String projectId) async {
  var emulator = await emulatorService.start(
    options: FirebaseEmulatorOptions(
      onlyFunctions: true,
      onlyFirestore: true,
      onlyAuth: true,
      debug: false,
      projectId: projectId,
    ),
  );
  return emulator;
}

class FestenaoTestServerEmulatorContext extends FestenaoTestServerContext {
  final FirebaseEmulator emulator;

  FestenaoTestServerEmulatorContext({
    required super.clientContext,
    required this.emulator,
    required super.ampService,
  });

  @override
  Future<void> close() async {
    await emulator.stop();
    await super.close();
  }
}

Future<FestenaoTestServerEmulatorContext> initEmulatorServerContext() async {
  // The emulator is entirely local (no real Firebase project involved): the
  // functions and Firestore emulators serve requests, no auth is needed for
  // any of the commands exercised here.
  var projectId = await emulatorService.getProjectId();
  var emulator = await startServer(projectId);
  var baseUri = 'http://localhost:5001/$projectId/$defaultRegion';
  var httpsApiUri = Uri.parse('$baseUri/$functionCommandDartV2Dev');
  var callableApiUri = Uri.parse('$baseUri/$callableFunctionCommandDartV2Dev');
  var ampUri = Uri.parse('$baseUri/ampdev');

  // A rest client, backed by a real signed-in Firebase Auth user, used
  // to obtain per-user ID tokens for the direct (rules-enforced)
  // Firestore REST calls below.
  var restApp = await firebaseRest.initializeAppAsync(
    options: FirebaseAppOptions(projectId: projectId, apiKey: 'dummy'),
  );
  var auth = firebaseAuthServiceRest.auth(restApp);
  var firestore = firestoreServiceRest.firestore(restApp);
  // The rest functions call sends the signed-in user's ID token: the
  // callable server gets its userId from it.
  var functionsCall = firebaseFunctionsCallServiceRest.functionsCall(
    restApp,
    options: FirebaseFunctionsCallOptions(region: defaultRegion),
  );
  var fbContext = FirebaseContext(
    firebaseApp: restApp,
    auth: auth,
    firestore: firestore,
    functionsCall: functionsCall,
  );
  await fbContext.useEmulator();

  // A fresh emulator has no user: create the ones the runners sign in with
  // (signInWithEmailAndPassword), the owner and a stranger, signed out.
  for (var credentials in [emulatorCredentials, emulatorStrangerCredentials]) {
    await auth.signInOrUpWithEmailAndPassword(
      email: credentials.email,
      password: credentials.password,
    );
  }
  await auth.signOut();

  var apiService = FestenaoApiService(
    httpsApiUri: httpsApiUri,
    callableApi: functionsCall.callableFromUri(callableApiUri),
    // The functions app id: the timestamp command refuses another one.
    app: testAppId,
  );
  await apiService.initClient();

  var ampService = FestenaoAmpService(httpsAmpUri: ampUri);
  await ampService.initClient();
  // The client side view of the database, rooted like the functions one
  // (`FfApp`: its default app, the dev flavor): the doc api and the cron
  // work on the server paths.
  var fsDatabase = FestenaoFirestoreDatabase(
    firebaseContext: fbContext,
    flavorContext: AppFlavorContext(
      flavorContext: FlavorContext.dev,
      app: testAppId,
    ),
  );
  var projectApiClient = FestenaoApiFsEntityClient(
    apiService: apiService,
    entityAccess: fsDatabase.projectDb,
  );
  return FestenaoTestServerEmulatorContext(
      emulator: emulator,
      clientContext: FestenaoTestClientContext(
        apiService: apiService,
        firebaseApp: restApp,
        credentials: emulatorCredentials,
      ),
      ampService: ampService,
    )
    ..ffContext = fbContext
    ..projectApiClient = projectApiClient
    ..fsDatabase = fsDatabase;
}

const emulatorCredentials = TkCmsEmailPasswordCredentials(
  email: 'festenao@gmail.com',
  password: 'test1234',
);

/// A second user, with no access on anything (the set public stranger test).
const emulatorStrangerCredentials = TkCmsEmailPasswordCredentials(
  email: 'stranger@festenao-dartff-test.local',
  password: 'test1234',
);

var authEmulatorHost = 'localhost';
var authEmulatorPort = 9099;
var firestoreEmulatorHost = 'localhost';
var firestoreEmulatorPort = 8080;

/// The "app" (top) entity id used by [FfApp] (its default `app` name).
var testAppId = 'festenao';

void adminAccessTestRunner(
  Future<FestenaoTestClientContext> Function() contextBuilder,
) {
  late FestenaoTestClientContext testContext;
  late FirebaseAuth auth;
  late final firestore = testContext.firestore!;

  setUp(() async {
    testContext = await contextBuilder();
    auth = testContext.firebaseAuth!;
  });

  test('admin can write, unrelated user cannot', () async {
    // Sign in the future app admin.
    await auth.signInOrUpWithEmailAndPassword(
      email: 'admin@festenao-dartff-test.local',
      password: 'test1234',
    );
    expect(auth.currentUser, isNotNull);

    // Bootstrap the "app" (top) entity and grant this user admin access to
    // it, using the cloud function's entity create command: this runs
    // through the admin SDK server side, which bypasses security rules --
    // the only way to create the very first admin for an entity.
    //
    // The context api service is used as is: it goes through the callable
    // api, the only transport where the server gets the userId from a
    // verified auth context (an https request is not authenticated and its
    // userId is ignored).
    initTkCmsFsBuilders();
    initFestenaoFsEntityApiBuilders<TkCmsFsApp>();

    var appApiClient = FestenaoApiFsEntityClient<TkCmsFsApp>(
      apiService: testContext.apiService,
      entityAccess: TkCmsFirestoreDatabaseServiceEntityAccess<TkCmsFsApp>(
        entityCollectionInfo: tkCmsFsAppCollectionInfo,
        firestore: firestore, // Not used for access
      ),
    );

    await appApiClient.createEntity(entity: TkCmsFsApp(), entityId: testAppId);

    // Signed in as the admin, a direct Firestore write (subject to
    // security rules, unlike the admin SDK above) must be allowed.
    /*
      var adminSetResponse = await firestoreEmulatorRestSet(
        projectId: projectId,
        path: 'app/$testAppId',
        idToken: adminIdToken,
        fields: {'probe': 'admin-write-ok'},
      );
      expect(adminSetResponse.statusCode, 200, reason: adminSetResponse.body);*/
    var docRef = firestore.doc('app/$testAppId');
    await docRef.set({'probe': 'admin-write-ok'});

    var snapshot = await docRef.get();
    var data = snapshot.data;
    expect(data, {'probe': 'admin-write-ok'});

    // A different, unrelated user has no access grant on this entity: a
    // direct Firestore write must be rejected by the security rules.
    await auth.signOut();
    expect(auth.currentUser, isNull);
    await auth.signInOrUpWithEmailAndPassword(
      email: emulatorStrangerCredentials.email,
      password: emulatorStrangerCredentials.password,
    );
    expect(auth.currentUser, isNotNull);
    try {
      await docRef.set({'probe': 'stranger-write'});
      fail('should fail');
    } on FirestoreException catch (e) {
      expect(e.code, FirestoreErrorCode.permissionDenied);
    }
  });
}

Future<void> main() async {
  emulatorService = FirebaseEmulatorService(
    path: await festenaoTestPackagePath('festenao_dartff'),
  );
  debugWebServices = true;
  debugFirestoreRest = true;
  var emulatorSupported = await emulatorService.isSupported();
  if (!emulatorSupported) {
    test('Firebase emulator not supported', () {
      stderr.writeln('Firebase emulator not supported');
    });
    return;
  }
  late FestenaoTestServerEmulatorContext testContext;
  late final firestore = testContext.clientContext.firestore!;
  group('admin access', () {
    setUpAll(() async {
      testContext = await initEmulatorServerContext();
    });

    group('emulator_test', () {
      test('info', () async {
        var info = await testContext.apiService.getInfo();
        expect(info.emulator.v, isTrue);
      });
      adminAccessTestRunner(() async => testContext.clientContext);
      testFestenaoServerGroup(
        () async => testContext,

        noObjectStorage: true,

        options: TestFestenaoServerGroupOptions(
          addFirestoreDoc: true,
          strangerCredentials: emulatorStrangerCredentials,
        ),
      );
      testFestenaoDocServerGroup(() async => testContext);
      testQuizzServerGroup(() async {
        var projectId = 'quizz_test';
        // The quizz data is written through the rules enforced firestore:
        // signed in as an admin of the project, created if needed.
        var auth = testContext.clientContext.firebaseAuth!;
        await auth.signInOrUpWithEmailAndPassword(
          email: emulatorCredentials.email,
          password: emulatorCredentials.password,
        );
        await testContext.projectApiClient.createEntity(
          entity: FsProject()..name.v = 'Quizz test',
          entityId: projectId,
        );
        return QuizzTestContext(
          apiService: testContext.apiService,
          projectId: projectId,
          database: QuizzFirestoreDatabase(
            firestore: firestore,
            // The app of `FfApp` (its default), see functions/bin/server.dart
            rootDocument: festenaoProjectQuizzRootDocument(
              app: testAppId,
              projectId: projectId,
            ),
          ),
        );
      });
      testFormServerGroup(() async {
        // The forms are written through the rules enforced firestore, by
        // the admin of the project the api creates.
        var auth = testContext.clientContext.firebaseAuth!;
        Future<void> signIn(TkCmsEmailPasswordCredentials credentials) =>
            auth.signInOrUpWithEmailAndPassword(
              email: credentials.email,
              password: credentials.password,
            );
        await signIn(emulatorCredentials);
        return FormTestContext(
          apiService: testContext.apiService,
          // The app of `FfApp` (its default), see functions/bin/server.dart
          app: testAppId,
          firestore: firestore,
          createProject: () async =>
              (await testContext.projectApiClient.createEntity(
                entity: FsProject()..name.v = 'Form test',
              )).id,
          signInStranger: (stranger) => signIn(
            stranger ? emulatorStrangerCredentials : emulatorCredentials,
          ),
        );
      }, stranger: true);
    }, timeout: Timeout(Duration(minutes: 5)));
    tearDownAll(() async {
      await testContext.close();
      await firestore.app.delete();
    });
  }, timeout: Timeout(Duration(minutes: 5)));
}
