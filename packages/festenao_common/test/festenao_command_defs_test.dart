import 'package:festenao_common/api/gdrive_api_service.dart';
import 'package:festenao_common/festenao_firestore.dart';
import 'package:festenao_common/festenao_server.dart';
import 'package:festenao_common/server/festeano_server_object_storage_handler.dart';
import 'package:festenao_common/test/festenao_test_server_test_runner.dart';
import 'package:test/test.dart';
import 'package:tkcms_test/tkcms_test_server_runner.dart';

/// The app of the project handler added next to the server's.
const _otherApp = 'other-app';

/// The entity commands of a project handler: access and read only.
const _projectCommands = <String, (String, bool)>{
  'entity/project/create': ('user', false),
  'entity/project/delete': ('entity', false),
  'entity/project/purge': ('entity', false),
  'entity/project/join': ('entity', false),
  'entity/project/leave': ('user', false),
  'entity/project/create-invite': ('entity', false),
  'entity/project/accept-invite': ('user', false),
  'entity/project/delete-invite': ('entity', false),
  'entity/project/set-public': ('entity', false),
  'entity/project/create-email-invite': ('entity', false),
  'entity/project/list-email-invites': ('entity', true),
  'entity/project/delete-email-invite': ('entity', false),
  // It applies the silent invites.
  'entity/project/check-email-invites': ('user', false),
  'entity/project/accept-email-invite': ('user', false),
  'entity/project/discard-email-invite': ('user', false),
  'entity/project/get-user-info': ('entity', true),
  'entity/project/set-user-access': ('entity', false),
};

/// The command served by a project handler with a create limit only.
const _getCreateLimit = 'entity/project/get-create-limit';

/// The compat aliases of a project handler and the command they alias.
const _projectAliases = <String, String>{
  'project-create-entity': 'entity/project/create',
  'project-delete-entity': 'entity/project/delete',
  'project-purge-entity': 'entity/project/purge',
  'project-join-entity': 'entity/project/join',
  'project-leave-entity': 'entity/project/leave',
  'project-create-invite': 'entity/project/create-invite',
  'project-createEntityInvite': 'entity/project/create-invite',
  'project-accept-invite': 'entity/project/accept-invite',
  'project-acceptEntityInvite': 'entity/project/accept-invite',
  'project-delete-invite': 'entity/project/delete-invite',
  'project-deleteEntityInvite': 'entity/project/delete-invite',
  'project-set-entity-public': 'entity/project/set-public',
};

/// The declarations of [provider] by name.
Map<String, ApiCommandDef> _defsByName(ApiCommandCatalogProvider provider) => {
  for (var def in provider.commandDefs) def.name: def,
};

/// An app entity handler whose create is for an app admin only.
class _AppAdminCreateHandler extends FestenaoEntityHandler<TkCmsFsApp> {
  _AppAdminCreateHandler({required super.app, required super.entityAccess});

  @override
  ApiCommandAccess get createAccess => ApiCommandAccess.appAdmin;
}

/// The error code of what [action] answers or throws, as the server would
/// answer it (`internal` for an error that is not an api one); null for a
/// result.
Future<String?> _errorCodeOf(Future<Object?> Function() action) async {
  try {
    await action();
    return null;
  } catch (e) {
    return apiResponseFromException(e).error.v?.code.v;
  }
}

/// The declared commands of the festenao handlers, on the projects server on
/// memory (the test server: its firestore and object storage handlers too),
/// with a user plan handler and a project handler for another app.
Future<void> main() async {
  // Built before the tests are declared: one test per declared command.
  var context = await initFestenaoTestServerContextAllMemory();
  var serverApp = context.serverApp!;
  serverApp.userPlanHandler = FestenaoUserPlanHandler(
    apps: [serverApp.app],
    firestore: context.fsDatabase.firestore,
    database: context.fsDatabase,
  );
  serverApp.addAppProjectHandler(
    _otherApp,
    options: FestenaoEntityHandlerOptions(createLimit: () => 3),
  );
  tearDownAll(() async {
    await context.close();
  });

  var auth = context.clientContext.firebaseAuth!;
  var credentials = context.clientContext.credentials!;

  /// Through the callable, as the test user when [asUser] (signed in as the
  /// festenao test runners do), without any user otherwise.
  Future<String?> send(ApiRequest request, {required bool asUser}) async {
    await auth.signOut();
    if (asUser) {
      await auth.signInWithEmailAndPassword(
        email: credentials.email,
        password: credentials.password,
      );
    }
    try {
      await context.apiService.callGetApiResult<ApiEmpty>(request);
      return null;
    } on ApiException catch (e) {
      var error = e.error;
      if (error == null) {
        // Not an answer of the server (transport failure).
        rethrow;
      }
      return error.code.v;
    }
  }

  /// The commands of the catalog of the server.
  List<Map<String, Object?>> catalogCommands() =>
      (tkCmsApiCommandCatalog(serverApp)['commands'] as List)
          .cast<Map<String, Object?>>();

  /// The catalog entry of [name] for [app] (null: any app).
  Map<String, Object?>? catalogCommand(String name, {String? app}) {
    for (var command in catalogCommands()) {
      if (command['name'] == name && command['app'] == app) {
        return command;
      }
    }
    return null;
  }

  void expectCommand(
    String name, {
    String? app,
    required String access,
    required bool readOnly,
    String? aliasOf,
  }) {
    var command = catalogCommand(name, app: app);
    var label = app == null ? name : '$name ($app)';
    expect(command, isNotNull, reason: '$label not declared');
    expect(command!['access'], access, reason: '$label access');
    expect(command['readOnly'], readOnly, reason: '$label readOnly');
    expect(command['aliasOf'], aliasOf, reason: '$label aliasOf');
  }

  group('catalog', () {
    test('catalog of the projects server', () {
      for (var MapEntry(key: name, value: (access, readOnly))
          in _projectCommands.entries) {
        expectCommand(name, access: access, readOnly: readOnly);
      }
      for (var MapEntry(key: alias, value: aliasOf)
          in _projectAliases.entries) {
        var (access, readOnly) = _projectCommands[aliasOf]!;
        expectCommand(
          alias,
          access: access,
          readOnly: readOnly,
          aliasOf: aliasOf,
        );
      }
      // No create limit on the server's project handler.
      expect(catalogCommand(_getCreateLimit), isNull);

      // The user plan handler serves the server's app only.
      var app = serverApp.app;
      expectCommand('user-plan/get', app: app, access: 'user', readOnly: true);
      expectCommand(
        'user-plan/set',
        app: app,
        access: 'appAdmin',
        readOnly: false,
      );
      expectCommand(
        'user-plan/claim-project-slug',
        app: app,
        access: 'entity',
        readOnly: false,
      );
      expectCommand(
        'user-plan/release-project-slug',
        app: app,
        access: 'entity',
        readOnly: false,
      );
      expect(
        catalogCommands().where(
          (command) =>
              (command['name'] as String).startsWith('user-plan/') &&
              command['app'] != app,
        ),
        isEmpty,
        reason: 'user-plan/* declared for an app it does not serve',
      );
      expectCommand('quizz/send_result', access: 'public', readOnly: false);
      // Festenao's cron purges.
      expectCommand('cron', access: 'public', readOnly: false);

      // The test server's raw firestore access and object storage.
      expectCommand('firestore/get', access: 'public', readOnly: true);
      expectCommand('firestore/set', access: 'public', readOnly: false);
      expectCommand('firestore/delete', access: 'public', readOnly: false);
      for (var name in [
        GdriveApiService.listCommand,
        GdriveApiService.getItemCommand,
        GdriveApiService.downloadCommand,
        GdriveApiService.getDownloadUrlCommand,
      ]) {
        expectCommand(name, access: 'public', readOnly: true);
      }
      for (var name in [
        GdriveApiService.uploadCommand,
        GdriveApiService.deleteCommand,
      ]) {
        expectCommand(name, access: 'public', readOnly: false);
      }

      var keys = [
        for (var command in catalogCommands())
          '${command['name']} ${command['app']}',
      ];
      expect(keys.toSet(), hasLength(keys.length), reason: 'no duplicate');
    });

    test('an app project handler declares its app', () {
      for (var MapEntry(key: name, value: (access, readOnly))
          in _projectCommands.entries) {
        expectCommand(name, app: _otherApp, access: access, readOnly: readOnly);
      }
      for (var MapEntry(key: alias, value: aliasOf)
          in _projectAliases.entries) {
        var (access, readOnly) = _projectCommands[aliasOf]!;
        expectCommand(
          alias,
          app: _otherApp,
          access: access,
          readOnly: readOnly,
          aliasOf: aliasOf,
        );
      }
      // Its create limit serves it.
      expectCommand(
        _getCreateLimit,
        app: _otherApp,
        access: 'user',
        readOnly: true,
      );
      var otherAppCommands = catalogCommands().where(
        (command) => command['app'] == _otherApp,
      );
      // Not served for it: the user plan handler serves the server's app.
      expect(
        otherAppCommands.where(
          (command) => (command['name'] as String).startsWith('user-plan/'),
        ),
        isEmpty,
      );
      expect(
        otherAppCommands.map((command) => command['name']),
        unorderedEquals([
          ..._projectCommands.keys,
          _getCreateLimit,
          ..._projectAliases.keys,
        ]),
      );
    });

    test('info answers the hash of the catalog', () async {
      var info = await context.apiService.getInfo();
      expect(info.catalog.v, serverApp.catalogHash);
    });
  });

  // Per handler: a failure names the handler (its group).
  var handlerDefs = <(String, String?)>{};
  for (var handler in serverApp.apiHandlers) {
    if (handler case ApiCommandCatalogProvider provider) {
      var defs = provider.commandDefs;
      handlerDefs.addAll(defs.map((def) => (def.name, def.app)));
      var label = handler is FestenaoEntityHandler && handler.appId != null
          ? '${handler.runtimeType} ${handler.appId}'
          : '${handler.runtimeType}';
      group(label, () {
        apiCommandDefsTests(
          commandDefs: () => defs,
          send: send,
          app: serverApp.app,
        );
      });
    }
  }
  // The commands of the server itself (the base ones, the app users ones,
  // festenao's cron).
  group('${serverApp.runtimeType}', () {
    apiCommandDefsTests(
      commandDefs: () => [
        for (var def in serverApp.commandDefs)
          if (!handlerDefs.contains((def.name, def.app))) def,
      ],
      send: send,
      app: serverApp.app,
    );
  });

  group('FestenaoObjectStorageHandler options', () {
    // Not composed in the server: called directly, as the server would.
    var handler = FestenaoObjectStorageHandler(
      options: FestenaoObjectStorageHandlerOptions(
        objectStorage: serverApp.objectStorage!,
        readOnly: true,
        authenticatedCommands: {GdriveApiService.listCommand},
      ),
    );
    test('declarations', () {
      var defs = {for (var def in handler.commandDefs) def.name: def};
      // The commands that write are not served in read only.
      expect(
        defs.keys,
        unorderedEquals([
          GdriveApiService.listCommand,
          GdriveApiService.getItemCommand,
          GdriveApiService.downloadCommand,
          GdriveApiService.getDownloadUrlCommand,
        ]),
      );
      expect(defs[GdriveApiService.listCommand]!.access, ApiCommandAccess.user);
      expect(
        defs[GdriveApiService.getItemCommand]!.access,
        ApiCommandAccess.public,
      );
    });
    apiCommandDefsTests(
      commandDefs: () => handler.commandDefs,
      send: (request, {required asUser}) => _errorCodeOf(() async {
        request.userId.v = asUser ? 'some-user' : null;
        return await handler.onCommandOrNull(request) ??
            (throw (ApiError()..code.v = apiErrorCodeUnimplemented)
                .exception());
      }),
    );
  });

  group('create access', () {
    test('any signed in user by default', () {
      var defs = _defsByName(
        FestenaoEntityHandler<TkCmsFsApp>(
          app: serverApp,
          entityAccess: context.fsDatabase.appDb,
        ),
      );
      expect(defs['entity/app/create']!.access, ApiCommandAccess.user);
      expect(defs['app-create-entity']!.access, ApiCommandAccess.user);
    });
    test('a subclass declares its own', () {
      var defs = _defsByName(
        _AppAdminCreateHandler(
          app: serverApp,
          entityAccess: context.fsDatabase.appDb,
        ),
      );
      // The create command and its alias.
      expect(defs['entity/app/create']!.access, ApiCommandAccess.appAdmin);
      expect(defs['app-create-entity']!.access, ApiCommandAccess.appAdmin);
      expect(defs['app-create-entity']!.aliasOf, 'entity/app/create');
      // The other commands keep theirs.
      expect(defs['entity/app/delete']!.access, ApiCommandAccess.entity);
      expect(defs['entity/app/leave']!.access, ApiCommandAccess.user);
      expect(defs['app-leave-entity']!.access, ApiCommandAccess.user);
    });
  });

  test('descriptions of the app entity', () {
    var defs = _defsByName(
      FestenaoEntityHandler<TkCmsFsApp>(
        app: serverApp,
        entityAccess: context.fsDatabase.appDb,
      ),
    );
    // No article before the type: "a app".
    for (var def in defs.values) {
      expect(
        def.description,
        isNot(contains(RegExp(r'\ba app'))),
        reason: def.name,
      );
    }
    // A live entity is refused, only a deleted one is purged.
    expect(defs['entity/app/purge']!.description, contains('once deleted'));
    expect(
      defs['entity/app/purge']!.description,
      contains('a live one is refused'),
    );
  });

  test('a user plan handler without database declares no slug command', () {
    var handler = FestenaoUserPlanHandler(
      apps: ['my-app', _otherApp],
      firestore: context.fsDatabase.firestore,
    );
    // Its commands for each app it serves.
    expect(handler.commandDefs.map((def) => '${def.name} ${def.app}'), [
      'user-plan/get my-app',
      'user-plan/set my-app',
      'user-plan/get $_otherApp',
      'user-plan/set $_otherApp',
    ]);
  });
}
