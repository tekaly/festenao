import 'dart:async';
import 'dart:typed_data';

import 'package:tekartik_firebase_firestore/firestore.dart' show Timestamp;
import 'package:tekartik_firebase_storage_rest/storage_firebase_rest.dart'
    show FirebaseStorage, GetFilesOptions, StorageUploadFileOptions;

import '../emulator/storage_rules_emulator.dart';
import '../rules/rules_builder.dart';
import '../rules/storage_rules_builder.dart';
import '../sim/rules_evaluator.dart';

/// Password of every storage rules test user.
const storageRulesTestPassword = 'storage-rules-test';

/// What a storage rules test needs, provided by the simulator or by the
/// emulator: the rules under test ([setRules]), files seeded bypassing the
/// rules ([seed]), a current user ([signInOrUp], [signOut]) and the checks
/// of what that user may do (`canGet`, `canList`, `canCreate`, `canUpdate`,
/// `canDelete`).
///
/// On the emulator a check runs the real request: an allowed `canCreate`
/// writes the file, an allowed `canDelete` deletes it.
abstract class StorageRulesTestContext {
  /// True when this is the emulator.
  bool get isEmulator;

  /// The bucket of the files.
  String get bucketName;

  /// Replaces the rules under test with [rules].
  Future<void> setRules(StorageRules rules);

  /// Signs in (creating it if needed) the user [email], returns its uid; the
  /// checks then act as that user.
  Future<String> signInOrUp(String email);

  /// Signs out: the checks then act as an anonymous visitor.
  Future<void> signOut();

  /// Writes [name] bypassing the rules, [bytes] (3 bytes by default) of
  /// [contentType].
  Future<void> seed(
    String name, {
    List<int>? bytes,
    String contentType = 'application/octet-stream',
  });

  /// Whether the current user may download [name] (seed it first).
  Future<bool> canGet(String name);

  /// Whether the current user may list the files under [prefix] (a folder,
  /// without the trailing `/`): the `list` rules matching the path [prefix]
  /// itself, `/user/{uid}/{path=**}` for `user/<uid>`, not
  /// `/user/{uid}/{file}`.
  Future<bool> canList(String prefix);

  /// Whether the current user may create [name] (missing) with [size] bytes
  /// of [contentType].
  Future<bool> canCreate(
    String name, {
    int size = 3,
    String contentType = 'application/octet-stream',
  });

  /// Whether the current user may overwrite [name] (seed it first) with
  /// [size] bytes of [contentType].
  ///
  /// An upload is a `create` for the rules, over an existing file too (then
  /// their `resource`); `update` is a change of the metadata only. Rules
  /// allowing `create` alone let a file be replaced: to write it once they
  /// need `resource == null`.
  Future<bool> canUpdate(
    String name, {
    int size = 3,
    String contentType = 'application/octet-stream',
  });

  /// Whether the current user may delete [name] (seed it first).
  Future<bool> canDelete(String name);

  /// Releases the resources.
  Future<void> close();
}

/// Builds a [StorageRulesTestContext] running [rules].
typedef StorageRulesTestContextBuilder =
    FutureOr<StorageRulesTestContext> Function(StorageRules rules);

/// The simulator backed context: the files are metadata in memory, each
/// check is one [StorageRulesEvaluator] request; [firestore] reads the
/// documents of `firestore.get()`.
class StorageRulesSimTestContext extends StorageRulesTestContext {
  StorageRulesEvaluator _evaluator;

  /// Reads the documents of `firestore.get()` (none when null).
  final RulesDocumentReader? firestore;

  final _files = <String, StorageRulesObject>{};
  FirestoreRulesAuth? _auth;

  /// The last decision, for debugging a failing check.
  RulesDecision? lastDecision;

  /// Creates a context running [rules].
  StorageRulesSimTestContext({required StorageRules rules, this.firestore})
    : _evaluator = StorageRulesEvaluator(rules);

  @override
  bool get isEmulator => false;

  @override
  String get bucketName => 'bucket';

  @override
  Future<void> setRules(StorageRules rules) async {
    _evaluator = StorageRulesEvaluator(rules);
  }

  @override
  Future<String> signInOrUp(String email) async {
    var uid = 'uid_${email.split('@').first}';
    _auth = FirestoreRulesAuth(
      uid: uid,
      token: {'email': email, 'email_verified': false},
    );
    return uid;
  }

  @override
  Future<void> signOut() async {
    _auth = null;
  }

  StorageRulesObject _object(String name, int size, String contentType) =>
      StorageRulesObject(
        name: name,
        bucket: bucketName,
        size: size,
        contentType: contentType,
        timeCreated: Timestamp.now(),
      );

  @override
  Future<void> seed(
    String name, {
    List<int>? bytes,
    String contentType = 'application/octet-stream',
  }) async {
    _files[name] = _object(name, bytes?.length ?? 3, contentType);
  }

  Future<bool> _check(
    RulesMethod method,
    String name, {
    StorageRulesObject? requestResource,
  }) async {
    var decision = await _evaluator.evaluate(
      StorageRulesRequest(
        method: method,
        name: name,
        bucket: bucketName,
        auth: _auth,
        resource: method == RulesMethod.list ? null : _files[name],
        requestResource: requestResource,
      ),
      firestore: firestore,
    );
    lastDecision = decision;
    return decision.allowed;
  }

  @override
  Future<bool> canGet(String name) => _check(RulesMethod.get, name);

  @override
  Future<bool> canList(String prefix) => _check(RulesMethod.list, prefix);

  @override
  Future<bool> canCreate(
    String name, {
    int size = 3,
    String contentType = 'application/octet-stream',
  }) async {
    var object = _object(name, size, contentType);
    var allowed = await _check(
      RulesMethod.create,
      name,
      requestResource: object,
    );
    if (allowed) {
      _files[name] = object;
    }
    return allowed;
  }

  @override
  Future<bool> canUpdate(
    String name, {
    int size = 3,
    String contentType = 'application/octet-stream',
  }) async {
    // An upload over a file is a create, the file its `resource`.
    return canCreate(name, size: size, contentType: contentType);
  }

  @override
  Future<bool> canDelete(String name) async {
    var allowed = await _check(RulesMethod.delete, name);
    if (allowed) {
      _files.remove(name);
    }
    return allowed;
  }

  @override
  Future<void> close() async {}
}

/// The emulator backed context: the storage and auth emulators of
/// [StorageRulesEmulator], each check a real request of the Firebase api.
class StorageRulesEmulatorTestContext extends StorageRulesTestContext {
  /// The emulator.
  final StorageRulesEmulator emulator;

  late FirebaseStorage _storage = emulator.storage();
  late final FirebaseStorage _ownerStorage = emulator.ownerStorage();

  StorageRulesEmulatorTestContext._(this.emulator);

  /// Starts (or reuses) the emulator with [rules], the files and the
  /// accounts of a previous context cleared.
  static Future<StorageRulesEmulatorTestContext> create({
    required StorageRules rules,
    bool debug = false,
  }) async {
    var emulator = await StorageRulesEmulator.start(rules: rules, debug: debug);
    await emulator.clearStorage();
    await emulator.clearAuth();
    return StorageRulesEmulatorTestContext._(emulator);
  }

  @override
  bool get isEmulator => true;

  @override
  String get bucketName => emulator.bucketName;

  @override
  Future<void> setRules(StorageRules rules) =>
      emulator.loadRules(null, rules: rules);

  @override
  Future<String> signInOrUp(String email) async {
    StorageRulesEmulatorUser user;
    try {
      user = await emulator.signUp(
        email: email,
        password: storageRulesTestPassword,
      );
    } on StateError catch (e) {
      if (!e.message.contains('EMAIL_EXISTS')) {
        rethrow;
      }
      user = await emulator.signIn(
        email: email,
        password: storageRulesTestPassword,
      );
    }
    _storage = emulator.storage(user: user);
    return user.uid;
  }

  @override
  Future<void> signOut() async {
    _storage = emulator.storage();
  }

  @override
  Future<void> seed(
    String name, {
    List<int>? bytes,
    String contentType = 'application/octet-stream',
  }) async {
    await _ownerStorage
        .bucket(bucketName)
        .file(name)
        .upload(
          Uint8List.fromList(bytes ?? [1, 2, 3]),
          options: StorageUploadFileOptions(contentType: contentType),
        );
  }

  /// Runs [action]: true when it succeeds, false when the rules refuse it
  /// (a 401 or 403, the `StorageException` of the client says "permission
  /// denied"; its type is not exported by tekartik_firebase_storage).
  Future<bool> _allowed(Future<void> Function() action) async {
    try {
      await action();
      return true;
    } on Exception catch (e) {
      if (e.toString().contains('permission denied')) {
        return false;
      }
      rethrow;
    }
  }

  @override
  Future<bool> canGet(String name) =>
      _allowed(() => _storage.bucket(bucketName).file(name).readAsBytes());

  @override
  Future<bool> canList(String prefix) => _allowed(
    () => _storage
        .bucket(bucketName)
        .getFiles(GetFilesOptions(prefix: '$prefix/', autoPaginate: false)),
  );

  Future<bool> _upload(String name, int size, String contentType) => _allowed(
    () => _storage
        .bucket(bucketName)
        .file(name)
        .upload(
          Uint8List(size),
          options: StorageUploadFileOptions(contentType: contentType),
        ),
  );

  @override
  Future<bool> canCreate(
    String name, {
    int size = 3,
    String contentType = 'application/octet-stream',
  }) => _upload(name, size, contentType);

  @override
  Future<bool> canUpdate(
    String name, {
    int size = 3,
    String contentType = 'application/octet-stream',
  }) => _upload(name, size, contentType);

  @override
  Future<bool> canDelete(String name) =>
      _allowed(() => _storage.bucket(bucketName).file(name).delete());

  @override
  Future<void> close() => emulator.stop();
}
