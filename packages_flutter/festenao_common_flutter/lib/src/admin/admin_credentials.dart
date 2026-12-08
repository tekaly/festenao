import 'package:festenao_common/firebase/firebase_service_account.dart';
import 'package:tekartik_app_cv_sdb/app_cv_sdb.dart';
import 'package:tekartik_firebase_tools_common/firebase_manager.dart';

/// How a set of [AdminCredentials] reaches its project.
enum AdminCredentialsKind {
  /// Its service account json, pasted or found on the machine.
  serviceAccount(
    'Service account',
    'The json of a key of a service account, plain or obfuscated',
  ),

  /// A project id only, as the account of `firebase login`, through the rest
  /// apis.
  firebaseLogin(
    'Firebase login',
    'A project id only, as the account of firebase login (an owner or an '
        'editor of the project)',
  ),

  /// A project id only, as the account of `gcloud auth login`, through the
  /// rest apis.
  gcloudLogin(
    'gcloud login',
    'A project id only, as the account of gcloud auth login (an owner or '
        'an editor of the project)',
  ),

  /// A project id only, as the application default credentials
  /// (`gcloud auth application-default login`), through the admin sdk.
  applicationDefault(
    'Application default',
    'A project id only, through the application default credentials '
        '(gcloud auth application-default login); the admin sdk only',
  );

  /// What the user picks it by.
  final String label;

  /// What it means, one line.
  final String description;

  const AdminCredentialsKind(this.label, this.description);

  /// The account logged in on the machine it uses, the name of its access
  /// token provider (`firebase`, `gcloud`), stored in [AdminCredentials.auth];
  /// null for a service account and the application default credentials.
  String? get loginAuth => switch (this) {
    firebaseLogin => adminCredentialsAuthFirebase,
    gcloudLogin => adminCredentialsAuthGcloud,
    serviceAccount || applicationDefault => null,
  };

  /// True when it is a project id only, no service account.
  bool get isProjectOnly => this != serviceAccount;
}

/// The access token provider of the account a login [kind] reaches its
/// project as ([AdminCredentialsKind.firebaseLogin],
/// [AdminCredentialsKind.gcloudLogin]), null when the build cannot use it
/// (the web): `adminAccessTokenProvider` of `admin_explorer_io.dart` on a
/// desktop.
typedef AdminAccessTokenProvider = GoogleAccessTokenProvider? Function(
  AdminCredentialsKind kind,
);

/// [AdminCredentials.auth] of the account of `firebase login`.
const adminCredentialsAuthFirebase = 'firebase';

/// [AdminCredentials.auth] of the account of `gcloud auth login`.
const adminCredentialsAuthGcloud = 'gcloud';

/// One set of admin credentials: a service account, and what it reaches; or
/// a project only, reached as an account logged in on the machine ([auth]:
/// `firebase login`, `gcloud auth login`) or as the application default
/// credentials ([gcloud]). [kind] tells them apart.
///
/// The service account is kept as the json text it was pasted as (a service
/// account, or its obfuscated json `service_account_enc`, decoded by
/// [serviceAccountMap]), so nothing of it is lost to a round trip through a
/// model.
class AdminCredentials extends ScvStringRecordBase {
  /// What the list displays, the project id when it was left empty.
  final label = CvField<String>('label');

  /// The firebase project the service account belongs to.
  final projectId = CvField<String>('projectId');

  /// The service account json, as it was pasted (plain or obfuscated).
  final serviceAccount = CvField<String>('serviceAccount');

  /// True when [projectId] is reached as the gcloud user of the machine (the
  /// application default credentials, `gcloud auth application-default
  /// login`), [serviceAccount] then empty; the admin sdk only.
  final gcloud = CvField<bool>('gcloud');

  /// The account logged in on the machine [projectId] is reached as, through
  /// the rest apis: [adminCredentialsAuthFirebase] (`firebase login`) or
  /// [adminCredentialsAuthGcloud] (`gcloud auth login`); [serviceAccount]
  /// then empty, [gcloud] false. Null otherwise.
  final auth = CvField<String>('auth');

  /// When it was last written.
  final updatedAt = CvField<SdbTimestamp>('updatedAt');

  @override
  CvFields get fields => [
    label,
    projectId,
    serviceAccount,
    gcloud,
    auth,
    updatedAt,
  ];

  /// Whether the project is reached as the application default credentials
  /// (the gcloud user of `gcloud auth application-default login`), see
  /// [gcloud].
  bool get isGcloud => gcloud.v ?? false;

  /// How the project is reached: [auth], else [gcloud], else the service
  /// account.
  AdminCredentialsKind get kind => switch (auth.v) {
    adminCredentialsAuthFirebase => AdminCredentialsKind.firebaseLogin,
    adminCredentialsAuthGcloud => AdminCredentialsKind.gcloudLogin,
    _ =>
      isGcloud
          ? AdminCredentialsKind.applicationDefault
          : AdminCredentialsKind.serviceAccount,
  };

  /// What the list displays: the label, or the project id when there is none.
  String get displayName {
    var label = this.label.v;
    return (label == null || label.isEmpty)
        ? (projectId.v ?? 'unnamed')
        : label;
  }

  /// The service account as a map (decoded when obfuscated), null when the
  /// json does not read as one.
  Map<String, Object?>? get serviceAccountMap =>
      adminServiceAccountMap(serviceAccount.v);
}

/// The stored credentials.
final adminCredentialsStore = scvStringStoreFactory.store<AdminCredentials>(
  'credentials',
);

/// The credentials by project id.
final adminCredentialsProjectIdIndex = adminCredentialsStore.index<String>(
  'projectId',
);

/// What the admin app remembers between runs, the selected credentials among
/// it.
final adminSettingsStore = SdbStoreRef<String, SdbModel>('settings');

/// The key the selected credentials are remembered under.
const adminCurrentCredentialsKey = 'currentCredentialsId';

var _buildersInitialized = false;

/// Registers the admin models with `cv`, which needs to know how to build one
/// before it reads one back.
void initAdminCredentialsBuilders() {
  if (_buildersInitialized) {
    return;
  }
  _buildersInitialized = true;
  cvAddConstructor(AdminCredentials.new);
}

/// The schema of the admin database.
SdbDatabaseSchema adminCredentialsDatabaseSchema() => SdbDatabaseSchema(
  stores: [
    adminCredentialsStore.schema(
      indexes: [adminCredentialsProjectIdIndex.schema(keyPath: 'projectId')],
    ),
    adminSettingsStore.schema(),
  ],
);

/// The service account json [text] as a map, decoded when it is the
/// obfuscated json (`service_account_enc`, see
/// `festenaoServiceAccountEncMap`); null when it is not one, or does not
/// decode.
Map<String, Object?>? adminServiceAccountMap(String? text) {
  try {
    return festenaoServiceAccountMapDecode(
      festenaoServiceAccountMapFromText(text),
    );
  } on StateError {
    return null;
  }
}

/// The `project_id` of the service account json [text], null when it has none.
String? adminServiceAccountProjectId(String? text) =>
    adminServiceAccountMap(text)?['project_id'] as String?;

/// What is wrong with the service account json [text] (plain or obfuscated),
/// null when nothing is.
///
/// It checks the fields a service account is unusable without, so a typo is
/// caught when it is pasted rather than on the first request.
String? adminServiceAccountError(String? text) =>
    festenaoServiceAccountTextError(text);

/// What is wrong with the project id [text] of credentials without a
/// service account ([AdminCredentialsKind.isProjectOnly]), null when nothing
/// is: a google cloud one, 6 to 30 lowercase letters, digits and
/// hyphens, starting with a letter.
String? adminGcloudProjectIdError(String? text) {
  var projectId = text?.trim() ?? '';
  if (projectId.isEmpty) {
    return 'A project id is needed';
  }
  if (!RegExp(r'^[a-z][a-z0-9-]{4,28}[a-z0-9]$').hasMatch(projectId)) {
    return 'Not a project id: 6 to 30 lowercase letters, digits and hyphens';
  }
  return null;
}

/// The credentials the admin app holds, in an sdb database of its own.
///
/// It is a plain sdb database, so the explorer opens it like any other — which
/// is how the credentials are inspected when something looks wrong.
class AdminCredentialsDb {
  /// The database.
  final SdbDatabase database;

  /// Db on [database].
  AdminCredentialsDb(this.database);

  /// Opens the credentials database [name] of [factory].
  static Future<AdminCredentialsDb> open(
    SdbFactory factory, {
    String name = 'admin_credentials.db',
  }) async {
    initAdminCredentialsBuilders();
    var database = await factory.openDatabase(
      name,
      options: SdbOpenDatabaseOptions(
        version: 1,
        schema: adminCredentialsDatabaseSchema(),
      ),
    );
    return AdminCredentialsDb(database);
  }

  /// Every set of credentials, by label.
  Future<List<AdminCredentials>> list() async {
    var list = await adminCredentialsStore.findRecords(database);
    list.sort(
      (one, other) => one.displayName.toLowerCase().compareTo(
        other.displayName.toLowerCase(),
      ),
    );
    return list;
  }

  /// The credentials of id [id], null when there are none.
  Future<AdminCredentials?> get(String id) =>
      adminCredentialsStore.record(id).get(database);

  /// A new credentials id, `credentials_<millis>`, with a suffix when two
  /// are added in the same millisecond (the second overwrote the first).
  Future<String> _newId() async {
    var base = 'credentials_${DateTime.now().millisecondsSinceEpoch}';
    var id = base;
    for (var i = 1; await get(id) != null; i++) {
      id = '${base}_$i';
    }
    return id;
  }

  /// Adds a set of credentials, answering the id it took.
  Future<String> add({
    String? label,
    required String serviceAccount,
    String? projectId,
  }) async {
    var id = await _newId();
    await put(
      id,
      label: label,
      serviceAccount: serviceAccount,
      projectId: projectId,
    );
    return id;
  }

  /// Writes the credentials of id [id], the project id read from the service
  /// account when none is given.
  Future<void> put(
    String id, {
    String? label,
    required String serviceAccount,
    String? projectId,
  }) async {
    var credentials = AdminCredentials()
      ..label.v = label ?? ''
      ..serviceAccount.v = serviceAccount
      ..projectId.v =
          projectId ?? adminServiceAccountProjectId(serviceAccount) ?? ''
      ..updatedAt.v = SdbTimestamp.now();
    await adminCredentialsStore.record(id).put(database, credentials);
  }

  /// Adds the project [projectId] reached as the gcloud user, answering the
  /// id it took.
  Future<String> addGcloud({String? label, required String projectId}) async {
    var id = await _newId();
    await putGcloud(id, label: label, projectId: projectId);
    return id;
  }

  /// Writes the credentials of id [id] as the project [projectId] reached as
  /// the gcloud user, see [AdminCredentials.gcloud].
  Future<void> putGcloud(
    String id, {
    String? label,
    required String projectId,
  }) async {
    var credentials = AdminCredentials()
      ..label.v = label ?? ''
      ..serviceAccount.v = ''
      ..projectId.v = projectId
      ..gcloud.v = true
      ..updatedAt.v = SdbTimestamp.now();
    await adminCredentialsStore.record(id).put(database, credentials);
  }

  /// Adds the project [projectId] reached as [kind] (a login of the machine
  /// or the application default credentials, not a service account),
  /// answering the id it took.
  Future<String> addProject({
    String? label,
    required String projectId,
    required AdminCredentialsKind kind,
  }) async {
    var id = await _newId();
    await putProject(id, label: label, projectId: projectId, kind: kind);
    return id;
  }

  /// Writes the credentials of id [id] as the project [projectId] reached as
  /// [kind]: [AdminCredentials.auth] for a login of the machine, as
  /// [putGcloud] for the application default credentials. An
  /// [ArgumentError] for [AdminCredentialsKind.serviceAccount] (see [put]).
  Future<void> putProject(
    String id, {
    String? label,
    required String projectId,
    required AdminCredentialsKind kind,
  }) async {
    if (!kind.isProjectOnly) {
      throw ArgumentError.value(kind, 'kind', 'a project id only kind');
    }
    if (kind == AdminCredentialsKind.applicationDefault) {
      return putGcloud(id, label: label, projectId: projectId);
    }
    var credentials = AdminCredentials()
      ..label.v = label ?? ''
      ..serviceAccount.v = ''
      ..projectId.v = projectId
      ..auth.v = kind.loginAuth
      ..updatedAt.v = SdbTimestamp.now();
    await adminCredentialsStore.record(id).put(database, credentials);
  }

  /// Removes the credentials of id [id], and forgets them when they were the
  /// selected ones.
  Future<void> delete(String id) async {
    await adminCredentialsStore.record(id).delete(database);
    if (await currentId() == id) {
      await setCurrentId(null);
    }
  }

  /// The id of the selected credentials, null when none is.
  Future<String?> currentId() async {
    var record = await adminSettingsStore
        .record(adminCurrentCredentialsKey)
        .getValue(database);
    return record?['value'] as String?;
  }

  /// The selected credentials, null when none is or they are gone.
  Future<AdminCredentials?> current() async {
    var id = await currentId();
    return id == null ? null : get(id);
  }

  /// Selects the credentials of id [id], none when it is null.
  Future<void> setCurrentId(String? id) async {
    var record = adminSettingsStore.record(adminCurrentCredentialsKey);
    if (id == null) {
      await record.delete(database);
    } else {
      await record.put(database, {'value': id});
    }
  }

  /// Closes the database.
  Future<void> close() => database.close();
}
