import 'dart:convert';
import 'dart:io' as io;

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:tekartik_firebase_emulator/firebase_emulator.dart';
import 'package:tekartik_firebase_local/firebase_local.dart';
import 'package:tekartik_firebase_storage_rest/storage_firebase_rest.dart'
    show FirebaseStorage, firebaseStorageServiceFirebaseRest;
import 'package:tekartik_firebase_storage_rest/storage_rest.dart'
    show FirebaseStorageRest;

import '../rules/storage_rules_builder.dart';

/// Default project id of a storage rules emulator: a `demo-` project needs
/// no firebase login and never reaches a real project.
const storageRulesEmulatorDefaultProjectId = 'demo-festenao-storage-rules';

/// Default storage emulator port.
const storageRulesEmulatorDefaultStoragePort = 9199;

/// Default auth emulator port.
const storageRulesEmulatorDefaultAuthPort = 9099;

/// A user of the auth emulator: its uid and the id token the storage
/// emulator reads as `request.auth`.
class StorageRulesEmulatorUser {
  /// The user id.
  final String uid;

  /// The id token.
  final String idToken;

  /// Creates a user of [uid] signed in with [idToken].
  const StorageRulesEmulatorUser({required this.uid, required this.idToken});

  @override
  String toString() => 'User($uid)';
}

/// Runs the storage and auth emulators on a generated firebase folder
/// carrying the storage rules under test (the real rules engine), and hands
/// out [FirebaseStorage] clients of the Firebase api (the one the apps use):
/// anonymous or signed in ones subject to the rules, and an owner one
/// bypassing them, to seed the files.
///
/// ```dart
/// var emulator = await StorageRulesEmulator.start(rules: myRules);
/// var owner = emulator.ownerStorage();
/// await owner.bucket(emulator.bucketName).file('a/b.json').upload(bytes);
/// var user = await emulator.signUp(email: 'u@test.com', password: 'secret');
/// var storage = emulator.storage(user: user); // rules enforced
/// await storage.bucket(emulator.bucketName).file('a/b.json').download();
/// await emulator.stop();
/// ```
///
/// The emulators are started once per folder; when they are already running
/// (started by hand, or by a previous emulator of the same process) the
/// rules are hot loaded through the emulator api instead.
class StorageRulesEmulator {
  /// The project id.
  final String projectId;

  /// The firebase folder (`.firebaserc`, `firebase.json`, `storage.rules`).
  final String path;

  /// The started emulator (or the already running one).
  final FirebaseEmulator emulator;

  /// Emulator host.
  final String host;

  /// Storage emulator port.
  final int storagePort;

  /// Auth emulator port.
  final int authPort;

  final _client = http.Client();

  /// Counts the apps of every emulator of the isolate (the firebase app
  /// names are global).
  static var _appCount = 0;

  StorageRulesEmulator._({
    required this.projectId,
    required this.path,
    required this.emulator,
    required this.host,
    required this.storagePort,
    required this.authPort,
  });

  /// The default bucket of the emulated project.
  String get bucketName => '$projectId.appspot.com';

  /// The firebase.json content of a storage rules only project.
  static Map<String, Object?> firebaseJson({
    int storagePort = storageRulesEmulatorDefaultStoragePort,
    int authPort = storageRulesEmulatorDefaultAuthPort,
  }) => {
    'emulators': {
      'storage': {'port': storagePort},
      'auth': {'port': authPort},
      'ui': {'enabled': false},
      'singleProjectMode': true,
    },
    'storage': {'rules': 'storage.rules'},
  };

  /// Writes the firebase folder at [path] for [projectId] with [rulesText]
  /// (creating it when needed; existing `firebase.json`/`.firebaserc` are
  /// overwritten only when [force] is true or missing).
  static Future<void> writeFirebaseFolder({
    required String path,
    required String projectId,
    required String rulesText,
    bool force = false,
    int storagePort = storageRulesEmulatorDefaultStoragePort,
    int authPort = storageRulesEmulatorDefaultAuthPort,
  }) async {
    await io.Directory(path).create(recursive: true);
    Future<void> writeIfNeeded(String name, String content) async {
      var file = io.File(p.join(path, name));
      if (force || !file.existsSync()) {
        await file.writeAsString(content);
      }
    }

    const encoder = JsonEncoder.withIndent('  ');
    await writeIfNeeded(
      '.firebaserc',
      encoder.convert({
        'projects': {'default': projectId},
      }),
    );
    await writeIfNeeded(
      'firebase.json',
      encoder.convert(
        firebaseJson(storagePort: storagePort, authPort: authPort),
      ),
    );
    await io.File(p.join(path, 'storage.rules')).writeAsString(rulesText);
  }

  /// The default firebase folder of [projectId]:
  /// `.dart_tool/festenao_firebase/emulator/<projectId>` in the current
  /// directory.
  static String defaultPath(String projectId) =>
      p.join('.dart_tool', 'festenao_firebase', 'emulator', projectId);

  /// Whether the emulator can run here (firebase cli installed, or already
  /// running with auth and storage); [path] is the firebase folder.
  static Future<bool> isSupported({String? path}) async {
    var service = FirebaseEmulatorService(
      path: path ?? defaultPath(storageRulesEmulatorDefaultProjectId),
    );
    try {
      await writeFirebaseFolder(
        path: service.path,
        projectId: storageRulesEmulatorDefaultProjectId,
        rulesText: StorageRules().toRulesText(),
      );
      return await service.isSupported(
        options: FirebaseEmulatorOptions(onlyAuth: true, onlyStorage: true),
      );
    } catch (_) {
      return false;
    }
  }

  /// Starts (or reuses) the auth and storage emulators with [rules] (or
  /// [rulesText]) for [projectId].
  ///
  /// [path] is the firebase folder, generated under `.dart_tool` by default;
  /// [debug] logs the emulator output.
  static Future<StorageRulesEmulator> start({
    StorageRules? rules,
    String? rulesText,
    String projectId = storageRulesEmulatorDefaultProjectId,
    String? path,
    String host = 'localhost',
    int storagePort = storageRulesEmulatorDefaultStoragePort,
    int authPort = storageRulesEmulatorDefaultAuthPort,
    bool debug = false,
  }) async {
    rulesText ??= rules!.toRulesText();
    path ??= defaultPath(projectId);
    await writeFirebaseFolder(
      path: path,
      projectId: projectId,
      rulesText: rulesText,
      storagePort: storagePort,
      authPort: authPort,
      force: true,
    );
    var service = FirebaseEmulatorService(path: path);
    var emulator = await service.start(
      options: FirebaseEmulatorOptions(
        projectId: projectId,
        onlyAuth: true,
        onlyStorage: true,
        debug: debug,
      ),
    );
    var rulesEmulator = StorageRulesEmulator._(
      projectId: projectId,
      path: path,
      emulator: emulator,
      host: host,
      storagePort: storagePort,
      authPort: authPort,
    );
    if (emulator is FirebaseRunningEmulator) {
      // Already running: make sure it runs our rules.
      await rulesEmulator.loadRules(rulesText);
    }
    return rulesEmulator;
  }

  Uri _storageUri(String path) => Uri.parse('http://$host:$storagePort/$path');

  Uri _authUri(String path) => Uri.parse('http://$host:$authPort/$path');

  static const _ownerHeaders = {
    'Authorization': 'Bearer owner',
    'Content-Type': 'application/json',
  };

  void _check(http.Response response, String what) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        '$what failed (${response.statusCode}): ${response.body}',
      );
    }
  }

  /// Hot loads [rulesText] (or [rules]) in the running storage emulator.
  Future<void> loadRules(String? rulesText, {StorageRules? rules}) async {
    rulesText ??= rules!.toRulesText();
    var response = await _client.put(
      _storageUri('internal/setRules'),
      headers: _ownerHeaders,
      body: jsonEncode({
        'rules': {
          'files': [
            {'name': 'storage.rules', 'content': rulesText},
          ],
        },
      }),
    );
    _check(response, 'loadRules');
  }

  /// Deletes every file of the storage emulator (the rules are kept).
  Future<void> clearStorage() async {
    var response = await _client.post(
      _storageUri('internal/reset'),
      headers: _ownerHeaders,
    );
    _check(response, 'clearStorage');
  }

  /// Deletes every account of the auth emulator.
  Future<void> clearAuth() async {
    var response = await _client.delete(
      _authUri('emulator/v1/projects/$projectId/accounts'),
      headers: _ownerHeaders,
    );
    _check(response, 'clearAuth');
  }

  Future<StorageRulesEmulatorUser> _signIn(
    String method,
    Map<String, Object?> body,
  ) async {
    var response = await _client.post(
      _authUri('identitytoolkit.googleapis.com/v1/accounts:$method?key=dummy'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({...body, 'returnSecureToken': true}),
    );
    _check(response, method);
    var map = jsonDecode(response.body) as Map;
    return StorageRulesEmulatorUser(
      uid: map['localId'] as String,
      idToken: map['idToken'] as String,
    );
  }

  /// Creates the account of [email] and [password] in the auth emulator,
  /// signed in.
  Future<StorageRulesEmulatorUser> signUp({
    required String email,
    required String password,
  }) => _signIn('signUp', {'email': email, 'password': password});

  /// Signs in [email] with [password] (an account created by [signUp]).
  Future<StorageRulesEmulatorUser> signIn({
    required String email,
    required String password,
  }) => _signIn('signInWithPassword', {'email': email, 'password': password});

  /// A new anonymous user of the auth emulator (signed in, no email).
  Future<StorageRulesEmulatorUser> signInAnonymously() =>
      _signIn('signUp', const {});

  FirebaseStorage _storage(String? idToken) {
    var app = FirebaseLocal().initializeApp(
      options: AppOptions(projectId: projectId, storageBucket: bucketName),
      name: 'storage_rules_${++_appCount}',
    );
    var storage = firebaseStorageServiceFirebaseRest(
      idToken: () async => idToken,
      client: _client,
    ).storage(app);
    (storage as FirebaseStorageRest).useStorageEmulator(host, storagePort);
    return storage;
  }

  /// A storage of the Firebase api subject to the rules, as [user] (signed
  /// out when null).
  FirebaseStorage storage({StorageRulesEmulatorUser? user}) =>
      _storage(user?.idToken);

  /// A storage bypassing the rules (the emulator owner), to seed or read the
  /// files.
  FirebaseStorage ownerStorage() => _storage('owner');

  /// Closes the client and stops the emulator (no-op when it was already
  /// running before [start]).
  Future<void> stop() async {
    _client.close();
    await emulator.stop();
  }
}
