import 'dart:convert';

import 'package:festenao_common/admin/festenao_apps_admin.dart';
import 'package:festenao_common/festenao_firestore.dart';
import 'package:festenao_common/festenao_slug.dart';
import 'package:festenao_common/firebase/firestore_database.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:tekartik_firebase_firestore_sembast/firestore_sembast.dart';
import 'package:test/test.dart';

void main() {
  late Firestore firestore;
  late FestenaoAppsAdmin admin;
  setUp(() {
    firestore = newFirestoreMemory();
    admin = FestenaoAppsAdmin(firestore: firestore);
  });

  group('FestenaoUserAccessGrant', () {
    test('toUserAccess', () {
      var access = FestenaoUserAccessGrant.read.toUserAccess();
      expect(
        [access.isRead, access.isWrite, access.isAdmin],
        [true, false, false],
      );
      access = FestenaoUserAccessGrant.superAdmin.toUserAccess();
      expect(
        [access.isRead, access.isWrite, access.isAdmin],
        [true, true, true],
      );
      expect(access.role.v, roleSuperAdmin);
    });

    test('applyTo resets the rights', () {
      var access = FestenaoUserAccessGrant.superAdmin.toUserAccess();
      FestenaoUserAccessGrant.write.applyTo(access);
      expect(
        [access.isRead, access.isWrite, access.isAdmin],
        [true, true, false],
      );
      expect(access.role.v, isNull);
    });

    test('applyTo keeps the other roles', () {
      var access = FestenaoUserAccessGrant.superAdmin.toUserAccess()
        ..role.v = '$roleSuperAdmin,$festenaoSlugRole';
      FestenaoUserAccessGrant.read.applyTo(access);
      expect(access.role.v, festenaoSlugRole);
      FestenaoUserAccessGrant.superAdmin.applyTo(access);
      expect(access.roles, [roleSuperAdmin, festenaoSlugRole]);
      expect(access.hasSuperAdminRole, isTrue);
    });

    test('of', () {
      for (var grant in FestenaoUserAccessGrant.values) {
        expect(FestenaoUserAccessGrant.of(grant.toUserAccess()), grant);
      }
      expect(FestenaoUserAccessGrant.of(TkCmsFsUserAccess()), isNull);
    });
  });

  test('apps', () async {
    await admin.appAccess
        .fsEntityRef('app2')
        .set(firestore, TkCmsFsApp()..name.v = 'App 2');
    var apps = await admin.apps();
    expect(apps.map((app) => app.appId), ['app2']);
    expect(apps.first.name, 'App 2');

    // The missing documents, when the backend lists them.
    admin = FestenaoAppsAdmin(
      firestore: firestore,
      listDocumentIds: (path) async => switch (path) {
        'app' => ['app1', 'app2'],
        'access/app/entity_id' => ['app3'],
        _ => <String>[],
      },
    );
    apps = await admin.apps();
    expect(apps.map((app) => app.appId), ['app1', 'app2', 'app3']);
    expect(apps.map((app) => app.exists), [false, true, false]);
  });

  test('app user access, both sides', () async {
    await admin.setUserAccess(
      admin.appAccess,
      'app1',
      'u1',
      grant: FestenaoUserAccessGrant.superAdmin,
      name: 'User 1',
      email: 'u1@example.com',
    );
    // Where the server checks an app admin.
    var entitySide = await admin.appAccess
        .fsEntityUserAccessRef('app1', 'u1')
        .get(firestore);
    expect(entitySide.isAdmin, isTrue);
    expect(entitySide.hasSuperAdminRole, isTrue);
    expect(
      (await firestore.doc('access/app/entity_id/app1/user_access/u1').get())
          .exists,
      isTrue,
    );
    var userSide = await admin.appAccess
        .fsUserEntityAccessRef('u1', 'app1')
        .get(firestore);
    expect(userSide.hasSuperAdminRole, isTrue);

    var accesses = await admin.userAccesses(admin.appAccess, 'app1');
    expect(accesses.map(festenaoAdminUserAccessLabel), ['User 1']);
    expect(accesses.first.email.v, 'u1@example.com');

    // Made a reader: no longer a super admin, the name kept.
    await admin.setUserAccess(
      admin.appAccess,
      'app1',
      'u1',
      grant: FestenaoUserAccessGrant.read,
    );
    accesses = await admin.userAccesses(admin.appAccess, 'app1');
    expect(
      FestenaoUserAccessGrant.of(accesses.first),
      FestenaoUserAccessGrant.read,
    );
    expect(accesses.first.hasSuperAdminRole, isFalse);
    expect(accesses.first.name.v, 'User 1');

    await admin.setUserAccess(admin.appAccess, 'app1', 'u1', grant: null);
    expect(await admin.userAccesses(admin.appAccess, 'app1'), isEmpty);
    expect(
      (await admin.appAccess.fsUserEntityAccessRef('u1', 'app1').get(firestore))
          .exists,
      isFalse,
    );
  });

  test('app slug role, both sides', () async {
    await admin.setUserAccess(
      admin.appAccess,
      'app1',
      'u1',
      grant: FestenaoUserAccessGrant.read,
    );
    await admin.setUserRole(
      admin.appAccess,
      'app1',
      'u1',
      role: festenaoSlugRole,
      granted: true,
    );
    var entitySide = await admin.appAccess
        .fsEntityUserAccessRef('app1', 'u1')
        .get(firestore);
    expect(entitySide.canSetSlug, isTrue);
    expect(entitySide.isRead, isTrue);
    var userSide = await admin.appAccess
        .fsUserEntityAccessRef('u1', 'app1')
        .get(firestore);
    expect(userSide.hasRole(festenaoSlugRole), isTrue);

    // A grant change keeps it.
    await admin.setUserAccess(
      admin.appAccess,
      'app1',
      'u1',
      grant: FestenaoUserAccessGrant.write,
    );
    entitySide = await admin.appAccess
        .fsEntityUserAccessRef('app1', 'u1')
        .get(firestore);
    expect(entitySide.canSetSlug, isTrue);

    await admin.setUserRole(
      admin.appAccess,
      'app1',
      'u1',
      role: festenaoSlugRole,
      granted: false,
    );
    entitySide = await admin.appAccess
        .fsEntityUserAccessRef('app1', 'u1')
        .get(firestore);
    expect(entitySide.canSetSlug, isFalse);
    expect(entitySide.role.v, isNull);
    expect(entitySide.isWrite, isTrue);

    // Nothing to remove from a user without access.
    await admin.setUserRole(
      admin.appAccess,
      'app1',
      'u2',
      role: festenaoSlugRole,
      granted: false,
    );
    expect(
      (await admin.appAccess.fsEntityUserAccessRef('app1', 'u2').get(firestore))
          .exists,
      isFalse,
    );
  });

  test('projects and the accesses of a user', () async {
    var projectAccess = admin.projectAccess('app1');
    await projectAccess
        .fsEntityRef('p1')
        .set(firestore, FsProject()..name.v = 'Project 1');
    var projects = await admin.projects('app1');
    expect(projects.map((project) => project.name), ['Project 1']);
    expect(projectAccess.fsEntityRef('p1').path, 'app/app1/project/p1');

    await admin.appAccess.fsEntityRef('app1').set(firestore, TkCmsFsApp());
    await admin.setUserAccess(
      admin.appAccess,
      'app1',
      'u1',
      grant: FestenaoUserAccessGrant.admin,
    );
    await admin.setUserAccess(
      projectAccess,
      'p1',
      'u1',
      grant: FestenaoUserAccessGrant.write,
    );
    var accesses = await admin.userEntityAccesses('u1');
    expect(accesses.map((access) => '${access.appId}/${access.projectId}'), [
      'app1/null',
      'app1/p1',
    ]);
    expect(
      accesses.map((access) => FestenaoUserAccessGrant.of(access.access)),
      [FestenaoUserAccessGrant.admin, FestenaoUserAccessGrant.write],
    );
  });

  test('email invites of an app', () async {
    // The app document: the invites need it.
    await admin.appAccess
        .fsEntityRef('app1')
        .set(firestore, TkCmsFsApp()..name.v = 'App 1');
    var inviteId = await admin.inviteByEmail(
      admin.appAccess,
      'app1',
      ' Someone@Example.com ',
      grant: FestenaoUserAccessGrant.admin,
    );
    // The same pending invite when invited again.
    expect(
      await admin.inviteByEmail(
        admin.appAccess,
        'app1',
        'someone@example.com',
        grant: FestenaoUserAccessGrant.admin,
      ),
      inviteId,
    );
    var invites = await admin.emailInvites(admin.appAccess, 'app1');
    expect(invites.single.id, inviteId);
    expect(invites.single.email.v, 'someone@example.com');
    expect(invites.single.inviterUserId.v, festenaoAdminInviterUserId);
    expect(invites.single.userAccess.v!.isAdmin, isTrue);
    // Accepted by the user signing in with this email (the api of the app).
    await admin.appAccess.acceptEmailInviteEntity(
      userId: 'u1',
      email: 'someone@example.com',
      inviteId: inviteId,
    );
    expect(
      (await admin.appAccess.fsEntityUserAccessRef('app1', 'u1').get(firestore))
          .isAdmin,
      isTrue,
    );
    expect(await admin.emailInvites(admin.appAccess, 'app1'), isEmpty);

    inviteId = await admin.inviteByEmail(
      admin.appAccess,
      'app1',
      'other@example.com',
      grant: FestenaoUserAccessGrant.read,
    );
    await admin.deleteEmailInvite(admin.appAccess, 'app1', inviteId);
    expect(await admin.emailInvites(admin.appAccess, 'app1'), isEmpty);

    // No app document, no invite.
    expect(
      () => admin.inviteByEmail(
        admin.appAccess,
        'app2',
        'someone@example.com',
        grant: FestenaoUserAccessGrant.admin,
      ),
      throwsArgumentError,
    );
  });

  group('listDocumentIds', () {
    test(
      'the documents and the missing ones of the memory firestore',
      () async {
        await firestore.doc('app/written').set({'name': 'Written'});
        await firestore.doc('app/missing/project/p1').set({'name': 'P1'});
        expect(
          await festenaoAdminListDocumentIds(firestore, 'app'),
          unorderedEquals(['written', 'missing']),
        );
      },
    );

    test('as a user client: the rest apis, an admin, every page', () async {
      var requests = <Uri>[];
      String document(String id) =>
          'projects/my-project/databases/(default)/documents/app/$id';
      var client = MockClient((request) async {
        requests.add(request.url);
        var pageToken = request.url.queryParameters['pageToken'];
        return Response(
          jsonEncode(
            pageToken == null
                ? {
                    'documents': [
                      {'name': document('written')},
                    ],
                    'nextPageToken': 'page2',
                  }
                : {
                    'documents': [
                      {'name': document('missing')},
                    ],
                  },
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      var context = await festenaoAdminFirebaseRest.initWithClient(
        'my-project',
        client,
      );
      try {
        expect(context.firebaseApp.options.projectId, 'my-project');
        expect(context.firebaseApp.hasAdminCredentials, isTrue);
        expect(
          await festenaoAdminFirebaseRest.listDocumentIds(
            context.firestore,
            'app',
          ),
          ['written', 'missing'],
        );
        expect(requests, hasLength(2));
        expect(
          requests.first.path,
          '/v1/projects/my-project/databases/(default)/documents/app',
        );
        expect(requests.first.queryParameters['showMissing'], 'true');
        expect(requests.last.queryParameters['pageToken'], 'page2');
      } finally {
        await context.firebaseApp.delete();
      }
    });
  });
}
