@TestOn('vm')
library;

import 'package:festenao_common/create_rights.dart';
import 'package:festenao_common/festenao_api.dart';
import 'package:festenao_common/festenao_firestore.dart';
import 'package:festenao_common/festenao_server.dart';
import 'package:festenao_common/firebase/firestore_database.dart';
import 'package:festenao_common/test/festenao_email_invite_test_runner.dart';
import 'package:festenao_common/test/festenao_test_server_test_runner.dart';
import 'package:test/test.dart';

/// The app whose projects need the create right, served next to the
/// server's.
const _rightApp = 'right_app';

/// The projects a holder of the right creates.
const _createLimit = 2;

/// The create right of the entity handler
/// ([FestenaoEntityHandlerOptions.createRightRequired]) on the in memory
/// server.
void main() {
  late FestenaoTestServerContext context;
  late FestenaoApiFsEntityClient<FsProject> client;
  late FestenaoFirestoreDatabase database;

  Future<void> expectApiError(
    Future<void> Function() action,
    String code, {
    String? message,
  }) => expectLater(
    action(),
    throwsA(
      isA<ApiException>()
          .having((e) => e.error?.code.v, 'code', code)
          .having((e) => e.error?.message.v, 'message', message ?? anything),
    ),
  );

  Future<String> create(String name) async =>
      (await client.createEntity(entity: FsProject()..name.v = name)).id;

  Future<void> setAppAccess(String userId, TkCmsFsUserAccess access) =>
      database.appDb.setEntityUserAccess(
        entityId: _rightApp,
        userId: userId,
        userAccess: access..fixAccess(),
      );

  setUpAll(() async {
    context = await initFestenaoTestServerContextAllMemory();
    var serverApp = context.ffContext.serverApp as FestenaoProjectsServerApp;
    serverApp.addAppProjectHandler(
      _rightApp,
      options: FestenaoEntityHandlerOptions(
        createLimit: () => _createLimit,
        createRightRequired: true,
      ),
    );
    database = context.fsDatabase.copyWithAppId(_rightApp);
    client = FestenaoApiFsEntityClient<FsProject>(
      apiService: FestenaoApiService(
        callableApi: context.apiService.callableApi,
        httpClientFactory: httpClientFactoryMemory,
        app: _rightApp,
      ),
      entityAccess: database.projectDb,
    );
  });
  tearDownAll(() async {
    await context.close();
  });

  test('the role, its access helper', () {
    expect(TkCmsFsUserAccess().canCreateEntities, isFalse);
    expect(
      (TkCmsFsUserAccess()..role.v = 'slug,$festenaoCreateRole')
          .canCreateEntities,
      isTrue,
    );
    expect((TkCmsFsUserAccess()..admin.v = true).canCreateEntities, isTrue);
  });

  test('refused without the right, a read access included', () async {
    var userId = await festenaoLocalAuthSignInVerified(
      context,
      'volunteer@test.local',
    );
    await expectApiError(
      () => create('Refusé'),
      HttpsErrorCode.permissionDenied,
      message: festenaoCreateRightRequiredMessage,
    );
    // Another role of the app is not the right.
    await setAppAccess(
      userId,
      TkCmsFsUserAccess()
        ..read.v = true
        ..role.v = 'slug',
    );
    await expectApiError(
      () => create('Refusé'),
      HttpsErrorCode.permissionDenied,
    );
    expect(
      await database.projectDb.fsEntityCollectionRef.get(
        context.fsDatabase.firestore,
      ),
      isEmpty,
    );
  });

  test('the role: created, within the create limit', () async {
    var userId = await festenaoLocalAuthSignInVerified(
      context,
      'organizer@test.local',
    );
    await setAppAccess(
      userId,
      TkCmsFsUserAccess()
        ..read.v = true
        ..role.v = festenaoCreateRole,
    );
    for (var i = 1; i <= _createLimit; i++) {
      var projectId = await create('Festival $i');
      var access = await database.projectDb
          .fsEntityUserAccessRef(projectId, userId)
          .get(context.fsDatabase.firestore);
      expect(access.isAdmin, isTrue);
    }
    await expectApiError(
      () => create('De trop'),
      HttpsErrorCode.resourceExhausted,
    );
    // Withdrawn: refused again.
    await setAppAccess(userId, TkCmsFsUserAccess()..read.v = true);
    await expectApiError(
      () => create('Retiré'),
      HttpsErrorCode.permissionDenied,
    );
  });

  test('an app admin: no role, no limit', () async {
    var userId = await festenaoLocalAuthSignInVerified(
      context,
      'admin@test.local',
    );
    await setAppAccess(userId, TkCmsFsUserAccess()..admin.v = true);
    for (var i = 1; i <= _createLimit + 1; i++) {
      await create('Admin $i');
    }
  });

  test('the server app (no right required): any user creates', () async {
    await festenaoLocalAuthSignInVerified(context, 'anyone@test.local');
    await context.projectApiClient.createEntity(
      entity: FsProject()..name.v = 'Libre',
    );
  });
}
