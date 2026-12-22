import 'package:dev_test/test.dart';
import 'package:festenao_common/api/festenao_api_client.dart';
import 'package:festenao_common/api/festenao_api_fs_entity.dart';
import 'package:festenao_common/api/festenao_api_fs_entity_client.dart';
import 'package:festenao_common/auth/festenao_auth.dart';
import 'package:festenao_common/firebase/firestore_database.dart';
import 'package:festenao_common/src/data/firestore/firestore_doc_api.dart';
import 'package:tkcms_common/tkcms_api.dart';
import 'package:tkcms_common/tkcms_common.dart';
import 'package:tkcms_common/tkcms_firestore.dart';

import 'festenao_invite_email_test_runner.dart' show festenaoInviteTestPassword;
import 'festenao_test_server_test_runner.dart';

/// Test group for the set user access command: an admin gives a user an
/// access to an entity right away, by email or by id, without an invite.
///
/// The rights, checked by the server handler: an admin of the entity or an
/// app admin, not on itself; roles granted only when held (or by an app
/// super admin), a super admin changed only by a super admin; an email
/// without an account, or whose account did not verify it, is `not-found`
/// (the app invites it then); the name of an account is told to an app admin
/// or once it has an access.
///
/// [createUser] creates a user with a name (see
/// `festenaoLocalAuthCreateUser`); without it the group is skipped.
void testFestenaoSetUserAccessGroup(
  Future<FestenaoTestServerContext> Function() initAllContext, {
  Future<String> Function(
    FestenaoTestServerContext context, {
    required String email,
    String? displayName,
    bool emailVerified,
  })?
  createUser,
  bool closeContext = true,
}) {
  late FestenaoTestServerContext context;
  late FestenaoApiService apiService;
  late FestenaoFirestoreDatabase fsDatabase;
  late FirebaseAuth auth;
  late FestenaoApiFsEntityClient<FsProject> client;
  var skip = createUser == null
      ? 'needs users with a name (no createUser hook)'
      : null;

  const entityId = 'test_set_user_access_entity';
  const memberEmail = 'lea.member@festenao-test.local';
  const readerEmail = 'paul.reader@festenao-test.local';
  const strangerEmail = 'zoe.stranger@festenao-test.local';
  late String ownerUserId;
  late String memberUserId;
  late String readerUserId;
  late String strangerUserId;

  Future<String> signInOwner() async {
    var credentials = context.clientContext.credentials!;
    await auth.signOut();
    var userCredential = await auth.signInOrUpWithEmailAndPassword(
      email: credentials.email,
      password: credentials.password,
    );
    return userCredential.user.uid;
  }

  Future<void> signIn(String email) async {
    await auth.signOut();
    await auth.signInWithEmailAndPassword(
      email: email,
      password: festenaoInviteTestPassword,
    );
  }

  Future<String> expectApiError(
    Future<Object?> Function() call,
    String code,
  ) async {
    try {
      await call();
      fail('should fail with $code');
    } on ApiException catch (e) {
      expect(e.error?.code.v, code, reason: '$e');
      return e.message ?? '';
    }
  }

  CvDocumentReference<TkCmsFsUserAccess> accessRef(String userId) =>
      fsDatabase.projectDb.fsEntityUserAccessRef(entityId, userId);

  /// The access of [userId] (entity side, read as the owner), checked equal
  /// to its user side; null when none.
  Future<TkCmsEditedFsUserAccess?> accessOf(String userId) async {
    var docApiService = apiService.docApiService;
    var entitySide = await docApiService.cvGetDoc(
      accessRef(userId).cast<TkCmsEditedFsUserAccess>(),
    );
    var userSide = await docApiService.cvGetDoc(
      fsDatabase.projectDb.fsUserEntityAccessRef(userId, entityId),
    );
    expect(userSide == null, entitySide == null);
    if (entitySide == null || userSide == null) {
      return null;
    }
    expect(userSide.isAdmin, entitySide.isAdmin);
    expect(userSide.roles, entitySide.roles);
    return entitySide;
  }

  Future<FsCmsEntitySetUserAccessApiResult<FsProject>> set({
    String? userId,
    String? email,
    required TkCmsCvUserAccess userAccess,
  }) => client.setEntityUserAccess(
    entityId: entityId,
    userId: userId,
    email: email,
    userAccess: userAccess,
  );

  TkCmsCvUserAccess write() => TkCmsCvUserAccess()
    ..write.v = true
    ..fixAccess();

  setUpAll(() async {
    context = await initAllContext();
    apiService = context.apiService;
    fsDatabase = context.fsDatabase;
    auth = context.clientContext.firebaseAuth!;
    client = context.projectApiClient;
    if (skip != null) {
      return;
    }
    memberUserId = await createUser!(
      context,
      email: memberEmail,
      displayName: 'Léa Moreau',
      emailVerified: true,
    );
    readerUserId = await createUser(
      context,
      email: readerEmail,
      displayName: 'Paul Petit',
    );
    strangerUserId = await createUser(
      context,
      email: strangerEmail,
      displayName: 'Zoé Roux',
    );
  });

  setUp(() async {
    if (skip != null) {
      return;
    }
    // The owner is admin of the entity, the reader reads, nobody else.
    ownerUserId = await signInOwner();
    var docApiService = apiService.docApiService;
    await docApiService.cvSetDoc(
      fsDatabase.projectDb.fsEntityRef(entityId).cv()..name.v = entityId,
    );
    await docApiService.cvSetDoc(
      accessRef(ownerUserId).cv()..grantAdminAccess(),
    );
    for (var userId in [memberUserId, strangerUserId]) {
      await client.setEntityUserAccess(
        entityId: entityId,
        userId: userId,
        userAccess: TkCmsCvUserAccess(),
      );
    }
    await docApiService.cvSetDoc(
      accessRef(readerUserId).cv()
        ..read.v = true
        ..fixAccess(),
    );
  });

  tearDownAll(() async {
    if (skip == null) {
      await signInOwner();
      var docApiService = apiService.docApiService;
      for (var userId in [
        memberUserId,
        readerUserId,
        strangerUserId,
        ownerUserId,
      ]) {
        await docApiService.cvDeleteDoc(accessRef(userId));
        await docApiService.cvDeleteDoc(
          fsDatabase.projectDb.fsUserEntityAccessRef(userId, entityId),
        );
      }
      await docApiService.cvDeleteDoc(
        fsDatabase.projectDb.fsEntityRef(entityId),
      );
    }
    if (closeContext) {
      await context.close();
    }
  });

  test('an entity admin adds a user by email, no invite', () async {
    await signInOwner();
    var result = await set(
      email: ' LEA.member@festenao-test.local ',
      userAccess: write(),
    );
    expect(result.userId.v, memberUserId);
    // The email it was found by, nothing more of the account.
    expect(result.name.v, isNull);
    expect(result.email.v, memberEmail);
    expect(result.isWrite, isTrue);
    expect(result.isAdmin, isFalse);
    var access = (await accessOf(memberUserId))!;
    expect(access.isWrite, isTrue);
    expect(access.isRead, isTrue);
    expect(access.name.v, isNull);
    expect(access.email.v, memberEmail);

    // Made an admin by id: its email kept, its name still not told.
    result = await set(
      userId: memberUserId,
      userAccess: TkCmsCvUserAccess()..grantAdminAccess(),
    );
    expect(result.isAdmin, isTrue);
    expect(result.name.v, isNull);
    expect(result.email.v, memberEmail);
    access = (await accessOf(memberUserId))!;
    expect(access.isAdmin, isTrue);
    expect(access.name.v, isNull);
    expect(access.email.v, memberEmail);
    result = await set(userId: memberUserId, userAccess: TkCmsCvUserAccess());
    expect(result.isRead, isFalse);
    expect(await accessOf(memberUserId), isNull);
  }, skip: skip);

  test('an email without an account: not found, invite it', () async {
    await signInOwner();
    var message = await expectApiError(
      () => set(email: 'nobody@festenao-test.local', userAccess: write()),
      'not-found',
    );
    expect(message, contains('nobody@festenao-test.local'));
    await expectApiError(() => set(userAccess: write()), 'invalid-argument');
  }, skip: skip);

  test('an email not verified: the answer of an unknown one', () async {
    await signInOwner();
    // Anyone opens an account with the email of someone else.
    var message = await expectApiError(
      () => set(email: strangerEmail, userAccess: write()),
      'not-found',
    );
    var unknown = await expectApiError(
      () => set(email: 'nobody@festenao-test.local', userAccess: write()),
      'not-found',
    );
    expect(
      message.replaceAll(strangerEmail, 'EMAIL'),
      unknown.replaceAll('nobody@festenao-test.local', 'EMAIL'),
    );
    expect(await accessOf(strangerUserId), isNull);
    // By id, the account is the one the admin means.
    var result = await set(userId: readerUserId, userAccess: write());
    expect(result.isWrite, isTrue);
    // By email, the same answer for an account that has an access, kept.
    await expectApiError(
      () => set(
        email: readerEmail,
        userAccess: TkCmsCvUserAccess()..grantAdminAccess(),
      ),
      'not-found',
    );
    expect((await accessOf(readerUserId))!.isAdmin, isFalse);
  }, skip: skip);

  test('the account of a user id: read by who may only', () async {
    await signInOwner();
    // The stranger has no access: an entity admin does not learn who it is.
    var result = await set(userId: strangerUserId, userAccess: write());
    expect(result.userId.v, strangerUserId);
    expect(result.isWrite, isTrue);
    expect(result.name.v, isNull);
    expect(result.email.v, isNull);
    var access = (await accessOf(strangerUserId))!;
    expect(access.name.v, isNull);
    expect(access.email.v, isNull);
    // Nor by changing it, now that it has one.
    result = await set(userId: strangerUserId, userAccess: write());
    expect(result.name.v, isNull);
    expect(result.email.v, isNull);
    access = (await accessOf(strangerUserId))!;
    expect(access.name.v, isNull);
    expect(access.email.v, isNull);
    result = await set(userId: strangerUserId, userAccess: TkCmsCvUserAccess());
    expect(result.name.v, isNull);
    expect(result.email.v, isNull);
    expect(await accessOf(strangerUserId), isNull);
    // A removal of no access tells nothing either.
    result = await set(userId: strangerUserId, userAccess: TkCmsCvUserAccess());
    expect(result.name.v, isNull);
    expect(result.email.v, isNull);

    // An app admin reads any account.
    var docApiService = apiService.docApiService;
    var appAdminRef = fsDatabase.appDb.fsEntityUserAccessRef(
      fsDatabase.app,
      memberUserId,
    );
    await docApiService.cvSetDoc(appAdminRef.cv()..grantAdminAccess());
    try {
      await signIn(memberEmail);
      result = await set(userId: strangerUserId, userAccess: write());
      expect(result.name.v, 'Zoé Roux');
      expect(result.email.v, strangerEmail);
      access = (await accessOfAsOwner(signInOwner, accessOf, strangerUserId))!;
      expect(access.name.v, 'Zoé Roux');
      expect(access.email.v, strangerEmail);
    } finally {
      await signInOwner();
      await docApiService.cvDeleteDoc(appAdminRef);
    }
  }, skip: skip);

  test('only an admin, never on itself', () async {
    await signIn(readerEmail);
    await expectApiError(
      () => set(email: memberEmail, userAccess: write()),
      'permission-denied',
    );
    await signIn(strangerEmail);
    await expectApiError(
      () => set(email: memberEmail, userAccess: write()),
      'permission-denied',
    );
    await signInOwner();
    await expectApiError(
      () => set(userId: ownerUserId, userAccess: TkCmsCvUserAccess()),
      'permission-denied',
    );
    await auth.signOut();
    try {
      await set(email: memberEmail, userAccess: write());
      fail('should fail');
    } on ApiException catch (e) {
      expect(e.error?.code.v, isNotNull, reason: '$e');
    }
  }, skip: skip);

  test('added only: the access a user has is kept and answered', () async {
    await signInOwner();
    Future<FsCmsEntitySetUserAccessApiResult<FsProject>> add({
      String? userId,
      String? email,
      required TkCmsCvUserAccess userAccess,
    }) => client.addEntityUserAccess(
      entityId: entityId,
      userId: userId,
      email: email,
      userAccess: userAccess,
    );
    // No access yet: given.
    var result = await add(email: memberEmail, userAccess: write());
    expect(result.existing.v ?? false, isFalse);
    expect(result.isWrite, isTrue);
    expect((await accessOf(memberUserId))!.isWrite, isTrue);

    // An admin with an app role added as a writer: still that admin.
    await set(
      userId: memberUserId,
      userAccess: TkCmsCvUserAccess()
        ..grantAdminAccess()
        ..role.v = 'volunteer',
    );
    for (var byEmail in [true, false]) {
      result = await add(
        email: byEmail ? memberEmail : null,
        userId: byEmail ? null : memberUserId,
        userAccess: write(),
      );
      expect(result.existing.v, isTrue);
      expect(result.userId.v, memberUserId);
      // The email it was added by, kept in its access.
      expect(result.name.v, isNull);
      expect(result.email.v, memberEmail);
      expect(result.isAdmin, isTrue);
      expect(result.roles, ['volunteer']);
      var access = (await accessOf(memberUserId))!;
      expect(access.isAdmin, isTrue);
      expect(access.roles, ['volunteer']);
    }

    // A document that gives nothing is no access.
    await apiService.docApiService.cvSetDoc(
      accessRef(strangerUserId).cv()..fixAccess(),
    );
    result = await add(userId: strangerUserId, userAccess: write());
    expect(result.existing.v ?? false, isFalse);
    expect((await accessOf(strangerUserId))!.isWrite, isTrue);

    // Not on itself either.
    await expectApiError(
      () => add(userId: ownerUserId, userAccess: write()),
      'permission-denied',
    );
  }, skip: skip);

  test(
    'super admin: by a super admin only, other roles by any admin',
    () async {
      await signInOwner();
      TkCmsCvUserAccess withRole(String role) => TkCmsCvUserAccess()
        ..grantAdminAccess()
        ..role.v = role;
      // An app role (a volunteer, the slug role): any admin of the entity.
      var volunteer = await set(
        userId: readerUserId,
        userAccess: TkCmsCvUserAccess()
          ..read.v = true
          ..role.v = 'volunteer'
          ..fixAccess(),
      );
      expect(volunteer.roles, ['volunteer']);
      // The owner is no super admin: none made, by access or invite.
      var message = await expectApiError(
        () => set(email: memberEmail, userAccess: withRole(roleSuperAdmin)),
        'permission-denied',
      );
      expect(message, contains(roleSuperAdmin));
      await expectApiError(
        () => client.sendEntityEmailInvite(
          entityId: entityId,
          email: 'invitee@festenao-test.local',
          fsUserAccess: TkCmsFsUserAccess()
            ..copyAccessFrom(withRole(roleSuperAdmin)),
        ),
        'permission-denied',
      );

      // An app super admin grants it.
      var docApiService = apiService.docApiService;
      var appAdminRef = fsDatabase.appDb.fsEntityUserAccessRef(
        fsDatabase.app,
        strangerUserId,
      );
      await docApiService.cvSetDoc(appAdminRef.cv()..grantSuperAdminAccess());
      try {
        await signIn(strangerEmail);
        var result = await set(
          email: memberEmail,
          userAccess: withRole(roleSuperAdmin),
        );
        expect(result.hasSuperAdminRole, isTrue);
        expect(
          (await accessOfAsOwner(
            signInOwner,
            accessOf,
            memberUserId,
          ))!.hasSuperAdminRole,
          isTrue,
        );

        // A super admin kept as is by a plain entity admin is no grant: the
        // reader made a super admin, then given a role by the owner.
        await signIn(strangerEmail);
        await set(userId: readerUserId, userAccess: withRole(roleSuperAdmin));
        await signInOwner();
        await expectApiError(
          () => set(
            userId: readerUserId,
            userAccess: TkCmsCvUserAccess()
              ..grantSuperAdminAccess()
              ..role.v = '$roleSuperAdmin,volunteer',
          ),
          'permission-denied',
        );

        // A plain entity admin no longer changes it.
        await signInOwner();
        await expectApiError(
          () => set(userId: memberUserId, userAccess: write()),
          'permission-denied',
        );
      } finally {
        await signInOwner();
        await docApiService.cvDeleteDoc(appAdminRef);
      }
    },
    skip: skip,
  );
}

/// [accessOf] read signed in as the owner ([signInOwner]).
Future<TkCmsEditedFsUserAccess?> accessOfAsOwner(
  Future<String> Function() signInOwner,
  Future<TkCmsEditedFsUserAccess?> Function(String userId) accessOf,
  String userId,
) async {
  await signInOwner();
  return accessOf(userId);
}
