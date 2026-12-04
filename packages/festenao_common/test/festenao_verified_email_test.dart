import 'package:festenao_common/api/festenao_api_fs_entity.dart'
    show festenaoIsVerifiedEmailRequiredError;
import 'package:festenao_common/api/festenao_api_fs_entity_client.dart'
    show festenaoCreateEntity;
import 'package:festenao_common/firebase/firestore_database.dart';
import 'package:festenao_common/src/data/firestore/firestore_doc_api.dart';
import 'package:festenao_common/test/festenao_email_invite_test_runner.dart'
    show festenaoLocalAuthSignInVerified;
import 'package:festenao_common/test/festenao_test_server_test_runner.dart';
import 'package:test/test.dart';
import 'package:tkcms_common/tkcms_api.dart';
import 'package:tkcms_common/tkcms_auth.dart';
import 'package:tkcms_common/tkcms_firestore.dart';

/// A server requiring a verified email
/// (`FestenaoEntityHandlerOptions.requireVerifiedEmail`): creating, joining
/// and accepting an invite.
void main() {
  late FestenaoTestServerContext context;

  setUpAll(() async {
    context = await initFestenaoTestServerContextAllMemory(
      requireVerifiedEmail: true,
    );
  });
  tearDownAll(() async {
    await context.close();
  });

  Future<void> expectVerifiedEmailRequired(
    Future<void> Function() action,
  ) async {
    try {
      await action();
      fail('allowed');
    } on ApiException catch (e) {
      expect(festenaoIsVerifiedEmailRequiredError(e), isTrue, reason: '$e');
    }
  }

  Future<String> signInUnverified(String email) async {
    var auth = context.clientContext.firebaseAuth!;
    return (await auth.signInOrUpWithEmailAndPassword(
      email: email,
      password: 'test1234',
    )).user.uid;
  }

  test('create, join, accept: refused until the email is verified', () async {
    var client = context.projectApiClient;

    // Not verified: nothing.
    await signInUnverified('new@festenao-test.local');
    await expectVerifiedEmailRequired(
      () => client.createEntity(entity: FsProject()..name.v = 'Refused'),
    );

    // Verified: created, an invite open to anyone made.
    var ownerId = await festenaoLocalAuthSignInVerified(
      context,
      'owner@festenao-test.local',
    );
    var project = await client.createEntity(
      entity: FsProject()..name.v = 'Created',
    );
    var entityId = project.id;
    var inviteId = await client.createEntityInvite(
      entityId: entityId,
      fsUserAccess: TkCmsFsUserAccess()..read.v = true,
    );

    // Not verified: neither accepted nor joined.
    var unverifiedId = await signInUnverified('new@festenao-test.local');
    await expectVerifiedEmailRequired(
      () => client.acceptEntityInvite(entityId: entityId, inviteId: inviteId),
    );
    await expectVerifiedEmailRequired(
      () => client.joinEntity(
        entityId: entityId,
        fsUserAccess: TkCmsFsUserAccess()..read.v = true,
      ),
    );
    var fsDatabase = context.fsDatabase;
    var docApiService = context.apiService.docApiService;
    expect(
      await docApiService.cvGetDoc<TkCmsFsUserAccess>(
        fsDatabase.projectDb.fsEntityUserAccessRef(entityId, unverifiedId),
      ),
      isNull,
    );

    // Verified: accepted.
    var memberId = await festenaoLocalAuthSignInVerified(
      context,
      'member@festenao-test.local',
    );
    await client.acceptEntityInvite(entityId: entityId, inviteId: inviteId);
    expect(
      (await docApiService.cvGetDoc<TkCmsFsUserAccess>(
        fsDatabase.projectDb.fsEntityUserAccessRef(entityId, memberId),
      ))?.read.v,
      isTrue,
    );
    expect(memberId, isNot(ownerId));
  });

  test('festenaoCreateEntity: the server creates it with an api', () async {
    var client = context.projectApiClient;
    var fsDatabase = context.fsDatabase;
    var docApiService = context.apiService.docApiService;

    // Through the server: its checks apply.
    var unverifiedId = await signInUnverified('helper_new@festenao-test.local');
    await expectVerifiedEmailRequired(
      () => festenaoCreateEntity(
        entityAccess: client.entityAccess,
        entity: FsProject()..name.v = 'Refused',
        userId: unverifiedId,
        apiService: client.apiService,
      ),
    );
    var userId = await festenaoLocalAuthSignInVerified(
      context,
      'helper_owner@festenao-test.local',
    );
    var entityId = await festenaoCreateEntity(
      entityAccess: client.entityAccess,
      entity: FsProject()..name.v = 'Created',
      userId: userId,
      entityId: 'helper_created',
      apiService: client.apiService,
    );
    expect(entityId, 'helper_created');
    expect(
      (await docApiService.cvGetDoc<TkCmsFsUserAccess>(
        fsDatabase.projectDb.fsEntityUserAccessRef(entityId, userId),
      ))?.admin.v,
      isTrue,
    );

    // No api (a local app): written here, no server check.
    unverifiedId = await signInUnverified('helper_new@festenao-test.local');
    entityId = await festenaoCreateEntity(
      entityAccess: client.entityAccess,
      entity: FsProject()..name.v = 'Local',
      userId: unverifiedId,
    );
    expect(
      (await docApiService.cvGetDoc<TkCmsFsUserAccess>(
        fsDatabase.projectDb.fsEntityUserAccessRef(entityId, unverifiedId),
      ))?.admin.v,
      isTrue,
    );
  });
}
