import 'package:festenao_admin_base_app/screen/fs_app_view_screen_bloc.dart';
import 'package:festenao_admin_base_app/screen/project_root_user_edit_screen_bloc.dart';

import 'package:festenao_common/api/festenao_api_fs_entity_client.dart';

import 'package:tkcms_common/tkcms_firestore.dart';

import 'fs_apps_screen_bloc.dart';

class FsAppUserEditScreenParam {
  final String? projectId; // Optional projectId - default is app user
  final String? appId; // Optional appId
  /// Null for creation
  final String? userId;
  FsAppUserEditScreenParam({
    required this.userId,
    this.appId,
    required this.projectId,
  });
}

class FsAppUserEditScreenBlocState {
  final TkCmsEditedFsUserAccess? user;

  FsAppUserEditScreenBlocState(this.user);
}

class FsAppUserEditScreenBloc
    extends FsAppBlocRawBase<FsAppUserEditScreenBlocState> {
  /// Null for creation

  final FsAppUserEditScreenParam param;

  String get appPath => appIdProjectIdUserIdAppPath(
    appIdOrDefault,
    param.projectId,
    param.userId,
  );

  //late StreamSubscription _studiesSubscription;

  FsAppUserEditScreenBloc({required this.param}) : super(appId: param.appId) {
    () async {
      if (!disposed) {
        var userId = param.userId;
        if (userId == null) {
          add(FsAppUserEditScreenBlocState(null));
        } else {
          var userAccessRef = appOrProjectUserAccessCollectionRef(
            projectId: param.projectId,
          ).doc(userId).cast<TkCmsEditedFsUserAccess>();
          var userAccess = await userAccessRef.get(firestore);
          if (!disposed) {
            add(FsAppUserEditScreenBlocState(userAccess));
          }
        }
      }
    }();
  }

  /// The access [userId] has already, null when none: [save] replaces it, a
  /// form adding a user asks first.
  Future<TkCmsEditedFsUserAccess?> existingAccess(String userId) async {
    var access = await appOrProjectUserAccessCollectionRef(
      projectId: param.projectId,
    ).doc(userId).cast<TkCmsEditedFsUserAccess>().get(firestore);
    return access.exists ? access : null;
  }

  Future<void> save(AdminProjectUserEditData data) async {
    var userId = data.userId ?? param.userId!;

    var appId = appIdOrDefault;
    var projectId = param.projectId;

    String entityId;
    if (projectId != null) {
      entityId = projectId;
    } else {
      entityId = appId;
    }
    var fsDb = appOrProjectAccess(projectId: projectId);
    var userAccess = data.user;
    userAccess.fixAccess();

    // Through the api of the app when it has one (the server checks the
    // rights given); written directly otherwise (a service account, a project
    // of another app).
    var apiService = projectId != null
        ? projectApiServiceOrNull
        : appApiServiceOrNull;
    if (apiService != null) {
      await FestenaoApiFsEntityClient<TkCmsFsEntity>(
        apiService: apiService,
        entityAccess: fsDb,
      ).setEntityUserAccess(
        entityId: entityId,
        userId: userId,
        userAccess: userAccess,
      );
      return;
    }
    await fsDb.setEntityUserAccess(
      entityId: entityId,
      userId: userId,
      userAccess: userAccess,
    );
    /*
    if (id == null) {
      var existing = await userAccessRef(data.user.userId!).get(fbFirestore);
      if (existing.exists) {
        throw 'User ${data.user.userId!} already exists';
      }
    }
    await userAccessRef(
      data.user.userId!,
    ).set(fbFirestore, data.user, SetOptions(merge: true));*/
  }
}
