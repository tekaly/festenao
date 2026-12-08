import 'dart:convert';

import 'package:festenao_common_flutter/admin_explorer_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idb_shim/sdb.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tekartik_firebase_tools_common/firebase_manager.dart';

/// A service account that looks like one, without being a real key.
String _serviceAccount({String projectId = 'demo-project'}) => jsonEncode({
  'type': 'service_account',
  'project_id': projectId,
  'private_key_id': 'abc',
  'private_key':
      '-----BEGIN PRIVATE KEY-----\nnot-a-key\n-----END PRIVATE KEY-----\n',
  'client_email': 'admin@$projectId.iam.gserviceaccount.com',
  'client_id': '1',
});

/// See the file system explorer tests: sdb is really asynchronous.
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
    await tester.runAsync(() => body(tester));
  });
}

var _dbIndex = 0;

Future<AdminCredentialsDb> _newDb() =>
    AdminCredentialsDb.open(sdbFactoryMemory, name: 'admin_${_dbIndex++}.db');

void main() {
  group('the service account', () {
    test('reads its project id', () {
      expect(adminServiceAccountProjectId(_serviceAccount()), 'demo-project');
      expect(adminServiceAccountProjectId('not json'), isNull);
      expect(adminServiceAccountProjectId(null), isNull);
    });

    test('says what is wrong with it', () {
      expect(adminServiceAccountError(_serviceAccount()), isNull);
      expect(
        adminServiceAccountError(null),
        'The service account json is empty',
      );
      expect(
        adminServiceAccountError('not json'),
        'The service account is not a json object',
      );
      expect(
        adminServiceAccountError(jsonEncode({'project_id': 'p'})),
        'The service account has no client_email',
      );
    });
  });

  test('a gcloud project id', () {
    expect(adminGcloudProjectIdError('demo-project'), isNull);
    expect(adminGcloudProjectIdError(' contaktly '), isNull);
    expect(adminGcloudProjectIdError(''), 'A project id is needed');
    expect(adminGcloudProjectIdError(null), 'A project id is needed');
    for (var wrong in ['Demo', 'short', '1project', 'ends-', 'a_b_c_d']) {
      expect(adminGcloudProjectIdError(wrong), isNotNull, reason: wrong);
    }
  });

  group('AdminCredentialsDb', () {
    test('adds, reads, updates and deletes', () async {
      var db = await _newDb();
      var id = await db.add(label: 'Demo', serviceAccount: _serviceAccount());

      var credentials = (await db.get(id))!;
      expect(credentials.label.v, 'Demo');
      // The project id came from the service account.
      expect(credentials.projectId.v, 'demo-project');
      expect(credentials.displayName, 'Demo');
      expect(credentials.serviceAccountMap!['type'], 'service_account');

      await db.put(
        id,
        label: '',
        serviceAccount: _serviceAccount(projectId: 'other-project'),
      );
      var updated = (await db.get(id))!;
      expect(updated.projectId.v, 'other-project');
      // No label: the project id stands in for it.
      expect(updated.displayName, 'other-project');

      expect((await db.list()).length, 1);
      await db.delete(id);
      expect(await db.list(), isEmpty);
      await db.close();
    });

    test('holds a gcloud project, no service account', () async {
      var db = await _newDb();
      var id = await db.addGcloud(projectId: 'demo-project');
      var credentials = (await db.get(id))!;
      expect(credentials.isGcloud, isTrue);
      expect(credentials.displayName, 'demo-project');
      expect(credentials.serviceAccountMap, isNull);

      // A service account written over it is one again.
      await db.put(id, serviceAccount: _serviceAccount());
      expect((await db.get(id))!.isGcloud, isFalse);
      await db.close();
    });

    test('holds a project reached as a login of the machine', () async {
      var db = await _newDb();
      var id = await db.addProject(
        label: 'Demo',
        projectId: 'demo-project',
        kind: AdminCredentialsKind.firebaseLogin,
      );
      var credentials = (await db.get(id))!;
      expect(credentials.kind, AdminCredentialsKind.firebaseLogin);
      expect(credentials.auth.v, adminCredentialsAuthFirebase);
      expect(credentials.isGcloud, isFalse);
      expect(credentials.projectId.v, 'demo-project');
      expect(credentials.serviceAccountMap, isNull);
      expect(
        adminCredentialsSubtitle(credentials),
        'demo-project (Firebase login)',
      );

      await db.putProject(
        id,
        projectId: 'other-project',
        kind: AdminCredentialsKind.gcloudLogin,
      );
      credentials = (await db.get(id))!;
      expect(credentials.kind, AdminCredentialsKind.gcloudLogin);
      expect(credentials.auth.v, adminCredentialsAuthGcloud);
      expect(credentials.displayName, 'other-project');

      // The application default credentials, as putGcloud.
      await db.putProject(
        id,
        projectId: 'demo-project',
        kind: AdminCredentialsKind.applicationDefault,
      );
      credentials = (await db.get(id))!;
      expect(credentials.kind, AdminCredentialsKind.applicationDefault);
      expect(credentials.auth.v, isNull);
      expect(credentials.isGcloud, isTrue);

      // A service account is not a project id only.
      expect(
        () => db.putProject(
          id,
          projectId: 'demo-project',
          kind: AdminCredentialsKind.serviceAccount,
        ),
        throwsArgumentError,
      );

      // A service account written over it is one again.
      await db.addProject(
        projectId: 'demo-project',
        kind: AdminCredentialsKind.firebaseLogin,
      );
      await db.put(id, serviceAccount: _serviceAccount());
      credentials = (await db.get(id))!;
      expect(credentials.kind, AdminCredentialsKind.serviceAccount);
      expect(adminCredentialsSubtitle(credentials), 'demo-project');
      await db.close();
    });

    test('the kinds', () {
      expect(AdminCredentialsKind.values.map((kind) => kind.loginAuth), [
        null,
        'firebase',
        'gcloud',
        null,
      ]);
      expect(AdminCredentialsKind.values.map((kind) => kind.isProjectOnly), [
        false,
        true,
        true,
        true,
      ]);
    });

    test('lists them by name', () async {
      var db = await _newDb();
      await db.add(label: 'zulu', serviceAccount: _serviceAccount());
      await db.add(label: 'alpha', serviceAccount: _serviceAccount());
      expect((await db.list()).map((credentials) => credentials.displayName), [
        'alpha',
        'zulu',
      ]);
      await db.close();
    });

    test('remembers which one is selected', () async {
      var db = await _newDb();
      expect(await db.current(), isNull);
      var id = await db.add(label: 'Demo', serviceAccount: _serviceAccount());

      await db.setCurrentId(id);
      expect(await db.currentId(), id);
      expect((await db.current())!.label.v, 'Demo');

      // Deleting the selected one forgets the selection.
      await db.delete(id);
      expect(await db.currentId(), isNull);
      expect(await db.current(), isNull);
      await db.close();
    });

    test('is a plain sdb database, explorable like any other', () async {
      var db = await _newDb();
      await db.add(label: 'Demo', serviceAccount: _serviceAccount());
      var repository = SdbObjectRepository(db.database);
      var collections = await repository.listCollections();
      expect(
        collections.map((collection) => collection.name),
        containsAll(['credentials', 'settings']),
      );
      await db.close();
    });
  });

  group('AdminCredentialsScreen', () {
    _testWidgets('adds a service account and selects it', (tester) async {
      var db = await _newDb();
      await tester.pumpWidget(
        MaterialApp(home: AdminCredentialsScreen(credentialsDb: db)),
      );
      await _settle(tester);
      expect(
        find.text('No credentials yet, add a project or a service account'),
        findsOneWidget,
      );

      await tester.tap(find.byIcon(Icons.add));
      await _settle(tester);
      await tester.tap(find.text('Service account'));
      await _settle(tester);
      await tester.enterText(find.byType(TextField).first, 'Demo');
      await tester.enterText(find.byType(TextField).last, _serviceAccount());
      await tester.tap(find.byIcon(Icons.save));
      await _settle(tester);

      expect(find.text('Demo'), findsOneWidget);
      expect(find.text('demo-project'), findsOneWidget);
      // Nothing selected until it is tapped.
      expect(find.byIcon(Icons.radio_button_unchecked), findsOneWidget);

      await tester.tap(find.text('Demo'));
      await _settle(tester);
      expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);
      expect((await db.current())!.label.v, 'Demo');
      await db.close();
    });

    _testWidgets('adds a project as the firebase login, the default', (
      tester,
    ) async {
      var db = await _newDb();
      await tester.pumpWidget(
        MaterialApp(home: AdminCredentialsScreen(credentialsDb: db)),
      );
      await _settle(tester);

      await tester.tap(find.byIcon(Icons.add));
      await _settle(tester);
      // The project id only, typed: no account to pick it from.
      expect(find.text('Project id'), findsOneWidget);
      expect(find.byIcon(Icons.paste), findsNothing);
      expect(find.byIcon(Icons.list), findsNothing);
      await tester.enterText(find.byType(TextField).last, 'demo-project');
      await tester.tap(find.byIcon(Icons.save));
      await _settle(tester);

      expect(find.text('demo-project (Firebase login)'), findsOneWidget);
      var credentials = (await db.list()).single;
      expect(credentials.kind, AdminCredentialsKind.firebaseLogin);
      expect(credentials.projectId.v, 'demo-project');

      // No json to copy, the kind kept on edit.
      await tester.tap(find.byIcon(Icons.more_vert));
      await _settle(tester);
      expect(find.text('Copy the json'), findsNothing);
      await tester.tap(find.text('Edit'));
      await _settle(tester);
      await tester.tap(find.text('gcloud login'));
      await _settle(tester);
      await tester.tap(find.byIcon(Icons.save));
      await _settle(tester);
      expect(find.text('demo-project (gcloud login)'), findsOneWidget);
      expect((await db.list()).single.kind, AdminCredentialsKind.gcloudLogin);
      await db.close();
    });

    _testWidgets('picks the project among the account ones', (tester) async {
      var db = await _newDb();
      await tester.pumpWidget(
        MaterialApp(
          home: AdminCredentialsScreen(
            credentialsDb: db,
            accessTokenProvider: (kind) =>
                kind.loginAuth == null ? null : _FakeTokenProvider(),
          ),
        ),
      );
      await _settle(tester);

      await tester.tap(find.byIcon(Icons.add));
      await _settle(tester);
      expect(find.byIcon(Icons.list), findsOneWidget);
      // Not for the application default credentials.
      await tester.tap(find.text('Application default'));
      await _settle(tester);
      expect(find.byIcon(Icons.list), findsNothing);
      await db.close();
    });

    _testWidgets('adds a gcloud project', (tester) async {
      var db = await _newDb();
      await tester.pumpWidget(
        MaterialApp(home: AdminCredentialsScreen(credentialsDb: db)),
      );
      await _settle(tester);

      await tester.tap(find.byIcon(Icons.add));
      await _settle(tester);
      await tester.tap(find.text('Application default'));
      await _settle(tester);
      // The project id instead of the json, nothing to paste.
      expect(find.text('Service account json'), findsNothing);
      expect(find.byIcon(Icons.paste), findsNothing);
      await tester.enterText(find.byType(TextField).last, 'Not one');
      await tester.tap(find.byIcon(Icons.save));
      await _settle(tester);
      expect(await db.list(), isEmpty);

      await tester.enterText(find.byType(TextField).last, 'demo-project');
      await tester.tap(find.byIcon(Icons.save));
      await _settle(tester);
      expect(find.text('demo-project (Application default)'), findsOneWidget);
      var credentials = (await db.list()).single;
      expect(credentials.isGcloud, isTrue);
      expect(credentials.projectId.v, 'demo-project');

      // No json to copy.
      await tester.tap(find.byIcon(Icons.more_vert));
      await _settle(tester);
      expect(find.text('Copy the json'), findsNothing);
      await db.close();
    });

    _testWidgets('refuses a service account that is not one', (tester) async {
      var db = await _newDb();
      await tester.pumpWidget(
        MaterialApp(home: AdminCredentialsScreen(credentialsDb: db)),
      );
      await _settle(tester);

      await tester.tap(find.byIcon(Icons.add));
      await _settle(tester);
      await tester.tap(find.text('Service account'));
      await _settle(tester);
      await tester.enterText(find.byType(TextField).last, 'not json');
      await tester.tap(find.byIcon(Icons.save));
      await _settle(tester);

      expect(
        find.text('The service account is not a json object'),
        findsOneWidget,
      );
      expect(await db.list(), isEmpty);
      await db.close();
    });

    _testWidgets('deletes one', (tester) async {
      var db = await _newDb();
      await db.add(label: 'Demo', serviceAccount: _serviceAccount());
      await tester.pumpWidget(
        MaterialApp(home: AdminCredentialsScreen(credentialsDb: db)),
      );
      await _settle(tester);

      await tester.tap(find.byIcon(Icons.more_vert));
      await _settle(tester);
      await tester.tap(find.text('Delete'));
      await _settle(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await _settle(tester);

      expect(await db.list(), isEmpty);
      await db.close();
    });
  });

  group('AdminExplorerScreen', () {
    _testWidgets('offers every explorer, firestore needing credentials', (
      tester,
    ) async {
      var db = await _newDb();
      await tester.pumpWidget(
        MaterialApp(home: AdminExplorerScreen(credentialsDb: db)),
      );
      await _settle(tester);

      expect(find.text('Apps'), findsOneWidget);
      expect(find.text('Firestore explorer'), findsOneWidget);
      expect(find.text('Users explorer'), findsOneWidget);
      expect(find.text('File system explorer'), findsOneWidget);
      expect(find.text('Sembast explorer'), findsOneWidget);
      expect(find.text('Sdb explorer'), findsOneWidget);
      expect(find.text('Any database'), findsOneWidget);
      // Without credentials, the apps, firestore and the users say so rather
      // than opening.
      expect(find.text('None selected'), findsOneWidget);
      expect(find.text('Pick a set of credentials first'), findsNWidgets(3));
      await db.close();
    });

    _testWidgets('names the selected credentials', (tester) async {
      var db = await _newDb();
      var id = await db.add(label: 'Demo', serviceAccount: _serviceAccount());
      await db.setCurrentId(id);
      await tester.pumpWidget(
        MaterialApp(home: AdminExplorerScreen(credentialsDb: db)),
      );
      await _settle(tester);

      expect(
        find.text('Demo (demo-project), through the rest apis'),
        findsOneWidget,
      );
      expect(find.text('As Demo, backup included'), findsOneWidget);
      expect(find.text('As Demo, listed'), findsOneWidget);
      await db.close();
    });

    _testWidgets('a login the build cannot use says so', (tester) async {
      var db = await _newDb();
      var id = await db.addProject(
        label: 'Demo',
        projectId: 'demo-project',
        kind: AdminCredentialsKind.firebaseLogin,
      );
      await db.setCurrentId(id);
      await tester.pumpWidget(
        MaterialApp(home: AdminExplorerScreen(credentialsDb: db)),
      );
      await _settle(tester);

      expect(
        find.text(
          'Demo (demo-project), as the Firebase login, through the rest apis',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Apps'));
      await _settle(tester);
      expect(
        find.text('This build cannot reach a project as the Firebase login'),
        findsOneWidget,
      );
      await db.close();
    });
  });

  group('admin roots', () {
    test('offer the whole file system and the home directory', () {
      var roots = adminFileSystemRoots(homePath: '/home/demo');
      expect(roots.first.name, 'Whole file system');
      expect(roots[1].name, 'Home');
      expect(roots[1].description, '/home/demo');
      // The app roots follow.
      expect(
        roots.map((root) => root.name),
        containsAll(['Documents', 'Support', 'Memory']),
      );
    });

    test('leave the home one out when there is none', () {
      var roots = adminFileSystemRoots();
      expect(roots.map((root) => root.name), isNot(contains('Home')));
    });
  });
}

/// A token provider that is never asked for a token.
class _FakeTokenProvider implements GoogleAccessTokenProvider {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
