import 'package:festenao_common/api/festenao_api_fs_entity.dart';
import 'package:festenao_common/festenao_quizz.dart';
import 'package:festenao_common/firebase/firestore_database.dart';
import 'package:tkcms_common/tkcms_server.dart';

import 'festeano_server_app.dart';
import 'festeano_server_entity_handler.dart';
import 'festenao_app_status_handler.dart';
import 'festenao_email_invite_mailer.dart';
import 'festenao_entity_purge.dart';
import 'festenao_user_plan_handler.dart';

/// Festenao server app with the projects: the project entity commands and
/// the quizz commands of the projects, the app a deployed function runs.
///
/// It has no raw firestore access (get/set/delete any document): the test
/// app adds it (`FestenaoServerAppTest`), never a deployed function.
class FestenaoProjectsServerApp extends FestenaoServerApp {
  /// Creates the app; [version], the version of the deployed functions, is
  /// reported by the `info` command.
  FestenaoProjectsServerApp({
    required super.context,
    super.app,
    super.version,
  }) {
    initFestenaoFsEntityApiBuilders<FsProject>();
  }

  /// Firestore database.
  late var fsDatabase = FestenaoFirestoreDatabase(
    firebaseContext: firebaseContext,
    flavorContext: appFlavorContext,
  );

  /// The condition added to making a project public, none by default: a test
  /// sets it to exercise [FestenaoEntityHandlerOptions.setPublicCheck].
  FestenaoEntitySetPublicCheck? projectSetPublicCheck;

  /// The mailer of the project email invites, none until its `mailer` is set
  /// (a test, or the app at start: the invite mails then go).
  final projectEmailInviteMailer = FestenaoEmailInviteMailerDelegate();

  /// Whether creating, joining or accepting an invite of a project needs a
  /// verified email ([FestenaoEntityHandlerOptions.requireVerifiedEmail]),
  /// false by default: set at start, before the first request.
  bool projectRequireVerifiedEmail = false;

  /// Since when the accesses to the projects hold the account of their user
  /// ([FestenaoEntityHandlerOptions.accountStoredSince]): set at start,
  /// before the first request.
  DateTime? projectAccountStoredSince;

  /// The users' plans of the app (the create limits set by the app admins,
  /// the blocked users), none by default: once set at start, its commands
  /// are served and the commands of a blocked user refused.
  FestenaoUserPlanHandler? userPlanHandler;

  /// The status of the apps (normal, read only, maintenance), none by
  /// default: once set at start, [onCommand] first refuses the commands it
  /// does not allow ([FestenaoAppStatusHandler.requireAvailable]).
  FestenaoAppStatusHandler? appStatusHandler;

  /// Project handler.
  late final projectHandler = FestenaoEntityHandler(
    app: this,
    entityAccess: fsDatabase.projectDb,
    options: FestenaoEntityHandlerOptions(
      setPublicCheck: ({required userId, required entityId}) async =>
          await projectSetPublicCheck?.call(
            userId: userId,
            entityId: entityId,
          ) ??
          true,
      emailInviteMailer: projectEmailInviteMailer,
      requireVerifiedEmail: projectRequireVerifiedEmail,
      accountStoredSince: projectAccountStoredSince,
    ),
  );

  /// The project handlers added by [addAppProjectHandler], tried before
  /// [projectHandler].
  final _appProjectHandlers = <FestenaoEntityHandler<FsProject>>[];

  /// Serves the projects of [app] (`app/<app>/project`, its own app admins)
  /// for the requests naming it, with [options] (a create limit, see
  /// [FestenaoEntityHandlerOptions.createLimit]): at start. [app] may be the
  /// server's own, its handler then replacing [projectHandler]. The cron
  /// purges its deleted projects too ([cronApps]).
  FestenaoEntityHandler<FsProject> addAppProjectHandler(
    String app, {
    FestenaoEntityHandlerOptions options = const FestenaoEntityHandlerOptions(),
  }) {
    var handler = FestenaoEntityHandler<FsProject>(
      app: this,
      entityAccess: fsDatabase.copyWithAppId(app).projectDb,
      appId: app,
      options: options,
    );
    _appProjectHandlers.add(handler);
    return handler;
  }

  /// The apps listed in the `info` answer: [app], then the app of each
  /// [addAppProjectHandler] handler in order, each one once.
  @override
  List<String> get infoApps =>
      {app, for (var handler in _appProjectHandlers) ?handler.appId}.toList();

  /// Every app served ([infoApps]): the projects of [addAppProjectHandler]
  /// are purged as the ones of [app].
  @override
  List<String> get cronApps => infoApps;

  /// Quizz handler, the quizz data of a project living at
  /// `app/<app>/project/<projectId>/data/<dataId>`.
  late final quizzHandler = QuizzServerHandler(
    options: QuizzServerHandlerOptions(
      firestore: fsDatabase.firestore,
      rootDocumentResolver: festenaoQuizzRootDocumentResolver(app: app),
    ),
  );

  /// The handlers a module registers (the commands of a private module, say),
  /// tried after the project and quizz ones: add them once, at start.
  final moduleApiHandlers = <FestenaoApiHandler>[];

  /// The handlers tried in order by [onCommand], before the base commands.
  List<FestenaoApiHandler> get apiHandlers => [
    ?userPlanHandler,
    ..._appProjectHandlers,
    projectHandler,
    quizzHandler,
    ...moduleApiHandlers,
  ];

  /// Tells the [apiHandlers] keeping something about the entity
  /// ([FestenaoEntityPurgeHandler]: the forms, the registrations...), so that
  /// they delete it.
  @override
  Future<void> onEntityPurge({
    required String app,
    required String entityType,
    required String entityId,
  }) async {
    for (var handler in apiHandlers) {
      if (handler case FestenaoEntityPurgeHandler purgeHandler) {
        await purgeHandler.onEntityPurge(
          app: app,
          entityType: entityType,
          entityId: entityId,
        );
      }
    }
  }

  /// The commands of [FestenaoServerApp], then those of [apiHandlers] that
  /// declare theirs ([ApiCommandCatalogProvider]), in their order.
  @override
  List<ApiCommandDef> get commandDefs => [
    ...super.commandDefs,
    for (var handler in apiHandlers)
      if (handler case ApiCommandCatalogProvider provider)
        ...provider.commandDefs,
  ];

  @override
  Future<ApiResult> onCommand(ApiRequest apiRequest) async {
    await appStatusHandler?.requireAvailable(apiRequest);
    await userPlanHandler?.requireNotBlocked(apiRequest);
    for (var handler in apiHandlers) {
      var result = await handler.onCommandOrNull(apiRequest);
      if (result != null) {
        return result;
      }
    }
    return super.onCommand(apiRequest);
  }
}
