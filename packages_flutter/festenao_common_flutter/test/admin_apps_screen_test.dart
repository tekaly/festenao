import 'package:festenao_common/festenao_firestore.dart';
import 'package:festenao_common/festenao_slug.dart';
import 'package:festenao_common/firebase/firestore_database.dart';
import 'package:festenao_common_flutter/admin_explorer_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tekartik_firebase_auth_sdb/auth_sdb.dart';
import 'package:tekartik_firebase_firestore_sembast/firestore_sembast.dart';

/// The backend is really asynchronous (see the users explorer tests).
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void _testWidgets(
  String description,
  Future<void> Function(WidgetTester) body,
) {
  testWidgets(description, (tester) async {
    await tester.runAsync(() async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      try {
        await body(tester);
      } finally {
        await tester.binding.setSurfaceSize(null);
      }
    });
  });
}

void main() {
  late Firestore firestore;
  late FirebaseAuthSdb auth;
  late FestenaoAppsAdmin admin;

  Future<void> setUpData() async {
    firestore = newFirestoreMemory();
    auth = newFirebaseAuthSdbMemory() as FirebaseAuthSdb;
    await fillDemoFirebaseUsers(auth);
    admin = FestenaoAppsAdmin(
      firestore: firestore,
      // As the admin sdk: an app known by its access only.
      listDocumentIds: (path) async =>
          path == 'access/app/entity_id' ? ['ghost-app'] : <String>[],
    );
    await admin.appAccess
        .fsEntityRef('my-app')
        .set(firestore, TkCmsFsApp()..name.v = 'My app');
    await admin
        .projectAccess('my-app')
        .fsEntityRef('p1')
        .set(firestore, FsProject()..name.v = 'Project 1');
  }

  Future<FestenaoUserAccessGrant?> grantOf(
    TkCmsFirestoreDatabaseServiceEntityAccess entityAccess,
    String entityId,
    String userId,
  ) async {
    var entitySide = await entityAccess
        .fsEntityUserAccessRef(entityId, userId)
        .get(firestore);
    var userSide = await entityAccess
        .fsUserEntityAccessRef(userId, entityId)
        .get(firestore);
    var grant = entitySide.exists
        ? FestenaoUserAccessGrant.of(entitySide)
        : null;
    // Both sides always agree.
    expect(
      userSide.exists ? FestenaoUserAccessGrant.of(userSide) : null,
      grant,
    );
    return grant;
  }

  _testWidgets('apps, app users, super admin', (tester) async {
    await setUpData();
    await tester.pumpWidget(
      MaterialApp(
        home: AdminAppsScreen(admin: admin, auth: auth),
      ),
    );
    await _settle(tester);
    expect(find.text('my-app'), findsOneWidget);
    expect(find.text('My app'), findsOneWidget);
    expect(find.text('ghost-app'), findsOneWidget);
    expect(find.text('no document'), findsOneWidget);

    await tester.tap(find.text('my-app'));
    await _settle(tester);
    expect(find.text('0 users'), findsOneWidget);
    expect(find.text('Project 1'), findsOneWidget);

    // Alice made a super admin of the app, by email.
    await tester.tap(find.text('Users'));
    await _settle(tester);
    expect(find.text('No user has an access yet'), findsOneWidget);
    await tester.tap(find.text('Add a user'));
    await _settle(tester);
    await tester.enterText(find.byType(TextField), 'alice@example.com');
    await tester.tap(
      find.byType(DropdownButtonFormField<FestenaoUserAccessGrant>),
    );
    await _settle(tester);
    await tester.tap(find.text('super admin').last);
    await _settle(tester);
    await tester.tap(find.text('Give'));
    await _settle(tester);
    expect(
      await grantOf(admin.appAccess, 'my-app', 'alice'),
      FestenaoUserAccessGrant.superAdmin,
    );
    var access = await admin.appAccess
        .fsEntityUserAccessRef('my-app', 'alice')
        .cast<TkCmsEditedFsUserAccess>()
        .get(firestore);
    expect(access.email.v, 'alice@example.com');
    // Listed by name, the email below.
    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('alice@example.com · alice'), findsOneWidget);

    // An unknown user id is refused.
    await tester.tap(find.text('Add a user'));
    await _settle(tester);
    await tester.enterText(find.byType(TextField), 'nobody');
    await tester.tap(find.text('Give'));
    await _settle(tester);
    expect(find.text('Bad state: No user nobody'), findsOneWidget);

    // An email without an account is invited, then the invite deleted.
    await tester.tap(find.text('Add a user'));
    await _settle(tester);
    await tester.enterText(find.byType(TextField), 'nobody@example.com');
    await tester.tap(find.text('Give'));
    await _settle(tester);
    expect(find.text('Invite by email?'), findsOneWidget);
    await tester.tap(find.text('Invite'));
    await _settle(tester);
    var invites = await admin.emailInvites(admin.appAccess, 'my-app');
    expect(invites.single.email.v, 'nobody@example.com');
    expect(find.text('Pending email invites'), findsOneWidget);
    expect(find.text('nobody@example.com'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete the invite'));
    await _settle(tester);
    await tester.tap(find.text('Delete'));
    await _settle(tester);
    expect(await admin.emailInvites(admin.appAccess, 'my-app'), isEmpty);
    expect(find.text('Pending email invites'), findsNothing);

    // Or given its access at sign in, nothing to accept.
    await tester.tap(find.text('Add a user'));
    await _settle(tester);
    await tester.enterText(find.byType(TextField), 'nobody@example.com');
    await tester.tap(find.text('Give'));
    await _settle(tester);
    await tester.tap(find.text('Give at sign in'));
    await _settle(tester);
    invites = await admin.emailInvites(admin.appAccess, 'my-app');
    expect(invites.single.isSilent, isTrue);
    expect(find.textContaining('given at sign in'), findsWidgets);
    await tester.tap(find.byTooltip('Delete the invite'));
    await _settle(tester);
    await tester.tap(find.text('Delete'));
    await _settle(tester);
    expect(await admin.emailInvites(admin.appAccess, 'my-app'), isEmpty);

    // An account that did not verify its email is not given the access of its
    // address: invited too, the access of an account given by its user id.
    await tester.tap(find.text('Add a user'));
    await _settle(tester);
    await tester.enterText(find.byType(TextField), 'carol@example.com');
    await tester.tap(find.text('Give'));
    await _settle(tester);
    expect(await grantOf(admin.appAccess, 'my-app', 'carol'), isNull);
    expect(find.text('Invite by email?'), findsOneWidget);
    expect(find.textContaining('did not verify this address'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await _settle(tester);
    expect(await admin.emailInvites(admin.appAccess, 'my-app'), isEmpty);
    await tester.tap(find.text('Add a user'));
    await _settle(tester);
    await tester.enterText(find.byType(TextField), 'carol');
    await tester.tap(find.text('Give'));
    await _settle(tester);
    expect(await grantOf(admin.appAccess, 'my-app', 'carol'), isNotNull);
    await admin.setUserAccess(admin.appAccess, 'my-app', 'carol', grant: null);
    await tester.tap(find.byTooltip('Reload'));
    await _settle(tester);

    // Made a mere admin, then removed.
    await tester.tap(find.byType(PopupMenuButton<String>));
    await _settle(tester);
    await tester.tap(find.text('admin').last);
    await _settle(tester);
    expect(
      await grantOf(admin.appAccess, 'my-app', 'alice'),
      FestenaoUserAccessGrant.admin,
    );

    // The app slug role, toggled from the menu.
    Future<bool> canSetSlug() async =>
        (await admin.appAccess
                .fsEntityUserAccessRef('my-app', 'alice')
                .get(firestore))
            .hasRole(festenaoSlugRole);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await _settle(tester);
    await tester.tap(find.text('slug role'));
    await _settle(tester);
    expect(await canSetSlug(), isTrue);
    expect(find.text('slug'), findsOneWidget);
    expect(
      await grantOf(admin.appAccess, 'my-app', 'alice'),
      FestenaoUserAccessGrant.admin,
    );
    await tester.tap(find.byType(PopupMenuButton<String>));
    await _settle(tester);
    await tester.tap(find.text('slug role'));
    await _settle(tester);
    expect(await canSetSlug(), isFalse);
    expect(find.text('slug'), findsNothing);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await _settle(tester);
    await tester.tap(find.text('Remove the access'));
    await _settle(tester);
    await tester.tap(find.text('Remove'));
    await _settle(tester);
    expect(await grantOf(admin.appAccess, 'my-app', 'alice'), isNull);
    expect(find.text('No user has an access yet'), findsOneWidget);
  });

  _testWidgets('a user found by an email not verified', (tester) async {
    await setUpData();
    await tester.pumpWidget(
      MaterialApp(
        home: AdminAppsScreen(admin: admin, auth: auth),
      ),
    );
    await _settle(tester);
    Future<void> findUser(String query) async {
      await tester.tap(find.byTooltip('Find a user'));
      await _settle(tester);
      await tester.enterText(find.byType(TextField), query);
      await tester.tap(find.text('Find'));
      await _settle(tester);
    }

    // Its accesses are not opened before the admin confirms.
    await findUser('carol@example.com');
    expect(find.text('Email not verified'), findsOneWidget);
    expect(find.text('Give an app access'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await _settle(tester);
    expect(find.text('Give an app access'), findsNothing);
    await findUser('carol@example.com');
    await tester.tap(find.text('Open'));
    await _settle(tester);
    expect(find.text('Give an app access'), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);

    // A verified one, or an account given by its id, is.
    await findUser('alice@example.com');
    expect(find.text('Give an app access'), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);
    await findUser('carol');
    expect(find.text('Give an app access'), findsOneWidget);
  });

  _testWidgets('project users and a user across the apps', (tester) async {
    await setUpData();
    await admin.setUserAccess(
      admin.appAccess,
      'my-app',
      'bob',
      grant: FestenaoUserAccessGrant.admin,
      email: 'bob@example.com',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AdminAppScreen(admin: admin, appId: 'my-app', auth: auth),
      ),
    );
    await _settle(tester);
    expect(find.text('1 user: 1 admin'), findsOneWidget);

    // Bob writes in the project.
    await tester.tap(find.text('Project 1'));
    await _settle(tester);
    expect(find.text('Users of Project 1'), findsOneWidget);
    await tester.tap(find.text('Add a user'));
    await _settle(tester);
    await tester.enterText(find.byType(TextField), 'bob');
    await tester.tap(find.text('Give'));
    await _settle(tester);
    expect(
      await grantOf(admin.projectAccess('my-app'), 'p1', 'bob'),
      FestenaoUserAccessGrant.write,
    );

    // Everything Bob has, from the project user list.
    await tester.tap(find.text('Bob'));
    await _settle(tester);
    expect(find.text('bob@example.com'), findsOneWidget);
    // The app access, and the app of the project access.
    expect(find.text('my-app'), findsNWidgets(2));
    expect(find.text('p1'), findsOneWidget);

    // Bob given the ghost app, as a reader.
    await tester.tap(find.text('Give an app access'));
    await _settle(tester);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await _settle(tester);
    await tester.tap(find.text('ghost-app').last);
    await _settle(tester);
    await tester.tap(
      find.byType(DropdownButtonFormField<FestenaoUserAccessGrant>),
    );
    await _settle(tester);
    await tester.tap(find.text('read').last);
    await _settle(tester);
    await tester.tap(find.text('Give'));
    await _settle(tester);
    expect(
      await grantOf(admin.appAccess, 'ghost-app', 'bob'),
      FestenaoUserAccessGrant.read,
    );
    expect(find.text('ghost-app'), findsOneWidget);
  });

  _testWidgets('a user who has an access: warned, changed when asked', (
    tester,
  ) async {
    await setUpData();
    await admin.setUserAccess(
      admin.appAccess,
      'my-app',
      'bob',
      grant: FestenaoUserAccessGrant.superAdmin,
      email: 'bob@example.com',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AdminEntityUserAccessScreen(
          admin: admin,
          entityAccess: admin.appAccess,
          entityId: 'my-app',
          auth: auth,
        ),
      ),
    );
    await _settle(tester);
    Future<void> add() async {
      await tester.tap(find.text('Add a user'));
      await _settle(tester);
      await tester.enterText(find.byType(TextField), 'bob');
      await tester.tap(find.text('Give'));
      await _settle(tester);
      expect(find.text('Already has access'), findsOneWidget);
      expect(
        find.textContaining('is super admin of my-app already'),
        findsOneWidget,
      );
    }

    await add();
    await tester.tap(find.text('Cancel'));
    await _settle(tester);
    expect(
      await grantOf(admin.appAccess, 'my-app', 'bob'),
      FestenaoUserAccessGrant.superAdmin,
    );
    await add();
    await tester.tap(find.text('Change the access'));
    await _settle(tester);
    expect(
      await grantOf(admin.appAccess, 'my-app', 'bob'),
      FestenaoUserAccessGrant.read,
    );

    // From the user, the app they have already.
    await tester.pumpWidget(
      MaterialApp(
        home: AdminUserAccessScreen(
          admin: admin,
          userId: 'bob',
          email: 'bob@example.com',
        ),
      ),
    );
    await _settle(tester);
    await tester.tap(find.text('Give an app access'));
    await _settle(tester);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await _settle(tester);
    await tester.tap(find.text('my-app').last);
    await _settle(tester);
    await tester.tap(find.text('Give'));
    await _settle(tester);
    expect(find.textContaining('is read of my-app already'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await _settle(tester);
    expect(
      await grantOf(admin.appAccess, 'my-app', 'bob'),
      FestenaoUserAccessGrant.read,
    );
  });
}
