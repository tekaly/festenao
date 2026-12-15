import 'package:festenao_common/data/festenao_projects_sdb.dart';
import 'package:festenao_common/firebase/firestore_database.dart';
import 'package:festenao_common/firebase/project_picture.dart';
import 'package:test/test.dart';
import 'package:tkcms_common/tkcms_firebase.dart';
import 'package:tkcms_common/tkcms_flavor.dart';

void main() {
  setUpAll(initFestenaoFsBuilders);

  test('set, read and mirror locally', () async {
    var firebaseContext = (await initFirebaseServicesMemory()).initContext();
    var db = FestenaoFirestoreDatabase(
      firebaseContext: firebaseContext,
      flavorContext: AppFlavorContext.test,
    );
    const userId = 'u1';
    var projectId = await db.projectDb.createEntity(
      userId: userId,
      entity: FsProject()
        ..name.v = 'Festival'
        ..modules.v = ['meals'],
    );
    var projectsSdb = UserProjectsSdb(
      name: 'projects',
      factory: newSdbFactoryMemory(),
    );
    var synchronizer = UserProjectsSdbSynchronizer(
      projectsSdb: projectsSdb,
      fsProjects: db.projectDb,
    );
    await synchronizer.syncUserProjects(userId: userId);
    var local = (await projectsSdb.getProject(projectId, userId: userId))!;
    expect(local.picture.v, isNull);

    // The full sync mirrors it.
    await db.setProjectPicture(projectId, 'music');
    var fsProject = await db.projectDb.fsEntityRef(projectId).get(db.firestore);
    expect(fsProject.picture.v, 'music');
    expect(fsProject.name.v, 'Festival');
    expect(fsProject.modules.v, ['meals']);
    await synchronizer.syncUserProjects(userId: userId);
    local = (await projectsSdb.getProject(projectId, userId: userId))!;
    expect(local.picture.v, 'music');

    // The single project sync too, the name kept.
    await db.setProjectPictureAndMirror(
      projectId,
      'sun',
      projectsSdb: projectsSdb,
      userId: userId,
    );
    local = (await projectsSdb.getProject(projectId, userId: userId))!;
    expect(local.picture.v, 'sun');
    expect(local.name.v, 'Festival');

    // None.
    await db.setProjectPictureAndMirror(
      projectId,
      null,
      projectsSdb: projectsSdb,
      userId: userId,
    );
    local = (await projectsSdb.getProject(projectId, userId: userId))!;
    expect(local.picture.v, isNull);
    synchronizer.dispose();
    await projectsSdb.close();
  });
}
