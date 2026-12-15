import 'package:festenao_common/data/festenao_projects_sdb.dart';
import 'package:festenao_common/firebase/firestore_database.dart';
import 'package:tekartik_firebase_firestore/firestore.dart';

/// The picture of the festenao projects ([FsProject.picture]).
extension FestenaoFirestoreDatabasePictureExt on FestenaoFirestoreDatabase {
  /// Sets the picture of the project [projectId] (an id of the app's
  /// catalog), none when [picture] is null; the project writers can write
  /// it.
  ///
  /// The local mirror (`SdbUserProject.picture`) follows on the next sync
  /// of the user projects (`UserProjectsSdbSynchronizer.syncOne`).
  Future<void> setProjectPicture(String projectId, String? picture) => projectDb
      .fsEntityRef(projectId)
      .raw(firestore)
      .set({'picture': picture}, SetOptions(merge: true));

  /// Sets the picture of [projectId] (see [setProjectPicture]) and updates
  /// its local mirror in [projectsSdb] for [userId] right away.
  Future<void> setProjectPictureAndMirror(
    String projectId,
    String? picture, {
    required UserProjectsSdb projectsSdb,
    required String userId,
  }) async {
    await setProjectPicture(projectId, picture);
    var synchronizer = UserProjectsSdbSynchronizer(
      projectsSdb: projectsSdb,
      fsProjects: projectDb,
    );
    try {
      await synchronizer.syncOne(userId: userId, projectId: projectId);
    } finally {
      synchronizer.dispose();
    }
  }
}
