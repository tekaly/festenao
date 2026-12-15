import 'package:festenao_common/data/festenao_cv.dart';
import 'package:festenao_common/data/festenao_firestore.dart';
import 'package:festenao_common/form/src/fs_form_model.dart';
import 'package:tkcms_common/tkcms_firestore.dart';

/// User doc per app:
///   `app/<appId>/user_prv/<userId>/data/projects``.
/// Entity doc:
///   `app/<appId>/entity/<entityId>/`.
/// Entity public get doc:
///   `app/<appId>/public/get/entity/<entityId>/`.
/// Initializes Festenao Firestore builders.
void initFestenaoFsBuilders() {
  initTkCmsFsBuilders();
  initFestenaoCvBuilders();
  cvAddConstructors([
    FsExport.new,
    FsProject.new,
    TkCmsFsInviteEntity<FsProject>.new,
    TkCmsFsEmailInvite<FsProject>.new,
  ]);
  initFsFormBuilders();
}

/// Main entity database for projects.
class FsProject extends TkCmsFsProject {
  /// The current slug of the project url (`/p/<slug>`), see
  /// `FestenaoFirestoreDatabaseSlugExt.setProjectSlug`; the slug registry
  /// (`app/<app>/slug/<slug>`) is the reference, this is its copy for the
  /// screens showing the project.
  final slug = CvField<String>('slug');

  /// Every slug of the project url: [slug] first, then the other ones that
  /// still open it (the extra urls, see
  /// `FestenaoFirestoreDatabaseSlugExt.addProjectSlug`, and the previous
  /// slugs); the registry copy for the screens, missing on the projects
  /// whose slug was set before it existed.
  final slugs = CvListField<String>('slugs');

  /// The modules on in the project (the features its apps show), every
  /// module when null; see `FestenaoFirestoreDatabaseModulesExt`.
  final modules = CvListField<String>('modules');

  /// The picture of the project, shown with its name: the id of a picture
  /// of the app's own catalog (an app without one ignores it), none when
  /// null; see `FestenaoFirestoreDatabasePictureExt`.
  final picture = CvField<String>('picture');

  @override
  CvFields get fields => [...super.fields, slug, slugs, modules, picture];
}

/// User private entity database.
class FsUserPrv extends TkCmsFsEntity {
  /// User access, copy of the access field.
  final access = CvModelField<TkCmsCvUserAccess>('access');
  @override
  CvFields get fields => [access, ...super.fields];
}

/// Tree definition for synced collections.
final tkCmsSyncedTreeDef = TkCmsCollectionsTreeDef(
  map: {
    'data': {'data': null, 'meta': null},
  },
);

/// Project collection info.
final projectCollectionInfo =
    TkCmsFirestoreDatabaseEntityCollectionInfo<FsProject>(
      id: projectPathPart,
      name: 'Project',
      treeDef: tkCmsSyncedTreeDef,
    );

/// User private collection info.
@Deprecated('User private collection is not used yet, may be removed')
final userPrvCollectionInfo =
    TkCmsFirestoreDatabaseEntityCollectionInfo<FsUserPrv>(
      id: 'project_user',
      name: 'User private',
      treeDef: tkCmsSyncedTreeDef,
    );

/// Main entity database service for Festenao.
class FestenaoFirestoreDatabase extends TkCmsFirestoreDatabaseService {
  /// Project entity database access.
  TkCmsFirestoreDatabaseServiceEntityAccess<FsProject>? _projectDb;

  /// The project entity database access getter.
  TkCmsFirestoreDatabaseServiceEntityAccess<FsProject> get projectDb =>
      _projectDb!;

  /// The project entity database access setter.
  set projectDb(TkCmsFirestoreDatabaseServiceEntityAccess<FsProject> db) {
    _projectDb = db;
  }

  /// App database access.
  late TkCmsFirestoreDatabaseServiceEntityAccess<TkCmsFsApp> appDb;

  /// User private database access.
  @Deprecated('unused to remove')
  late TkCmsFirestoreDatabaseServiceEntityAccess<FsUserPrv> userPrvDb;

  /// Constructor for FestenaoFirestoreDatabase.
  FestenaoFirestoreDatabase({
    required super.firebaseContext,
    required super.flavorContext,
    TkCmsFirestoreDatabaseServiceEntityAccess<FsProject>? projectDb,
  }) {
    _init(projectDb);
  }

  // ignore: unused_element
  void _init(TkCmsFirestoreDatabaseServiceEntityAccess<FsProject>? projectDb) {
    initFestenaoFsBuilders();
    _projectDb =
        projectDb ??
        TkCmsFirestoreDatabaseServiceEntityAccess<FsProject>(
          entityCollectionInfo: projectCollectionInfo,
          firestore: firestore,
          rootDocument: fsAppRoot(app),
        );

    // ignore: deprecated_member_use_from_same_package
    userPrvDb = TkCmsFirestoreDatabaseServiceEntityAccess<FsUserPrv>(
      // ignore: deprecated_member_use_from_same_package
      entityCollectionInfo: userPrvCollectionInfo,
      firestore: firestore,
      rootDocument: fsAppRoot(app),
    );
    appDb = TkCmsFirestoreDatabaseServiceEntityAccess<TkCmsFsApp>(
      entityCollectionInfo: tkCmsFsAppCollectionInfo,
      firestore: firestore,
      rootDocument: null,
    );
  }

  /// Project collection reference.
  CvCollectionReference<FsProject> get fsProjectCollection =>
      projectDb.fsEntityCollectionRef;

  /// Copy with a different appId.
  FestenaoFirestoreDatabase copyWithAppId(String appId) {
    return FestenaoFirestoreDatabase(
      firebaseContext: this.firebaseContext,
      flavorContext: flavorContext.copyWithAppId(appId),
    );
  }
}

/// Global entity database.
FestenaoFirestoreDatabase get globalEntityDatabase =>
    globalFestenaoFirestoreDatabase;

/// Sets the global entity database.
set globalEntityDatabase(FestenaoFirestoreDatabase db) {
  globalFestenaoFirestoreDatabaseOrNull = db;
}

/// Global festenao firestore database or null.
FestenaoFirestoreDatabase? globalFestenaoFirestoreDatabaseOrNull;

/// Global festenao firestore database.
FestenaoFirestoreDatabase get globalFestenaoFirestoreDatabase =>
    globalFestenaoFirestoreDatabaseOrNull!;
