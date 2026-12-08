/// An admin build: everything the explorers reach, behind credentials the app
/// itself holds.
///
/// [AdminExplorerScreen] is the whole of it in one list — firestore and the
/// users through a service account, the file system from wherever it is
/// rooted, and any sembast or sdb database by its path — so an app shows it
/// behind one item of its start page.
///
/// The credentials live in an sdb database of their own
/// ([AdminCredentialsDb]), which the user manages from the app: a project id
/// reached as an account logged in on the machine (`firebase login`, `gcloud
/// auth login`, [AdminCredentialsKind], given an [AdminAccessTokenProvider]),
/// or a pasted service account; picking which one to use, deleting one. It is a plain sdb
/// database, so the explorer opens it like any other when something looks
/// wrong.
///
/// The apps of the project come with it ([AdminAppsScreen]): every app and
/// project, who may do what on them, an admin or a super admin made.
///
/// On linux (`admin_explorer_io.dart`), the service account of
/// `FESTENAO_SERVICE_ACCOUNT` and the service account files are copied in the
/// credentials, firebase is reached through the admin sdk, and
/// `adminAccessTokenProvider` gives the accounts logged in on the machine.
///
/// ```dart
/// var credentialsDb = await AdminCredentialsDb.open(sdbFactory);
/// await goToAdminExplorerScreen(
///   context,
///   credentialsDb: credentialsDb,
///   homePath: Platform.environment['HOME'],
/// );
/// ```
library;

export 'package:festenao_common/admin/festenao_apps_admin.dart'
    show
        FestenaoAdminApp,
        FestenaoAdminFirebase,
        FestenaoAdminProject,
        FestenaoAdminUserEntityAccess,
        FestenaoAppsAdmin,
        FestenaoUserAccessGrant,
        festenaoAdminFirebaseRest;

export 'file_system_explorer_flutter.dart';
export 'firebase_users_explorer_flutter.dart';
export 'firestore_explorer_flutter.dart';
export 'src/admin/admin_apps_screen.dart'
    show
        AdminAppScreen,
        AdminAppsScreen,
        AdminEntityUserAccessScreen,
        AdminUserAccessScreen,
        adminUserAccessAction,
        goToAdminAppScreen,
        goToAdminAppsScreen,
        goToAdminEntityUserAccessScreen,
        goToAdminUserAccessScreen;
export 'src/admin/admin_credentials.dart'
    show
        AdminAccessTokenProvider,
        AdminCredentials,
        AdminCredentialsDb,
        AdminCredentialsKind,
        adminCredentialsAuthFirebase,
        adminCredentialsAuthGcloud,
        adminCredentialsDatabaseSchema,
        adminCredentialsProjectIdIndex,
        adminCredentialsStore,
        adminCurrentCredentialsKey,
        adminGcloudProjectIdError,
        adminServiceAccountError,
        adminServiceAccountMap,
        adminServiceAccountProjectId,
        adminSettingsStore,
        initAdminCredentialsBuilders;
export 'src/admin/admin_credentials_screen.dart'
    show
        AdminCredentialsEditScreen,
        AdminCredentialsScreen,
        adminCredentialsSubtitle,
        goToAdminCredentialsEditScreen,
        goToAdminCredentialsScreen;
export 'src/admin/admin_explorer_screen.dart'
    show
        AdminExplorerScreen,
        adminFileSystem,
        adminFileSystemRootPath,
        adminFileSystemRoots,
        goToAdminExplorerScreen;
