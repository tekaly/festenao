import 'package:festenao_admin_base_app/firebase/firestore_database.dart';
import 'package:festenao_admin_base_app/sembast/projects_db.dart';
import 'package:festenao_admin_base_app/utils/sembast_utils.dart';
import 'package:festenao_common/api/festenao_api_client.dart'
    show globalFestenaoApiServiceOrNull;
import 'package:festenao_common/api/festenao_api_fs_entity_client.dart'
    show festenaoCreateEntity;
import 'package:festenao_common/auth/festenao_auth.dart';
import 'package:tkcms_common/tkcms_audi.dart';
import 'package:tkcms_common/tkcms_common.dart';
import 'package:tkcms_common/tkcms_firestore.dart';

/// Projects screen bloc state
class ProjectEditScreenBlocState {
  final TkCmsFbIdentity? identity;

  /// User
  FirebaseUser? get user => identity?.user;

  /// Projects
  final DbProject? project;

  /// Projects screen bloc state
  ProjectEditScreenBlocState({this.project, this.identity});
}

/// Projects screen bloc
class ProjectEditScreenBloc
    extends AutoDisposeStateBaseBloc<ProjectEditScreenBlocState> {
  final DbProject? project; // null for creation

  String get projectId => project!.id;
  bool get isCreate => project == null;

  FirebaseUser? firebaseUser;
  TkCmsFbIdentity? firebaseIdentity;

  /// Projects screen bloc
  ProjectEditScreenBloc({this.project}) {
    () async {
      var identity = firebaseIdentity =
          ((await globalTkCmsFbIdentityBloc.state.first).identity);
      // The creator of a project becomes its admin (null for a service
      // account).
      firebaseUser = identity?.user;
      if (identity == null) {
        add(ProjectEditScreenBlocState());
      } else {
        add(ProjectEditScreenBlocState(project: project, identity: identity));
      }
    }();
  }

  Future<void> saveProject(DbProject project) async {
    await globalProjectsDb.ready;
    var fsDb = globalFestenaoFirestoreDatabase;
    var firestore = fsDb.firestore;
    if (isCreate) {
      var fsProject = FsProject()..name.setValue(project.name.v);
      var identity = firebaseIdentity;
      var userId = firebaseUser?.uid;

      // Through the server when the app has one (its checks: a verified
      // email, the create limit), a service account writes it.
      var projectUid = await festenaoCreateEntity(
        entityAccess: fsDb.projectDb,
        entity: fsProject,
        userId: userId,
        apiService: globalFestenaoApiServiceOrNull,
      );
      if (userId == null) {
        var newDbProject = DbProject()
          ..fromFirestore(
            fsProject: fsProject,
            projectId: projectUid,
            projectAccess: TkCmsFsUserAccess.admin(),
            userId: identity!.userLocalId!,
          );
        await globalProjectsDb.addProject(newDbProject);
      } else {
        var userProjectAccess = await fsDb.projectDb
            .fsUserEntityAccessRef(userId, projectUid)
            .get(firestore);
        var newDbProject = DbProject()
          ..fromFirestore(
            fsProject: fsProject,
            projectId: projectUid,
            projectAccess: userProjectAccess,
            userId: userId,
          );
        await globalProjectsDb.addProject(newDbProject);
      }
    } else {
      await firestore.cvRunTransaction((txn) async {
        var fsProjectRef = fsDb.projectDb.fsEntityRef(project.fsId);

        var fsProject = await txn.refGet(fsProjectRef);
        if (!fsProject.exists) {
          throw UnsupportedError('project not found');
        }
        fsProject.name.setValue(project.name.v);
        txn.refUpdate(fsProjectRef, fsProject);
      });
      await globalProjectsDb.db.transaction((txn) async {
        var dbProject = await dbProjectStore.record(projectId).get(txn);
        if (dbProject == null) {
          throw UnsupportedError('Local project not found');
        }
        dbProject.name.v = project.name.v;
        await dbProjectStore.record(projectId).put(txn, dbProject);
      });
    }
  }
}
