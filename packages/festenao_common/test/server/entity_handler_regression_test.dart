@TestOn('vm')
library;

import 'package:festenao_common/festenao_api.dart';
import 'package:festenao_common/festenao_server.dart';
import 'package:festenao_common/firebase/firestore_database.dart';
import 'package:festenao_common/test/festenao_email_invite_test_runner.dart';
import 'package:festenao_common/test/festenao_test_server_test_runner.dart';
import 'package:test/test.dart';
import 'package:tkcms_common/tkcms_firestore.dart';

/// The app whose projects have a create limit, no user plan handler set.
const _limitedApp = 'limited_app_no_plan';

const _timeout = Timeout(Duration(seconds: 60));

/// Records the purges it is told of, the entity still there.
class _PurgeHandler implements FestenaoApiHandler, FestenaoEntityPurgeHandler {
  final TkCmsFirestoreDatabaseServiceEntityAccess<FsProject> projectDb;
  final purged = <String>[];
  var failing = false;

  /// The entity that fails, whatever [failing].
  String? failingId;

  /// The projects of an app, [projectDb] when null.
  TkCmsFirestoreDatabaseServiceEntityAccess<FsProject> Function(String app)?
  projectDbOf;

  _PurgeHandler(this.projectDb);

  @override
  Future<ApiResult?> onCommandOrNull(ApiRequest apiRequest) async => null;

  @override
  Future<void> onEntityPurge({
    required String app,
    required String entityType,
    required String entityId,
  }) async {
    if (failing || entityId == failingId) {
      throw StateError('failing');
    }
    var projectDb = projectDbOf?.call(app) ?? this.projectDb;
    var entity = await projectDb.fsEntityRef(entityId).get(projectDb.firestore);
    expect(entity.exists, isTrue);
    purged.add('$app/$entityType/$entityId');
  }
}

/// Regressions of the entity handler (level 12 review).
void main() {
  late FestenaoTestServerContext context;
  late FestenaoProjectsServerApp serverApp;
  late FestenaoApiFsEntityClient<FsProject> client;

  setUpAll(() async {
    context = await initFestenaoTestServerContextAllMemory();
    serverApp = context.ffContext.serverApp as FestenaoProjectsServerApp;
    client = context.projectApiClient;
    serverApp.addAppProjectHandler(
      _limitedApp,
      options: FestenaoEntityHandlerOptions(createLimit: () => 2),
    );
  });
  tearDownAll(() async {
    await context.close();
  });

  Future<String> create(String name) async =>
      (await client.createEntity(entity: FsProject()..name.v = name)).id;

  test('a create limit without a user plan handler', () async {
    // No FestenaoUserPlanHandler: the entity handler registers the plan
    // and creator models itself.
    var limitedClient = FestenaoApiFsEntityClient<FsProject>(
      apiService: FestenaoApiService(
        callableApi: context.apiService.callableApi,
        httpClientFactory: httpClientFactoryMemory,
        app: _limitedApp,
      ),
      entityAccess: context.fsDatabase.copyWithAppId(_limitedApp).projectDb,
    );
    await festenaoLocalAuthSignInVerified(context, 'no.plan@test.local');
    var limit = await limitedClient.getCreateLimit();
    expect(limit.createLimit.v, 2);
    expect(limit.createCount.v, 0);
    await limitedClient.createEntity(entity: FsProject()..name.v = 'One');
    expect((await limitedClient.getCreateLimit()).createCount.v, 1);
  }, timeout: _timeout);

  test('delete invite: only an invite of the named entity', () async {
    await festenaoLocalAuthSignInVerified(context, 'owner@test.local');
    var victimId = await create('Victim');
    var inviteId = await client.createEntityInvite(
      entityId: victimId,
      fsUserAccess: TkCmsFsUserAccess()..read.v = true,
    );

    await festenaoLocalAuthSignInVerified(context, 'attacker@test.local');
    var ownId = await create('Own');
    // Admin of its own entity, naming the invite of another one.
    await expectLater(
      client.deleteEntityInvite(entityId: ownId, inviteId: inviteId),
      throwsA(
        isA<ApiException>().having(
          (e) => e.error?.code.v,
          'code',
          HttpsErrorCode.notFound,
        ),
      ),
    );

    // The invite still works.
    var guestId = await festenaoLocalAuthSignInVerified(
      context,
      'guest@test.local',
    );
    await client.acceptEntityInvite(entityId: victimId, inviteId: inviteId);
    var access = await context.fsDatabase.projectDb
        .fsEntityUserAccessRef(victimId, guestId)
        .get(context.fsDatabase.firestore);
    expect(access.isRead, isTrue);

    // Its own entity admin still deletes an invite.
    await festenaoLocalAuthSignInVerified(context, 'owner@test.local');
    var otherInviteId = await client.createEntityInvite(
      entityId: victimId,
      fsUserAccess: TkCmsFsUserAccess()..read.v = true,
    );
    await client.deleteEntityInvite(
      entityId: victimId,
      inviteId: otherInviteId,
    );
    expect(
      (await context.fsDatabase.projectDb
              .fsInviteIdRef(otherInviteId)
              .get(context.fsDatabase.firestore))
          .exists,
      isFalse,
    );
  }, timeout: _timeout);

  test('an invite reserved to an email: the caller account email', () async {
    await festenaoLocalAuthSignInVerified(context, 'reserved.owner@test.local');
    var entityId = await create('Reserved');
    var inviteId = await client.createEntityInvite(
      entityId: entityId,
      email: 'Bob@Test.local',
      fsUserAccess: TkCmsFsUserAccess()
        ..read.v = true
        ..write.v = true,
    );

    // Another verified user supplying the invited email is refused.
    var malloryId = await festenaoLocalAuthSignInVerified(
      context,
      'mallory@test.local',
    );
    await expectLater(
      client.acceptEntityInvite(
        entityId: entityId,
        inviteId: inviteId,
        email: 'bob@test.local',
      ),
      throwsA(isA<ApiException>()),
    );
    var firestore = context.fsDatabase.firestore;
    expect(
      (await context.fsDatabase.projectDb
              .fsEntityUserAccessRef(entityId, malloryId)
              .get(firestore))
          .exists,
      isFalse,
    );

    // The invited user, whatever email it supplies (none here).
    var bobId = await festenaoLocalAuthSignInVerified(
      context,
      'bob@test.local',
    );
    await client.acceptEntityInvite(entityId: entityId, inviteId: inviteId);
    var access = await context.fsDatabase.projectDb
        .fsEntityUserAccessRef(entityId, bobId)
        .get(firestore);
    expect(access.isWrite, isTrue);
  }, timeout: _timeout);

  final denied = throwsA(
    isA<ApiException>().having(
      (e) => e.error?.code.v,
      'code',
      HttpsErrorCode.permissionDenied,
    ),
  );

  test('a link invite never gives a role its sender does not hold', () async {
    var projectDb = context.fsDatabase.projectDb;
    var firestore = context.fsDatabase.firestore;
    TkCmsFsUserAccess reader([String? role]) => TkCmsFsUserAccess()
      ..read.v = true
      ..role.setValue(role);

    // What the api takes: the client of the apps sends no role.
    Future<String> invite({
      required String entityId,
      required TkCmsFsUserAccess access,
    }) async =>
        (await context.apiService
                .getApiResult<FsCmsEntityCreateInviteApiResult<FsProject>>(
                  ApiRequest(command: projectDb.info.createInviteCommand)
                    ..setQuery(
                      FsCmsEntityCreateInviteApiQuery<FsProject>()
                        ..entityId.v = entityId
                        ..copyAccessFrom(access),
                    ),
                ))
            .inviteId
            .v!;

    await festenaoLocalAuthSignInVerified(context, 'roles.owner@test.local');
    var entityId = await create('Roles');
    // An admin gives any role of the app, but a privileged one.
    var inviteId = await invite(entityId: entityId, access: reader('private'));
    await expectLater(
      invite(entityId: entityId, access: TkCmsFsUserAccess.superAdmin()),
      denied,
    );
    var privateId = await festenaoLocalAuthSignInVerified(
      context,
      'roles.private@test.local',
    );
    await client.acceptEntityInvite(entityId: entityId, inviteId: inviteId);
    expect(
      (await projectDb
              .fsEntityUserAccessRef(entityId, privateId)
              .get(firestore))
          .hasRole('private'),
      isTrue,
    );
    // The holder of a role passes it on, and no other.
    await invite(entityId: entityId, access: reader('private'));
    await expectLater(
      invite(entityId: entityId, access: reader('private,publish')),
      denied,
    );

    // A reader: an invite to read, none with a role.
    await festenaoLocalAuthSignInVerified(context, 'roles.owner@test.local');
    inviteId = await invite(entityId: entityId, access: reader());
    await festenaoLocalAuthSignInVerified(context, 'roles.reader@test.local');
    await client.acceptEntityInvite(entityId: entityId, inviteId: inviteId);
    await invite(entityId: entityId, access: reader());
    for (var role in ['private', roleSuperAdmin]) {
      await expectLater(
        invite(entityId: entityId, access: reader(role)),
        denied,
        reason: role,
      );
    }
  }, timeout: _timeout);

  test('an app admin does not join an app as a super admin', () async {
    var appDb = context.fsDatabase.appDb;
    var firestore = context.fsDatabase.firestore;
    var app = context.fsDatabase.app;
    serverApp.moduleApiHandlers.add(
      FestenaoEntityHandler<TkCmsFsApp>(app: serverApp, entityAccess: appDb),
    );
    var appClient = FestenaoApiFsEntityClient<TkCmsFsApp>(
      apiService: context.apiService,
      entityAccess: appDb,
    );
    for (var id in [app, 'join_other_app']) {
      await appDb.fsEntityRef(id).set(firestore, TkCmsFsApp()..name.v = id);
    }
    var adminId = await festenaoLocalAuthSignInVerified(
      context,
      'join.admin@test.local',
    );
    await appDb.setEntityUserAccess(
      entityId: app,
      userId: adminId,
      userAccess: TkCmsFsUserAccess.admin(),
    );
    for (var id in [app, 'join_other_app']) {
      await expectLater(
        appClient.joinEntity(
          entityId: id,
          fsUserAccess: TkCmsFsUserAccess.superAdmin(),
        ),
        denied,
        reason: id,
      );
    }
    var access = await appDb.fsEntityUserAccessRef(app, adminId).get(firestore);
    expect(access.isAdmin, isTrue);
    expect(access.hasSuperAdminRole, isFalse);

    // A project, as from the admin app: any access.
    await festenaoLocalAuthSignInVerified(context, 'join.owner@test.local');
    var projectId = await create('To join');
    await festenaoLocalAuthSignInVerified(context, 'join.admin@test.local');
    await client.joinEntity(
      entityId: projectId,
      fsUserAccess: TkCmsFsUserAccess.superAdmin(),
    );

    // A super admin of the app as such in its own app, not in another one.
    await appDb.setEntityUserAccess(
      entityId: app,
      userId: adminId,
      userAccess: TkCmsFsUserAccess.superAdmin(),
    );
    await appClient.joinEntity(
      entityId: app,
      fsUserAccess: TkCmsFsUserAccess.superAdmin(),
    );
    await expectLater(
      appClient.joinEntity(
        entityId: 'join_other_app',
        fsUserAccess: TkCmsFsUserAccess.superAdmin(),
      ),
      denied,
    );
    expect(
      (await appDb
              .fsEntityUserAccessRef('join_other_app', adminId)
              .get(firestore))
          .exists,
      isFalse,
    );
  }, timeout: _timeout);

  test('the admins of an app manage that one only', () async {
    var appDb = context.fsDatabase.appDb;
    var firestore = context.fsDatabase.firestore;
    var app = context.fsDatabase.app;
    var handler = FestenaoEntityHandler<TkCmsFsApp>(
      app: serverApp,
      entityAccess: appDb,
    );
    serverApp.moduleApiHandlers.add(handler);
    var appClient = FestenaoApiFsEntityClient<TkCmsFsApp>(
      apiService: context.apiService,
      entityAccess: appDb,
    );
    const other = 'managed_other_app';
    var memberId = await festenaoLocalAuthSignInVerified(
      context,
      'apps.member@test.local',
    );
    var otherAdminId = await festenaoLocalAuthSignInVerified(
      context,
      'apps.other@test.local',
    );
    var adminId = await festenaoLocalAuthSignInVerified(
      context,
      'apps.main@test.local',
    );
    await appDb.setEntityUserAccess(
      entityId: app,
      userId: adminId,
      userAccess: TkCmsFsUserAccess.superAdmin(),
    );
    await appDb.setEntityUserAccess(
      entityId: other,
      userId: otherAdminId,
      userAccess: TkCmsFsUserAccess.admin(),
    );
    TkCmsCvUserAccess reader() => TkCmsCvUserAccess()
      ..read.v = true
      ..fixAccess();

    // The other app has its admins, and no document yet: not created by
    // someone else, who would become one of them.
    await expectLater(
      appClient.createEntity(
        entityId: other,
        entity: TkCmsFsApp()..name.v = other,
      ),
      denied,
    );
    await appDb.fsEntityRef(other).set(firestore, TkCmsFsApp()..name.v = other);

    // A super admin of the app of the server: its own app, not the other.
    await appClient.setEntityUserAccess(
      entityId: app,
      userId: memberId,
      userAccess: reader(),
    );
    for (var call in <Future<Object?> Function()>[
      () => appClient.setEntityUserAccess(
        entityId: other,
        userId: memberId,
        userAccess: reader(),
      ),
      () => appClient.getEntityUserInfo(entityId: other, userId: otherAdminId),
      () => appClient.deleteEntity(entityId: other),
      () => handler.requireUserAccess(entityId: other, userId: adminId),
    ]) {
      await expectLater(call(), denied);
    }
    await expectLater(
      appClient.createEntityInvite(
        entityId: other,
        fsUserAccess: TkCmsFsUserAccess()..read.v = true,
      ),
      throwsA(isA<ApiException>()),
    );

    // The admin of the other app manages it.
    await festenaoLocalAuthSignInVerified(context, 'apps.other@test.local');
    await appClient.setEntityUserAccess(
      entityId: other,
      userId: memberId,
      userAccess: reader(),
    );
    expect(
      (await appDb.fsEntityUserAccessRef(other, memberId).get(firestore))
          .isRead,
      isTrue,
    );

    // A new app, that nobody manages, is created as before.
    await festenaoLocalAuthSignInVerified(context, 'apps.main@test.local');
    await appClient.createEntity(
      entityId: 'managed_new_app',
      entity: TkCmsFsApp()..name.v = 'New',
    );
  }, timeout: _timeout);

  test('what keeps data about a project is told of its purge', () async {
    var purge = _PurgeHandler(context.fsDatabase.projectDb);
    serverApp.moduleApiHandlers.add(purge);
    addTearDown(() => serverApp.moduleApiHandlers.remove(purge));
    var app = context.fsDatabase.app;
    await festenaoLocalAuthSignInVerified(context, 'purge.owner@test.local');

    // By its admin.
    var first = await create('Purged by hand');
    await expectLater(
      client.purgeEntity(entityId: first),
      throwsA(isA<ApiException>()),
    );
    expect(purge.purged, isEmpty, reason: 'not deleted: not purged');
    await client.deleteEntity(entityId: first);
    await client.purgeEntity(entityId: first);
    expect(purge.purged, ['$app/project/$first']);

    // By the cron: a day after its deletion, not before.
    var second = await create('Purged by the cron');
    await client.deleteEntity(entityId: second);
    await serverApp.onCronCommand(ApiRequest(command: 'cron'));
    expect(purge.purged, hasLength(1));
    var firestore = context.fsDatabase.firestore;
    var ref = context.fsDatabase.projectDb.fsEntityRef(second);
    await ref.update(
      firestore,
      FsProject()
        ..deletedTimestamp.v = Timestamp.fromDateTime(
          DateTime.now().subtract(const Duration(days: 40)),
        ),
    );
    // One that fails is not purged, it is by the next cron.
    purge.failing = true;
    try {
      await serverApp.onCronCommand(ApiRequest(command: 'cron'));
    } catch (_) {}
    expect((await ref.get(firestore)).exists, isTrue);
    purge.failing = false;
    await serverApp.onCronCommand(ApiRequest(command: 'cron'));
    expect(purge.purged, ['$app/project/$first', '$app/project/$second']);
    expect((await ref.get(firestore)).exists, isFalse);
  }, timeout: _timeout);

  test('the cron: a project that fails does not stop the rest', () async {
    var firestore = context.fsDatabase.firestore;
    var projectDb = context.fsDatabase.projectDb;
    var purge = _PurgeHandler(projectDb);
    serverApp.moduleApiHandlers.add(purge);
    addTearDown(() => serverApp.moduleApiHandlers.remove(purge));
    await festenaoLocalAuthSignInVerified(context, 'cron.owner@test.local');

    /// A project deleted [days] days ago, the oldest purged first.
    Future<String> createDeleted(String name, int days) async {
      var id = await create(name);
      await client.deleteEntity(entityId: id);
      await projectDb
          .fsEntityRef(id)
          .update(
            firestore,
            FsProject()
              ..deletedTimestamp.v = Timestamp.fromDateTime(
                DateTime.now().subtract(Duration(days: days)),
              ),
          );
      return id;
    }

    Future<bool> exists(String id) async =>
        (await projectDb.fsEntityRef(id).get(firestore)).exists;

    // An invite long expired, to a project still there.
    var alive = await create('Alive');
    var inviteId = await client.createEntityInvite(
      entityId: alive,
      fsUserAccess: TkCmsFsUserAccess()..read.v = true,
    );
    var inviteRef = projectDb.fsInviteIdRef(inviteId);
    await inviteRef.raw(firestore).update({
      tkCmsFsInviteIdModel.timestamp.name: Timestamp.fromMillisecondsSinceEpoch(
        1000,
      ),
    });

    var failing = await createDeleted('Failing', 50);
    var next = await createDeleted('Next', 40);
    purge.failingId = failing;
    await expectLater(
      serverApp.onCronCommand(ApiRequest(command: 'cron')),
      throwsStateError,
      reason: 'the failure is still told',
    );
    expect(await exists(failing), isTrue);
    expect(await exists(next), isFalse);
    expect((await inviteRef.get(firestore)).exists, isFalse);
    expect(await exists(alive), isTrue);

    purge.failingId = null;
    await serverApp.onCronCommand(ApiRequest(command: 'cron'));
    expect(await exists(failing), isFalse);
  }, timeout: _timeout);

  test('the cron: the projects of the other apps served too', () async {
    var firestore = context.fsDatabase.firestore;
    var app = context.fsDatabase.app;
    var projectDb = context.fsDatabase.projectDb;
    var purge = _PurgeHandler(projectDb);
    serverApp.moduleApiHandlers.add(purge);
    addTearDown(() => serverApp.moduleApiHandlers.remove(purge));
    expect(serverApp.cronApps, containsAll([app, _limitedApp]));
    expect(serverApp.cronApps.toSet(), hasLength(serverApp.cronApps.length));

    /// A project of [projectApp] deleted [days] days ago.
    Future<String> createDeleted(String projectApp, int days) async {
      var db = context.fsDatabase.copyWithAppId(projectApp).projectDb;
      var id = await db.createEntity(
        userId: 'cron_apps_owner',
        entity: FsProject()..name.v = projectApp,
      );
      await db
          .fsEntityRef(id)
          .update(
            firestore,
            FsProject()
              ..deleted.v = true
              ..deletedTimestamp.v = Timestamp.fromDateTime(
                DateTime.now().subtract(Duration(days: days)),
              ),
          );
      return id;
    }

    Future<bool> exists(String projectApp, String id) async =>
        (await context.fsDatabase
                .copyWithAppId(projectApp)
                .projectDb
                .fsEntityRef(id)
                .get(firestore))
            .exists;

    // One of the app itself fails: the other apps are done all the same.
    var failing = await createDeleted(app, 50);
    var other = await createDeleted(_limitedApp, 40);
    var recent = await createDeleted(_limitedApp, 0);
    const notServed = 'cron_not_served_app';
    var foreign = await createDeleted(notServed, 40);
    purge.failingId = failing;
    // The project is told with its own app.
    purge.projectDbOf = (purgedApp) =>
        context.fsDatabase.copyWithAppId(purgedApp).projectDb;
    await expectLater(
      serverApp.onCronCommand(ApiRequest(command: 'cron')),
      throwsStateError,
    );
    expect(purge.purged, ['$_limitedApp/project/$other']);
    expect(await exists(_limitedApp, other), isFalse);
    expect(await exists(_limitedApp, recent), isTrue);
    expect(await exists(app, failing), isTrue);

    // An app not served is never touched, even named by the request.
    purge.failingId = null;
    await serverApp.onCronCommand(
      ApiRequest(command: 'cron')..app.v = notServed,
    );
    expect(await exists(app, failing), isFalse);
    expect(await exists(notServed, foreign), isTrue);
  }, timeout: _timeout);

  test('an access from before the accounts were stored in them', () async {
    const app = 'account_before_app';
    // The accounts stored later than now: every access is from before.
    serverApp.addAppProjectHandler(
      app,
      options: FestenaoEntityHandlerOptions(
        accountStoredSince: DateTime.now().add(const Duration(days: 1)),
      ),
    );
    var beforeClient = FestenaoApiFsEntityClient<FsProject>(
      apiService: FestenaoApiService(
        callableApi: context.apiService.callableApi,
        httpClientFactory: httpClientFactoryMemory,
        app: app,
      ),
      entityAccess: context.fsDatabase.copyWithAppId(app).projectDb,
    );
    var memberId = await festenaoLocalAuthSignInVerified(
      context,
      'before.member@test.local',
    );
    await festenaoLocalAuthSignInVerified(context, 'before.owner@test.local');
    var projectId = (await beforeClient.createEntity(
      entity: FsProject()..name.v = 'Before',
    )).id;
    await beforeClient.setEntityUserAccess(
      entityId: projectId,
      userId: memberId,
      userAccess: TkCmsCvUserAccess()
        ..read.v = true
        ..fixAccess(),
    );
    var info = await beforeClient.getEntityUserInfo(
      entityId: projectId,
      userId: memberId,
    );
    expect(info.email.v, 'before.member@test.local');
  }, timeout: _timeout);
}
