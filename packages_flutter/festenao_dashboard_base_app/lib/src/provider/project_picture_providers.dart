import 'package:festenao_admin_base_app/firebase/firestore_database.dart';
import 'package:festenao_common/firebase/project_picture.dart';
import 'package:festenao_dashboard_base_app/src/provider/festenao_user_projects.dart';
import 'package:festenao_dashboard_base_app/src/provider/project_access_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tkcms_common/tkcms_auth.dart';

/// Sets the picture of the project [projectId] (an id of the app's
/// catalog, none when [picture] is null) and its local mirror for the
/// signed in user, so the screens listing the projects follow right away.
/// The project writers can.
Future<void> dashboardSetProjectPicture(
  WidgetRef ref,
  String projectId,
  String? picture,
) async {
  var userId = ref.read(rpdIdentityProvider)?.userOrAccountId;
  if (userId == null) {
    throw StateError('not signed in');
  }
  await globalFestenaoFirestoreDatabase.setProjectPictureAndMirror(
    projectId,
    picture,
    projectsSdb: ref.read(rpdUserProjectsDbProvider),
    userId: userId,
  );
}
