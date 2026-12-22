import 'package:festenao_common/api/festenao_api_fs_entity.dart';
import 'package:festenao_common/api/festenao_api_user_plan.dart';
import 'package:festenao_common/create_rights.dart';
import 'package:festenao_common/festenao_firestore.dart';
import 'package:festenao_common/server/festenao_email_invite_mailer.dart';
import 'package:festenao_common/server/festenao_entity_purge.dart';
import 'package:tekartik_common_utils/common_utils_import.dart';
import 'package:tekartik_firebase_firestore/utils/json_utils.dart';
import 'package:tkcms_common/tkcms_auth.dart';
import 'package:tkcms_common/tkcms_server.dart';

/// The condition an app may add to making an entity public, on top of being
/// an admin of the entity: an app level privilege of [userId], for instance.
/// Returning false refuses the command with `permission-denied`.
typedef FestenaoEntitySetPublicCheck =
    Future<bool> Function({required String userId, required String entityId});

/// The condition an app may add to let [userId] join an entity with
/// [userAccess] without being one of its members nor an app admin: an entity
/// anyone may join, a game joined through its join code... Returning false
/// keeps the default rule (see [FestenaoEntityHandler.onJoinCommand]).
typedef FestenaoEntityJoinCheck =
    Future<bool> Function({
      required String userId,
      required String entityId,
      required TkCmsFsUserAccess userAccess,
    });

/// The entities of a type a user creates through the api when no app admin
/// set their own limit (their plan, `app/<app>/user_plan`), read on each
/// creation; null for no default limit (the limit an app admin set a user
/// still applies).
typedef FestenaoEntityCreateLimit = int? Function();

/// The default of [FestenaoEntityHandlerOptions.accountStoredSince]: the
/// servers store the accounts since the end of 2026.
final festenaoAccountStoredSinceDefault = DateTime.utc(2027);

/// The name and the email of the account of [userId], null when it has none
/// or when it cannot be read: a user joins without it.
Future<TkCmsUserAccount?> festenaoUserAccountOrNull(
  TkCmsServerAppV2 app,
  String userId,
) async {
  try {
    var user = await app.firebaseContext.authOrNull?.getUser(userId);
    return user == null
        ? null
        : TkCmsUserAccount(name: user.displayName, email: user.email);
  } catch (e) {
    // ignore: avoid_print
    print('account of $userId not read: $e');
    return null;
  }
}

/// Options for entity handler.
class FestenaoEntityHandlerOptions {
  /// Creates a new [FestenaoEntityHandlerOptions] with optional
  /// [customIdGenerator], [setPublicCheck] and [joinCheck].
  const FestenaoEntityHandlerOptions({
    @Deprecated('Not used: the festenao client always sends an id')
    this.customIdGenerator,
    this.accountStoredSince,
    this.setPublicCheck,
    this.emailInviteMailer,
    this.joinCheck,
    this.createLimit,
    this.requireVerifiedEmail = false,
    this.createRightRequired = false,
  });

  /// Whether creating an entity through the api needs the create right of
  /// the app ([festenaoCreateRole]): the app admins and the holders of the
  /// app role, `permission-denied` [festenaoCreateRightRequiredMessage]
  /// for anyone else. False by default: any signed in user creates (within
  /// [createLimit]). Needs the app id of the handler.
  final bool createRightRequired;

  /// Whether creating an entity, joining one or accepting any invite needs a
  /// verified email (the account email confirmed, or a Google account):
  /// `failed-precondition` [festenaoVerifiedEmailRequiredMessage] otherwise.
  /// False by default (an invite reserved to an email, an email invite
  /// always need one).
  final bool requireVerifiedEmail;

  /// Custom ID generator function, for a create request without an id (the
  /// festenao client, `FestenaoApiFsEntityClient.createEntity`, chooses one,
  /// to create a single entity when it sends the request again).
  @Deprecated('Not used: the festenao client always sends an id')
  final String Function()? customIdGenerator;

  /// Since when an access holds the name and the email of the account of its
  /// user, stored when it joined: what an admin of the entity reads of a
  /// member. Those of an access created before are read from the account
  /// (the time its document was created, which no client sets).
  /// [festenaoAccountStoredSinceDefault] when null.
  final DateTime? accountStoredSince;

  /// The condition added to making an entity public (or private again), on
  /// top of being an admin of the entity; none by default.
  final FestenaoEntitySetPublicCheck? setPublicCheck;

  /// Sends the mail of a created email invite to its address; none by
  /// default, the invitee then only finds the invite in the app.
  final FestenaoEmailInviteMailer? emailInviteMailer;

  /// The condition letting a user that is neither a member nor an app admin
  /// join an entity; none by default: such a user is given access through an
  /// invite only.
  final FestenaoEntityJoinCheck? joinCheck;

  /// The create limit, none by default. When set, the creators are recorded
  /// (`app/<app>/creator`), [festenaoEntityGetCreateLimitCommand] is served
  /// and a user creates through the api as many entities as the limit an
  /// app admin set them, or as it returns (an app admin any), a deleted
  /// entity freeing its place.
  final FestenaoEntityCreateLimit? createLimit;
}

/// How long after its creation an entity may be the one of a create request
/// sent again: the tries of a client, each waiting for its answer (about a
/// minute at most).
const _createRetryDelay = Duration(minutes: 5);

/// The roles only a holder (or an app super admin) grants through the api:
/// `super_admin`.
const festenaoPrivilegedAccessRoles = [roleSuperAdmin];

/// Entity handler for Festenao entities.
///
/// Declares its commands ([commandDefs]) for the api explorer catalog.
class FestenaoEntityHandler<T extends TkCmsFsEntity>
    implements FestenaoApiHandler, ApiCommandCatalogProvider {
  /// Options for the handler.
  final FestenaoEntityHandlerOptions options;

  /// The server app.
  final TkCmsServerAppV2 app;

  /// Entity access for Firestore operations.
  final TkCmsFirestoreDatabaseServiceEntityAccess<T> entityAccess;

  /// The app of its entities, whose admins are the app admins: when set, it
  /// serves only the requests naming it (a server serving the entities of
  /// several apps has a handler per app), the server's app and every request
  /// otherwise.
  final String? appId;

  /// Firestore instance.
  Firestore get firestore => entityAccess.firestore;

  String get _entityType => entityAccess.entityCollectionInfo.id;
  String get _collectionIdPrefix => _buildCollectionIdPrefix(_entityType);
  static String _buildCollectionIdPrefix(String entityCollectionId) =>
      '$entityCollectionId-';

  /// Checks if the [command] is an entity command for the given [entity].
  static bool isEntityCommand(String entity, String command) {
    return command.startsWith(festenaoEntityCommandPrefix(entity)) ||
        // compat v2
        command.startsWith(_buildCollectionIdPrefix(entity));
  }

  /// Creates a new [FestenaoEntityHandler] with the given [app], [entityAccess], and [options].
  FestenaoEntityHandler({
    required this.app,
    required this.entityAccess,
    this.options = const FestenaoEntityHandlerOptions(),
    this.appId,
  }) {
    // The api models of this entity type (its queries are decoded here).
    initFestenaoFsEntityApiBuilders<T>();
    // The plans and the creators read with a create limit, whether a user
    // plan handler is set or not.
    initFestenaoUserPlanApiBuilders();
  }

  /// Who may create an entity, as [commandDefs] declares
  /// [festenaoEntityCreateCommand] and its compat alias: any signed in user
  /// here ([ApiCommandAccess.user]), the checks of [onCreateCommand].
  ///
  /// A subclass whose [onCreateCommand] checks more (an app admin only:
  /// [ApiCommandAccess.appAdmin]) overrides it.
  ApiCommandAccess get createAccess => ApiCommandAccess.user;

  /// The commands it serves, named from its entity type
  /// (`entity/<type>/...`) and limited to its [appId] (any app when null):
  /// the entity commands ([festenaoEntityGetCreateLimitCommand] only with a
  /// [FestenaoEntityHandlerOptions.createLimit]), then the compat aliases
  /// (`<type>-<command>`, same handler and checks, `aliasOf` the command).
  ///
  /// The access of each is the one of the checks of this class: a subclass
  /// that changes a command's checks declares it again (the create one
  /// through [createAccess], any other by overriding this getter).
  @override
  List<ApiCommandDef> get commandDefs {
    var type = _entityType;
    var hasCreateLimit = options.createLimit != null;
    ApiCommandDef def(
      String name,
      String description, {
      required ApiCommandAccess access,
      bool readOnly = false,
      required CvModel Function() newQuery,
      required CvModel Function() newResult,
    }) => ApiCommandDef(
      name: name,
      description: description,
      access: access,
      readOnly: readOnly,
      newQuery: newQuery,
      newResult: newResult,
      app: appId,
    );
    const user = ApiCommandAccess.user;
    const entity = ApiCommandAccess.entity;
    var defs = [
      def(
        festenaoEntityCreateCommand(type),
        'Creates the $type entityId (a new id when not set) from data (its '
        'fields), the signed in user its admin; answers its id, data and '
        'path.'
        '${options.createRightRequired ? ' Needs the create right of the app '
                  '(an app admin, or the app role $festenaoCreateRole).' : ''}'
        '${hasCreateLimit ? ' Refused past the create limit of the user.' : ''}',
        access: createAccess,
        newQuery: FsCmsEntityCreateApiQuery<T>.new,
        newResult: FsCmsEntityCreateApiResult<T>.new,
      ),
      def(
        festenaoEntityDeleteCommand(type),
        'Marks the $type entityId as deleted (the cron purges it later): an '
        'admin of it or an app admin.',
        access: entity,
        newQuery: FsCmsEntityDeleteApiQuery<T>.new,
        newResult: FsCmsEntityDeleteApiResult<T>.new,
      ),
      def(
        festenaoEntityPurgeCommand(type),
        'Removes the $type entityId for good, its accesses included, once '
        'deleted (a live one is refused): an admin of it or an app admin.',
        access: entity,
        newQuery: FsCmsEntityPurgeApiQuery<T>.new,
        newResult: FsCmsEntityPurgeApiResult<T>.new,
      ),
      def(
        festenaoEntityJoinCommand(type),
        'Sets the access of the signed in user to the $type entityId: within '
        'the access they already have, any for an app admin, or when the app '
        'accepts it; anyone else is given access through an invite.',
        access: entity,
        newQuery: FsCmsEntityJoinApiQuery<T>.new,
        newResult: FsCmsEntityJoinApiResult<T>.new,
      ),
      def(
        festenaoEntityLeaveCommand(type),
        'Removes the access of the signed in user to the $type entityId.',
        access: user,
        newQuery: FsCmsEntityLeaveApiQuery<T>.new,
        newResult: FsCmsEntityLeaveApiResult<T>.new,
      ),
      def(
        festenaoEntityCreateInviteCommand(type),
        'Creates an invite to the $type entityId granting the access of the '
        'query (at most the inviter\'s own), reserved to email when set; '
        'answers its inviteId.',
        access: entity,
        newQuery: FsCmsEntityCreateInviteApiQuery<T>.new,
        newResult: FsCmsEntityCreateInviteApiResult<T>.new,
      ),
      def(
        festenaoEntityAcceptInviteCommand(type),
        'Accepts the invite inviteId of the $type entityId: the signed in '
        'user gets its access (an invite reserved to an email: the account '
        'with that email only).',
        access: user,
        newQuery: FsCmsEntityAcceptInviteApiQuery<T>.new,
        newResult: FsCmsEntityAcceptInviteApiResult<T>.new,
      ),
      def(
        festenaoEntityDeleteInviteCommand(type),
        'Deletes the invite inviteId of the $type entityId: an admin of it or '
        'an app admin.',
        access: entity,
        newQuery: FsCmsEntityDeleteInviteApiQuery<T>.new,
        newResult: FsCmsEntityDeleteInviteApiResult<T>.new,
      ),
      def(
        festenaoEntitySetPublicCommand(type),
        'Makes the $type entityId readable by anyone (public true) or private '
        'again: an admin of it only (no app admin bypass), plus the condition '
        'of the app when it has one.',
        access: entity,
        newQuery: FsCmsEntitySetPublicApiQuery<T>.new,
        newResult: FsCmsEntitySetPublicApiResult<T>.new,
      ),
      def(
        festenaoEntityCreateEmailInviteCommand(type),
        'Creates (or updates) an invite to the $type entityId addressed to '
        'email, granting the access of the query: an admin of it or an app '
        'admin; its mail goes when the server has a mailer (mailSent). A '
        'silent one, for an app admin only, sends nothing and applies when '
        'the person signs in.',
        access: entity,
        newQuery: FsCmsEntityCreateEmailInviteApiQuery<T>.new,
        newResult: FsCmsEntityCreateEmailInviteApiResult<T>.new,
      ),
      def(
        festenaoEntityListEmailInvitesCommand(type),
        'Lists the email invites of the $type entityId, most recent first, '
        'of the given status only when set: an admin of it or an app admin.',
        access: entity,
        readOnly: true,
        newQuery: FsCmsEntityListEmailInvitesApiQuery<T>.new,
        newResult: FsCmsEntityListEmailInvitesApiResult<T>.new,
      ),
      def(
        festenaoEntityDeleteEmailInviteCommand(type),
        'Revokes the email invite inviteId of the $type entityId, whatever '
        'its status: an admin of it or an app admin.',
        access: entity,
        newQuery: FsCmsEntityDeleteEmailInviteApiQuery<T>.new,
        newResult: FsCmsEntityDeleteEmailInviteApiResult<T>.new,
      ),
      def(
        festenaoEntityCheckEmailInvitesCommand(type),
        'Applies the silent email invites addressed to the verified email of '
        'the signed in user, then lists the pending ones (of entityId only '
        'when set); none while the email is not verified.',
        access: user,
        newQuery: FsCmsEntityCheckEmailInvitesApiQuery<T>.new,
        newResult: FsCmsEntityCheckEmailInvitesApiResult<T>.new,
      ),
      def(
        festenaoEntityAcceptEmailInviteCommand(type),
        'Accepts the pending email invite inviteId of the $type entityId '
        'addressed to the verified email of the signed in user: its access '
        'is merged into theirs.',
        access: user,
        newQuery: FsCmsEntityAcceptEmailInviteApiQuery<T>.new,
        newResult: FsCmsEntityAcceptEmailInviteApiResult<T>.new,
      ),
      def(
        festenaoEntityDiscardEmailInviteCommand(type),
        'Discards the pending email invite inviteId of the $type entityId '
        'addressed to the verified email of the signed in user: no access is '
        'granted.',
        access: user,
        newQuery: FsCmsEntityDiscardEmailInviteApiQuery<T>.new,
        newResult: FsCmsEntityDiscardEmailInviteApiResult<T>.new,
      ),
      def(
        festenaoEntityGetUserInfoCommand(type),
        'Answers the name, email and status of the account userId, to fill '
        'an access being edited: any user for an app admin, the users with '
        'an access to the $type entityId for an admin of it.',
        access: entity,
        readOnly: true,
        newQuery: FsCmsEntityGetUserInfoApiQuery<T>.new,
        newResult: FsCmsEntityGetUserInfoApiResult<T>.new,
      ),
      def(
        festenaoEntitySetUserAccessCommand(type),
        'Gives the user userId (or the account of email) the access of the '
        'query to the $type entityId right away, no read access removing it: '
        'an admin of it or an app admin, never for their own access.',
        access: entity,
        newQuery: FsCmsEntitySetUserAccessApiQuery<T>.new,
        newResult: FsCmsEntitySetUserAccessApiResult<T>.new,
      ),
      if (hasCreateLimit)
        def(
          festenaoEntityGetCreateLimitCommand(type),
          'Answers how many ${type}s the signed in user (or userId, for an '
          'app admin) may create and has created through the api, not '
          'deleted.',
          access: user,
          readOnly: true,
          newQuery: FsCmsEntityGetCreateLimitApiQuery<T>.new,
          newResult: FsCmsEntityGetCreateLimitApiResult<T>.new,
        ),
    ];
    // The compat commands of onCommandOrNull and the command each aliases.
    var prefix = _collectionIdPrefix;
    var aliases = <String, String>{
      '$prefix$festenaoCreateEntityCommand': festenaoEntityCreateCommand(type),
      '$prefix$festenaoDeleteEntityCommand': festenaoEntityDeleteCommand(type),
      '$prefix$festenaoPurgeEntityCommand': festenaoEntityPurgeCommand(type),
      '$prefix$festenaoJoinEntityCommand': festenaoEntityJoinCommand(type),
      '$prefix$festenaoLeaveEntityCommand': festenaoEntityLeaveCommand(type),
      '$prefix$festenaoCreateInviteCommand': festenaoEntityCreateInviteCommand(
        type,
      ),
      '${prefix}createEntityInvite': festenaoEntityCreateInviteCommand(type),
      '$prefix$festenaoAcceptInviteCommand': festenaoEntityAcceptInviteCommand(
        type,
      ),
      '${prefix}acceptEntityInvite': festenaoEntityAcceptInviteCommand(type),
      '$prefix$festenaoDeleteInviteCommand': festenaoEntityDeleteInviteCommand(
        type,
      ),
      '${prefix}deleteEntityInvite': festenaoEntityDeleteInviteCommand(type),
      '$prefix$festenaoSetEntityPublicCommand': festenaoEntitySetPublicCommand(
        type,
      ),
    };
    var byName = {for (var def in defs) def.name: def};
    return [
      ...defs,
      for (var MapEntry(key: alias, value: name) in aliases.entries)
        if (byName[name] case var target?)
          ApiCommandDef(
            name: alias,
            description: 'Compat alias of $name: ${target.description}',
            access: target.access,
            readOnly: target.readOnly,
            newQuery: target.newQuery,
            newResult: target.newResult,
            app: appId,
            aliasOf: name,
          ),
    ];
  }

  /// Handles the command if it's an entity command, otherwise returns null.
  @override
  Future<ApiResult?> onCommandOrNull(ApiRequest apiRequest) async {
    var command = apiRequest.command.v!;
    if (appId != null && (apiRequest.app.v ?? _serverAppId) != appId) {
      return null;
    }
    if (command == festenaoEntityCreateCommand(_entityType)) {
      return await onCreateCommand(apiRequest);
    } else if (command == festenaoEntityDeleteCommand(_entityType)) {
      return await onDeleteCommand(apiRequest);
    } else if (command == festenaoEntityPurgeCommand(_entityType)) {
      return await onPurgeCommand(apiRequest);
    } else if (command == festenaoEntityJoinCommand(_entityType)) {
      return await onJoinCommand(apiRequest);
    } else if (command == festenaoEntityLeaveCommand(_entityType)) {
      return await onLeaveCommand(apiRequest);
    } else if (command == festenaoEntityCreateInviteCommand(_entityType)) {
      return await onCreateInviteCommand(apiRequest);
    } else if (command == festenaoEntityAcceptInviteCommand(_entityType)) {
      return await onAcceptInviteCommand(apiRequest);
    } else if (command == festenaoEntityDeleteInviteCommand(_entityType)) {
      return await onDeleteInviteCommand(apiRequest);
    } else if (command == festenaoEntitySetPublicCommand(_entityType)) {
      return await onSetPublicCommand(apiRequest);
    } else if (command == festenaoEntityCreateEmailInviteCommand(_entityType)) {
      return await onCreateEmailInviteCommand(apiRequest);
    } else if (command == festenaoEntityListEmailInvitesCommand(_entityType)) {
      return await onListEmailInvitesCommand(apiRequest);
    } else if (command == festenaoEntityDeleteEmailInviteCommand(_entityType)) {
      return await onDeleteEmailInviteCommand(apiRequest);
    } else if (command == festenaoEntityCheckEmailInvitesCommand(_entityType)) {
      return await onCheckEmailInvitesCommand(apiRequest);
    } else if (command == festenaoEntityAcceptEmailInviteCommand(_entityType)) {
      return await onAcceptEmailInviteCommand(apiRequest);
    } else if (command ==
        festenaoEntityDiscardEmailInviteCommand(_entityType)) {
      return await onDiscardEmailInviteCommand(apiRequest);
    } else if (command == festenaoEntityGetUserInfoCommand(_entityType)) {
      return await onGetUserInfoCommand(apiRequest);
    } else if (command == festenaoEntitySetUserAccessCommand(_entityType)) {
      return await onSetUserAccessCommand(apiRequest);
    } else if (options.createLimit != null &&
        command == festenaoEntityGetCreateLimitCommand(_entityType)) {
      return await onGetCreateLimitCommand(apiRequest);
    }

    // compat
    if (command.startsWith(_collectionIdPrefix)) {
      var subCommand = command.substring(_collectionIdPrefix.length);
      switch (subCommand) {
        case festenaoCreateEntityCommand:
          return await onCreateCommand(apiRequest);
        case festenaoDeleteEntityCommand:
          return await onDeleteCommand(apiRequest);
        case festenaoPurgeEntityCommand:
          return await onPurgeCommand(apiRequest);
        case festenaoJoinEntityCommand:
          return await onJoinCommand(apiRequest);
        case festenaoLeaveEntityCommand:
          return await onLeaveCommand(apiRequest);
        case festenaoCreateInviteCommand:
        case 'createEntityInvite':
          return await onCreateInviteCommand(apiRequest);
        case festenaoAcceptInviteCommand:
        case 'acceptEntityInvite':
          return await onAcceptInviteCommand(apiRequest);
        case festenaoDeleteInviteCommand:
        case 'deleteEntityInvite':
          return await onDeleteInviteCommand(apiRequest);
        case festenaoSetEntityPublicCommand:
          return await onSetPublicCommand(apiRequest);
        default:
      }
    }
    return null;
  }

  /// Handles the create entity command, any signed in user; an override
  /// checking more declares it in [createAccess]. An `entityId` given that
  /// an entity already has is refused (`already-exists`), nothing counted,
  /// unless that entity is the one of this very request, sent again because
  /// its answer was lost ([_isCreateRetry]): it is answered then.
  Future<FsCmsEntityCreateApiResult> onCreateCommand(
    ApiRequest apiRequest,
  ) async {
    {
      var query = apiRequest.query<FsCmsEntityCreateApiQuery<T>>()
        ..fromMap(apiRequest.data.v!);
      var userId = _requireUserId(apiRequest);
      await _requireVerifiedEmailIfRequired(userId);
      if (options.createRightRequired) {
        await _requireCreateRight(userId);
      }
      var entityId = _optionalId(query.entityId);
      //var entity = entityAccess.fsEntityRef(entityId).cv()..fsDataFromJsonMap(firestore, query.data.v!);
      var model = documentDataMapFromJsonMap(firestore, asModel(query.data.v!));
      var entity = model.cv<T>();
      if (entityId != null) {
        var created = await _createdByFormerTry(entityId, userId, entity);
        if (created != null) {
          return created;
        }
        await _requireAppNotManaged(entityId, userId);
      }
      var createLimit = options.createLimit;
      if (createLimit != null) {
        var limit = await getCreateLimit(userId, createLimit: createLimit());
        if (!limit.canCreate) {
          throw (ApiError()
                ..code.v = HttpsErrorCode.resourceExhausted
                ..message.v = 'Create limit reached (${limit.createLimit.v})'
                ..noRetry.v = true)
              .exception();
        }
        // Created alive, counted.
        entity
          ..deleted.v = null
          ..deletedTimestamp.v = null;
      }
      try {
        entityId = await entityAccess.createEntity(
          userId: userId,
          entity: entity,
          entityId: entityId,
          // ignore: deprecated_member_use_from_same_package
          customIdGenerator: options.customIdGenerator,
          account: await _accountOf(userId),
        );
      } on StateError catch (_) {
        // Created meanwhile (the transaction checks it again).
        if (entityId != null) {
          var created = await _createdByFormerTry(entityId, userId, entity);
          if (created != null) {
            return created;
          }
        }
        rethrow;
      }
      await _setCreator(entityId, userId);
      return _createResult(entityId, entity);
    }
  }

  /// Refuses [userId] creating the app [entityId] (when the entities are the
  /// apps) that others manage already: an app has admins long before its
  /// document exists, creating it would make [userId] one of them.
  Future<void> _requireAppNotManaged(String entityId, String userId) async {
    if (_entitiesAreApps &&
        !await _isEntityAdmin(entityId, userId) &&
        await entityAccess.entityHasUserAccess(entityId)) {
      throw (ApiError()
            ..code.v = HttpsErrorCode.permissionDenied
            ..message.v = 'Not an admin of this app'
            ..noRetry.v = true)
          .exception();
    }
  }

  /// Records who created [entityId], with a create limit.
  Future<void> _setCreator(String entityId, String userId) async {
    if (options.createLimit != null) {
      await _creatorRef(entityId).set(
        firestore,
        FsFestenaoEntityCreator()
          ..userId.v = userId
          ..created.v = Timestamp.now(),
      );
    }
  }

  FsCmsEntityCreateApiResult _createResult(String entityId, T entity) =>
      FsCmsEntityCreateApiResult()
        ..entityId.setValue(entityId)
        ..entity.v = entity.fsDataToJsonMap()
        ..path.v = entityAccess.fsEntityRef(entityId).path;

  /// Null when no entity has the id [entityId]; the answer of the create
  /// when the one having it was created by the same request of [userId] sent
  /// before ([_isCreateRetry]); refused (`already-exists`) otherwise, deleted
  /// or not.
  Future<FsCmsEntityCreateApiResult?> _createdByFormerTry(
    String entityId,
    String userId,
    T entity,
  ) async {
    var existing = await entityAccess.fsEntityRef(entityId).get(firestore);
    if (!existing.exists) {
      return null;
    }
    if (!await _isCreateRetry(existing, userId, entity)) {
      _entityIdTaken(entityId);
    }
    // Maybe interrupted before its creator was recorded.
    if (options.createLimit != null &&
        !(await _creatorRef(entityId).get(firestore)).exists) {
      await _setCreator(entityId, userId);
    }
    return _createResult(entityId, existing);
  }

  /// True when [existing] is what the creation of [entity] by [userId] made a
  /// moment ago: alive, created in the last minutes ([_createRetryDelay]),
  /// [userId] its admin, holding all the data of [entity] unchanged.
  Future<bool> _isCreateRetry(T existing, String userId, T entity) async {
    var created = existing.created.v;
    if (created == null ||
        existing.deleted.v == true ||
        Timestamp.now().difference(created) > _createRetryDelay) {
      return false;
    }
    var existingData = existing.fsDataToJsonMap();
    var data = entity.fsDataToJsonMap()
      // Set by the server when missing, maybe rounded once stored.
      ..remove(existing.created.name);
    if (!data.entries.every(
      (entry) => cvValuesAreEqual(existingData[entry.key], entry.value),
    )) {
      return false;
    }
    return await _isEntityAdmin(existing.id, userId);
  }

  Never _entityIdTaken(String entityId) {
    throw (ApiError()
          ..code.v = HttpsErrorCode.alreadyExists
          ..message.v = 'Entity $entityId already exists'
          ..noRetry.v = true)
        .exception();
  }

  CvDocumentReference<FsFestenaoEntityCreator> _creatorRef(String entityId) =>
      festenaoEntityCreatorCollection(
        _requireAppId(),
        _entityType,
      ).doc(entityId);

  String _requireAppId() =>
      _appId ?? (throw StateError('A create limit needs an app id'));

  /// How many entities [userId] may create (the one an app admin set them,
  /// [createLimit] otherwise, none for an app admin or when both are null)
  /// and created through the api, not deleted.
  Future<FsCmsEntityGetCreateLimitApiResult<T>> getCreateLimit(
    String userId, {
    required int? createLimit,
  }) async {
    var appId = _requireAppId();
    var appAdmin = await _isAppAdmin(userId);
    var plan = await festenaoUserPlanCollection(
      appId,
    ).doc(userId).get(firestore);
    var userLimit = plan.createLimitOf(_entityType);
    var creators = await festenaoEntityCreatorCollection(
      appId,
      _entityType,
    ).query().where('userId', isEqualTo: userId).get(firestore);
    var count = 0;
    for (var creator in creators) {
      var entity = await entityAccess.fsEntityRef(creator.id).get(firestore);
      if (entity.exists && entity.deleted.v != true) {
        count++;
      }
    }
    return FsCmsEntityGetCreateLimitApiResult<T>()
      ..userId.v = userId
      ..appAdmin.v = appAdmin
      ..userCreateLimit.v = userLimit
      ..createLimit.v = appAdmin ? null : (userLimit ?? createLimit)
      ..createCount.v = count;
  }

  /// Handles [festenaoEntityGetCreateLimitCommand] (with a create limit):
  /// the signed in user's, or anyone's for an app admin.
  Future<FsCmsEntityGetCreateLimitApiResult<T>> onGetCreateLimitCommand(
    ApiRequest apiRequest,
  ) async {
    var callerId = _requireUserId(apiRequest);
    var query = apiRequest.query<FsCmsEntityGetCreateLimitApiQuery<T>>();
    var userId = query.userId.v ?? callerId;
    if (userId != callerId && !await _isAppAdmin(callerId)) {
      throw (ApiError()
            ..code.v = HttpsErrorCode.permissionDenied
            ..message.v = 'Not an app admin'
            ..noRetry.v = true)
          .exception();
    }
    return await getCreateLimit(
      userId,
      createLimit: options.createLimit?.call(),
    );
  }

  /// Handles the delete entity command (entity admin or app admin): marks
  /// the entity as deleted.
  Future<FsCmsEntityDeleteApiResult> onDeleteCommand(
    ApiRequest apiRequest,
  ) async {
    {
      var query = apiRequest.query<FsCmsEntityDeleteApiQuery<T>>()
        ..fromMap(apiRequest.data.v!);
      var userId = _requireUserId(apiRequest);
      var entityId = _requireId(query.entityId);
      var isAppAdmin = await _requireEntityOrAppAdmin(entityId, userId);
      if (isAppAdmin) {
        await entityAccess.adminDeleteEntity(entityId);
      } else {
        await entityAccess.deleteEntity(entityId, userId: userId);
      }

      var result = FsCmsEntityDeleteApiResult()..entityId.setValue(entityId);
      return result;
    }
  }

  /// Handles the purge entity command (entity admin or app admin): removes
  /// a deleted entity for good.
  Future<FsCmsEntityPurgeApiResult> onPurgeCommand(
    ApiRequest apiRequest,
  ) async {
    {
      var query = apiRequest.query<FsCmsEntityPurgeApiQuery<T>>()
        ..fromMap(apiRequest.data.v!);
      var userId = _requireUserId(apiRequest);
      var entityId = _requireId(query.entityId);
      await _requireEntityOrAppAdmin(entityId, userId);
      var app = this.app, appId = _appId;
      await entityAccess.purgeEntity(
        entityId,
        userId: userId,
        beforePurge: (entityId) async {
          if (appId != null && app is FestenaoEntityPurgeHandler) {
            await (app as FestenaoEntityPurgeHandler).onEntityPurge(
              app: appId,
              entityType: _entityType,
              entityId: entityId,
            );
          }
        },
      );

      var result = FsCmsEntityPurgeApiResult()..entityId.setValue(entityId);
      return result;
    }
  }

  /// Handles the join entity command: sets the caller's own access to the
  /// entity.
  ///
  /// Joining never grants more than the caller already has: it is allowed
  /// to an app admin (any access, as when joining from the admin app; an app
  /// itself with the roles it may give only), to a member of the entity
  /// within its current access, or when the app accepts it
  /// ([FestenaoEntityHandlerOptions.joinCheck]); `permission-denied`
  /// otherwise. Anyone else is given access through an invite.
  Future<FsCmsEntityJoinApiResult> onJoinCommand(ApiRequest apiRequest) async {
    {
      var query = apiRequest.query<FsCmsEntityJoinApiQuery<T>>()
        ..fromMap(apiRequest.data.v!);
      var userId = _requireUserId(apiRequest);
      await _requireVerifiedEmailIfRequired(userId);
      var entityId = _requireId(query.entityId);
      var access = query.access.v;
      if (access == null) {
        throw (ApiError()
              ..code.v = HttpsErrorCode.invalidArgument
              ..message.v = 'Missing access'
              ..noRetry.v = true)
            .exception();
      }
      var model = documentDataMapFromJsonMap(firestore, asModel(access));
      var userAccess = model.cv<TkCmsFsUserAccess>()..fixAccess();
      await _requireJoinAllowed(entityId, userId, userAccess);
      await entityAccess.joinEntity(
        entityId: entityId,
        userId: userId,
        userAccess: userAccess,
        account: await _accountOf(userId),
      );

      var result = FsCmsEntityJoinApiResult()..entityId.setValue(entityId);
      return result;
    }
  }

  /// Handles the leave entity command.
  Future<FsCmsEntityLeaveApiResult> onLeaveCommand(
    ApiRequest apiRequest,
  ) async {
    {
      var query = apiRequest.query<FsCmsEntityLeaveApiQuery<T>>()
        ..fromMap(apiRequest.data.v!);
      var userId = _requireUserId(apiRequest);
      var entityId = _requireId(query.entityId);
      await entityAccess.leaveEntity(entityId, userId: userId);

      var result = FsCmsEntityLeaveApiResult()..entityId.setValue(entityId);
      return result;
    }
  }

  /// Handles the create invite command.
  Future<FsCmsEntityCreateInviteApiResult<T>> onCreateInviteCommand(
    ApiRequest apiRequest,
  ) async {
    var query = apiRequest.query<FsCmsEntityCreateInviteApiQuery<T>>()
      ..fromMap(apiRequest.data.v!);
    var userId = _requireUserId(apiRequest);
    var entityId = _requireId(query.entityId);
    var email = tkCmsNormalizeInviteEmail(query.email.v);
    var userAccess = TkCmsCvUserAccess()..copyAccessFrom(query);
    await _requireInviteRolesGrantable(entityId, userId, userAccess);
    var fsEntity = await entityAccess.fsEntityCollectionRef
        .doc(entityId)
        .get(firestore);
    userAccess.fixAccess();
    var id = await entityAccess.createInviteEntity(
      userId: userId,
      entityId: entityId,
      userAccess: userAccess,
      entity: fsEntity,
      email: email,
    );
    return FsCmsEntityCreateInviteApiResult<T>()
      ..inviteId.v = id
      ..email.setValue(email);
  }

  /// Handles the accept invite command.
  Future<FsCmsEntityAcceptInviteApiResult<T>> onAcceptInviteCommand(
    ApiRequest apiRequest,
  ) async {
    var query = apiRequest.query<FsCmsEntityAcceptInviteApiQuery<T>>()
      ..fromMap(apiRequest.data.v!);
    var userId = _requireUserId(apiRequest);
    var entityId = _requireId(query.entityId);
    var inviteId = _requireId(query.inviteId);
    // An invite reserved to an email is accepted by the user who owns that
    // email: its account email, verified (anyone can open an account with
    // another's email); the email the client sends is never trusted.
    var invite = await entityAccess
        .fsInviteEntityRef(inviteId, entityId)
        .get(firestore);
    String? email;
    if (invite.exists && tkCmsNormalizeInviteEmail(invite.email.v) != null) {
      email = await _requireVerifiedEmail(userId);
    } else {
      await _requireVerifiedEmailIfRequired(userId);
    }
    await entityAccess.acceptInviteEntity(
      userId: userId,
      inviteId: inviteId,
      entityId: entityId,
      email: email,
      account: await _accountOf(userId),
    );
    return FsCmsEntityAcceptInviteApiResult<T>()
      ..inviteId.v = inviteId
      ..email.setValue(email);
  }

  /// Handles the delete invite command (entity admin or app admin).
  Future<FsCmsEntityDeleteInviteApiResult<T>> onDeleteInviteCommand(
    ApiRequest apiRequest,
  ) async {
    var query = apiRequest.query<FsCmsEntityDeleteInviteApiQuery<T>>()
      ..fromMap(apiRequest.data.v!);
    var userId = _requireUserId(apiRequest);
    var entityId = _requireId(query.entityId);
    var inviteId = _requireId(query.inviteId);
    await _requireEntityOrAppAdmin(entityId, userId);
    // The invite id is global: only the one of this entity is deleted.
    var inviteIdDoc = await entityAccess.fsInviteIdRef(inviteId).get(firestore);
    if (inviteIdDoc.exists && inviteIdDoc.entityId.v != entityId) {
      throw (ApiError()
            ..code.v = HttpsErrorCode.notFound
            ..message.v = 'Invite $inviteId not found'
            ..noRetry.v = true)
          .exception();
    }
    await entityAccess.deleteInviteEntity(
      inviteId: inviteId,
      entityId: entityId,
    );
    return FsCmsEntityDeleteInviteApiResult<T>()..inviteId.v = inviteId;
  }

  /// Handles the set public command: makes the entity readable by anyone
  /// (its `public_access/public` flag, see
  /// [TkCmsFirestoreDatabaseServiceEntityAccess.setEntityPublic]) or private
  /// again.
  ///
  /// Only an admin of the entity may do it, and the app may add a condition
  /// of its own ([FestenaoEntityHandlerOptions.setPublicCheck]); both refuse
  /// with `permission-denied`. Opening an entity to signed out visitors is
  /// never something a client can do on its own: no rule lets it write the
  /// flag.
  Future<FsCmsEntitySetPublicApiResult<T>> onSetPublicCommand(
    ApiRequest apiRequest,
  ) async {
    var query = apiRequest.query<FsCmsEntitySetPublicApiQuery<T>>()
      ..fromMap(apiRequest.data.v!);
    var userId = apiRequest.userId.v;
    if (userId == null) {
      throw (ApiError()
            ..code.v = HttpsErrorCode.unauthenticated
            ..message.v = 'User not authenticated'
            ..noRetry.v = true)
          .exception();
    }
    var entityId = _requireId(query.entityId);
    var public = query.public.v ?? false;
    var userAccess = await entityAccess
        .fsEntityUserAccessRef(entityId, userId)
        .get(firestore);
    if (!userAccess.exists || userAccess.admin.v != true) {
      throw (ApiError()
            ..code.v = HttpsErrorCode.permissionDenied
            ..message.v = 'Not an admin of this entity'
            ..noRetry.v = true)
          .exception();
    }
    var check = options.setPublicCheck;
    if (check != null && !await check(userId: userId, entityId: entityId)) {
      throw (ApiError()
            ..code.v = HttpsErrorCode.permissionDenied
            ..message.v = 'Not allowed to make this entity public'
            ..noRetry.v = true)
          .exception();
    }
    await entityAccess.setEntityPublic(entityId, public: public);
    return FsCmsEntitySetPublicApiResult<T>()
      ..entityId.setValue(entityId)
      ..public.v = public;
  }

  // Email invites (addressed, `TkCmsFsEmailInvite`): admin only data, every
  // access goes through the commands below (festenao `doc/invite_by_email.md`).

  /// The app entity access, for the global app admin check.
  late final _appEntityAccess =
      TkCmsFirestoreDatabaseServiceEntityAccess<TkCmsFsApp>(
        entityCollectionInfo: tkCmsFsAppCollectionInfo,
        firestore: firestore,
      );

  /// The user id of the caller, set by the callable transport only.
  String _requireUserId(ApiRequest apiRequest) {
    var userId = apiRequest.userId.v;
    if (userId == null) {
      throw (ApiError()
            ..code.v = HttpsErrorCode.unauthenticated
            ..message.v = 'User not authenticated'
            ..noRetry.v = true)
          .exception();
    }
    return userId;
  }

  /// A required id of the query, `invalid-argument` when missing or not a
  /// valid document id (see [_checkId]).
  String _requireId(CvField<String> field) {
    var value = field.v;
    if (value == null || value.isEmpty) {
      throw (ApiError()
            ..code.v = HttpsErrorCode.invalidArgument
            ..message.v = 'Missing ${field.name}'
            ..noRetry.v = true)
          .exception();
    }
    return _checkId(field);
  }

  /// An optional id of the query, null when not set, `invalid-argument` when
  /// not a valid document id (see [_checkId]).
  String? _optionalId(CvField<String> field) =>
      field.v == null ? null : _checkId(field);

  /// The id of [field], `invalid-argument` unless it is a valid document id
  /// ([tkCmsIsValidDocumentId]): a client id is never a path, `a/b` or `/a/b`
  /// would name another document than the one of the entity.
  String _checkId(CvField<String> field) {
    var value = field.v!;
    if (!tkCmsIsValidDocumentId(value)) {
      throw (ApiError()
            ..code.v = HttpsErrorCode.invalidArgument
            ..message.v = 'Invalid ${field.name}'
            ..noRetry.v = true)
          .exception();
    }
    return value;
  }

  /// The auth record of a user, for its email and whether it is verified.
  Future<UserRecord> _requireUser(String userId) async {
    var auth = app.firebaseContext.authOrNull;
    if (auth == null) {
      throw (ApiError()
            ..code.v = apiErrorCodeInternal
            ..message.v = 'No auth service'
            ..noRetry.v = true)
          .exception();
    }
    var user = await auth.getUser(userId);
    if (user == null) {
      throw (ApiError()
            ..code.v = HttpsErrorCode.notFound
            ..message.v = 'User $userId not found'
            ..noRetry.v = true)
          .exception();
    }
    return user;
  }

  /// The account of [userId], which joins an entity, to store in its access
  /// ([FestenaoEntityHandlerOptions.accountStoredSince]).
  Future<TkCmsUserAccount?> _accountOf(String userId) =>
      festenaoUserAccountOrNull(app, userId);

  /// The normalized verified email of the caller: an email invite is only
  /// accepted or discarded by the user that owns the address.
  Future<String> _requireVerifiedEmail(String userId) async {
    var user = await _requireUser(userId);
    var email = tkCmsNormalizeInviteEmail(user.email);
    if (email == null || !user.emailVerified) {
      throw (ApiError()
            ..code.v = HttpsErrorCode.failedPrecondition
            ..message.v = festenaoVerifiedEmailRequiredMessage
            ..noRetry.v = true)
          .exception();
    }
    return email;
  }

  /// [_requireVerifiedEmail] when the options require a verified email
  /// ([FestenaoEntityHandlerOptions.requireVerifiedEmail]).
  Future<void> _requireVerifiedEmailIfRequired(String userId) async {
    if (options.requireVerifiedEmail) {
      await _requireVerifiedEmail(userId);
    }
  }

  /// True when [userId] is an admin of the entity.
  Future<bool> _isEntityAdmin(String entityId, String userId) async {
    var access = await entityAccess
        .fsEntityUserAccessRef(entityId, userId)
        .get(firestore);
    return access.exists && access.isAdmin;
  }

  /// The app id of the server, whose app entity holds the global admins;
  /// null for a server without one (then only entity admins exist).
  String? get _appId => appId ?? _serverAppId;

  String? get _serverAppId {
    var app = this.app;
    return app is TkAppCmsServerAppBase ? app.appFlavorContext.app : null;
  }

  /// True when [userId] is an admin of the app entity of this server
  /// (`access/app/entity_id/<appId>/user_access/<userId>`, admins are per
  /// flavor).
  Future<bool> _isAppAdmin(String userId) async {
    var appId = _appId;
    if (appId == null) {
      return false;
    }
    var access = await _appEntityAccess
        .fsEntityUserAccessRef(appId, userId)
        .get(firestore);
    return access.exists && access.isAdmin;
  }

  /// True when the entities are the apps themselves.
  bool get _entitiesAreApps =>
      entityAccess.entityCollectionInfo.id == tkCmsFsAppCollectionInfo.id;

  /// True when an app admin manages [entityId]: any entity of the app but
  /// another app, whose own admins only do (Alex, 2026-12-22).
  bool _isAppAdminScope(String entityId) =>
      !_entitiesAreApps || entityId == _appId;

  /// True when [userId] manages [entityId] as an app admin
  /// ([_isAppAdminScope]).
  Future<bool> _isAppAdminOf(String entityId, String userId) async =>
      _isAppAdminScope(entityId) && await _isAppAdmin(userId);

  /// [userId] holds the create right of the app ([festenaoCreateRole]): an
  /// app admin or a holder of the role, `permission-denied`
  /// [festenaoCreateRightRequiredMessage] otherwise.
  Future<void> _requireCreateRight(String userId) async {
    var appId = _appId ?? (throw StateError('A create right needs an app id'));
    var access = await _appEntityAccess
        .fsEntityUserAccessRef(appId, userId)
        .get(firestore);
    if (!(access.exists && access.canCreateEntities)) {
      throw (ApiError()
            ..code.v = HttpsErrorCode.permissionDenied
            ..message.v = festenaoCreateRightRequiredMessage
            ..noRetry.v = true)
          .exception();
    }
  }

  /// True when [userId] is a super admin of the app entity of this server
  /// (the admin flag and the `super_admin` role).
  Future<bool> _isAppSuperAdmin(String userId) async {
    var appId = _appId;
    if (appId == null) {
      return false;
    }
    var access = await _appEntityAccess
        .fsEntityUserAccessRef(appId, userId)
        .get(firestore);
    return access.exists && access.isAdmin && access.hasSuperAdminRole;
  }

  /// [userId] may grant every privileged role
  /// ([festenaoPrivilegedAccessRoles]) of [userAccess] on [entityId] (the
  /// ones [current] does not hold already): an app super admin any (but on
  /// another app), anyone else only the ones it holds on the entity (an
  /// admin of the app entity is not made a super admin by a plain admin);
  /// `permission-denied` otherwise. The other roles (an app role: volunteer,
  /// slug) are given by any admin of the entity.
  Future<void> _requireRolesGrantable(
    String entityId,
    String userId,
    TkCmsCvUserAccessCommon userAccess, {
    TkCmsCvUserAccessCommon? current,
  }) async {
    var roles = userAccess.roles
        .where(
          (role) =>
              festenaoPrivilegedAccessRoles.contains(role) &&
              !(current?.hasRole(role) ?? false),
        )
        .toList();
    if (roles.isEmpty ||
        (_isAppAdminScope(entityId) && await _isAppSuperAdmin(userId))) {
      return;
    }
    var callerAccess = await entityAccess
        .fsEntityUserAccessRef(entityId, userId)
        .get(firestore);
    for (var role in roles) {
      if (!callerAccess.hasRole(role)) {
        throw (ApiError()
              ..code.v = HttpsErrorCode.permissionDenied
              ..message.v = 'Not allowed to grant the role $role'
              ..noRetry.v = true)
            .exception();
      }
    }
  }

  /// [userId] may send a link invite with the roles of [userAccess], which
  /// anyone accepts, its sender too: any member sends one, with the roles it
  /// holds only; an admin of the entity or an app admin with any
  /// ([_requireRolesGrantable] for the privileged ones); `permission-denied`
  /// otherwise.
  Future<void> _requireInviteRolesGrantable(
    String entityId,
    String userId,
    TkCmsCvUserAccessCommon userAccess,
  ) async {
    var roles = userAccess.roles.where((role) => role.isNotEmpty).toList();
    if (roles.isEmpty) {
      return;
    }
    await _requireRolesGrantable(entityId, userId, userAccess);
    var callerAccess = await entityAccess
        .fsEntityUserAccessRef(entityId, userId)
        .get(firestore);
    if (roles.every(callerAccess.hasRole)) {
      return;
    }
    await _requireEntityOrAppAdmin(entityId, userId);
  }

  /// Only an admin of the entity or an app admin manages it (delete, purge,
  /// invites, email invites); `permission-denied` otherwise. Returns true for
  /// an app admin that is not an admin of the entity (the access escalation
  /// check does not apply to them). When the entities are the apps, the
  /// admins of an app manage that one only.
  Future<bool> _requireEntityOrAppAdmin(String entityId, String userId) async {
    if (await _isEntityAdmin(entityId, userId)) {
      return false;
    }
    if (await _isAppAdminOf(entityId, userId)) {
      return true;
    }
    throw (ApiError()
          ..code.v = HttpsErrorCode.permissionDenied
          ..message.v = 'Not an admin of this entity'
          ..noRetry.v = true)
        .exception();
  }

  /// Requires [userId] to have on [entityId] at least read access, write
  /// access with [write], admin access with [admin], or to be an app admin;
  /// `permission-denied` otherwise.
  ///
  /// For the handlers of the data of an entity (the commands of a module on a
  /// project), checking its access rows as the security rules do.
  Future<void> requireUserAccess({
    required String entityId,
    required String userId,
    bool write = false,
    bool admin = false,
  }) async {
    var access = await entityAccess
        .fsEntityUserAccessRef(entityId, userId)
        .get(firestore);
    if (access.exists) {
      access.fixAccess();
      var granted = admin
          ? access.isAdmin
          : (write ? access.isWrite : access.isRead);
      if (granted) {
        return;
      }
    }
    if (await _isAppAdminOf(entityId, userId)) {
      return;
    }
    throw (ApiError()
          ..code.v = HttpsErrorCode.permissionDenied
          ..message.v = 'No access to this entity'
          ..noRetry.v = true)
        .exception();
  }

  /// True when [access] has every right of [wanted]: read, write, admin and
  /// each role (no escalation).
  static bool _accessCovers(
    TkCmsCvUserAccessCommon access,
    TkCmsCvUserAccessCommon wanted,
  ) {
    if ((wanted.isRead && !access.isRead) ||
        (wanted.isWrite && !access.isWrite) ||
        (wanted.isAdmin && !access.isAdmin)) {
      return false;
    }
    return wanted.roles.every(access.roles.contains);
  }

  /// [userId] may join the entity with [userAccess]: an app admin (its own
  /// app with the roles it may give only, [_requireRolesGrantable]: it does
  /// not make itself a super admin), a member within its current access,
  /// or a user the app accepts ([FestenaoEntityHandlerOptions.joinCheck]);
  /// `permission-denied` otherwise.
  Future<void> _requireJoinAllowed(
    String entityId,
    String userId,
    TkCmsFsUserAccess userAccess,
  ) async {
    var current = await entityAccess
        .fsEntityUserAccessRef(entityId, userId)
        .get(firestore);
    if (current.exists && _accessCovers(current..fixAccess(), userAccess)) {
      return;
    }
    if (await _isAppAdminOf(entityId, userId)) {
      if (_entitiesAreApps) {
        await _requireRolesGrantable(entityId, userId, userAccess);
      }
      return;
    }
    var check = options.joinCheck;
    if (check != null &&
        await check(
          userId: userId,
          entityId: entityId,
          userAccess: userAccess,
        )) {
      return;
    }
    throw (ApiError()
          ..code.v = HttpsErrorCode.permissionDenied
          ..message.v = 'Not allowed to join this entity with this access'
          ..noRetry.v = true)
        .exception();
  }

  /// Check that the email invite [inviteId] exists and belongs to [entityId]
  /// (the invitee commands name both); `not-found` otherwise.
  Future<void> _checkEntityEmailInvite(String entityId, String inviteId) async {
    var invite = await entityAccess.fsEmailInviteRef(inviteId).get(firestore);
    if (!invite.exists || invite.entityId.v != entityId) {
      throw (ApiError()
            ..code.v = HttpsErrorCode.notFound
            ..message.v = 'Email invite $inviteId not found'
            ..noRetry.v = true)
          .exception();
    }
  }

  /// Checks that [userId] may send silent invites, which put someone in an
  /// entity without asking them: an app admin only (of the app of the server,
  /// of the app [entityId] when the entities are the apps), not an admin
  /// of the entity (Alex, 2026-12-22; users allowed by an app admin may come
  /// later, with a role of the app access, as `festenaoCreateRole`).
  Future<void> _requireSilentInviteRight(String entityId, String userId) async {
    var isAppAdmin =
        await _isAppAdminOf(entityId, userId) ||
        (_entitiesAreApps && await _isEntityAdmin(entityId, userId));
    if (!isAppAdmin) {
      throw (ApiError()
            ..code.v = HttpsErrorCode.permissionDenied
            ..message.v = 'A silent invite needs an app admin'
            ..noRetry.v = true)
          .exception();
    }
  }

  /// Handles the create email invite command (entity admin or app admin):
  /// an invite only the user with this verified email can accept, see
  /// [TkCmsFirestoreDatabaseServiceEntityAccess.createEmailInviteEntity]. A
  /// silent one (app admin only, [_requireSilentInviteRight]) sends no mail,
  /// [onCheckEmailInvitesCommand] applies it.
  Future<FsCmsEntityCreateEmailInviteApiResult<T>> onCreateEmailInviteCommand(
    ApiRequest apiRequest,
  ) async {
    var query = apiRequest.query<FsCmsEntityCreateEmailInviteApiQuery<T>>()
      ..fromMap(apiRequest.data.v!);
    var userId = _requireUserId(apiRequest);
    var entityId = _requireId(query.entityId);
    var email = tkCmsNormalizeInviteEmail(query.email.v);
    if (email == null) {
      throw (ApiError()
            ..code.v = HttpsErrorCode.invalidArgument
            ..message.v = 'Missing email'
            ..noRetry.v = true)
          .exception();
    }
    var isAppAdmin = await _requireEntityOrAppAdmin(entityId, userId);
    var silent = query.silent.v ?? false;
    if (silent) {
      await _requireSilentInviteRight(entityId, userId);
    }
    var userAccess = TkCmsCvUserAccess()..copyAccessFrom(query);
    await _requireRolesGrantable(entityId, userId, userAccess);
    var inviteId = await entityAccess.createEmailInviteEntity(
      userId: userId,
      entityId: entityId,
      email: email,
      userAccess: userAccess,
      skipAccessCheck: isAppAdmin,
      silent: silent,
    );
    var mailSent = false;
    var mailer = options.emailInviteMailer;
    if (!silent && mailer != null && mailer.enabled) {
      mailSent = await _sendEmailInviteMail(
        mailer,
        userId: userId,
        inviteId: inviteId,
      );
    }
    return FsCmsEntityCreateEmailInviteApiResult<T>()
      ..inviteId.v = inviteId
      ..email.v = email
      ..mailSent.v = mailSent
      ..silent.setValue(silent ? true : null);
  }

  /// Sends the mail of the created invite [inviteId], true when it went.
  ///
  /// A failure is logged, not an error of the command: the invite exists,
  /// the invitee finds it in the app, the inviter is told the mail did not go
  /// (`mailSent`).
  Future<bool> _sendEmailInviteMail(
    FestenaoEmailInviteMailer mailer, {
    required String userId,
    required String inviteId,
  }) async {
    try {
      var invite = await entityAccess.fsEmailInviteRef(inviteId).get(firestore);
      var inviter = await app.firebaseContext.authOrNull?.getUser(userId);
      var inviterName = inviter?.displayName;
      if (inviterName == null || inviterName.trim().isEmpty) {
        inviterName = inviter?.email;
      }
      await mailer.sendEmailInvite(
        FestenaoEmailInviteMail(
          invite: invite.toCvEmailInvite(),
          inviterName: inviterName,
        ),
      );
      return true;
    } catch (e) {
      // The function logs: the invite is there, the mail is not.
      // ignore: avoid_print
      print('email invite $inviteId mail error: $e');
      return false;
    }
  }

  /// Handles the get user info command: the account information (name,
  /// email) of a user, to fill an access being edited.
  ///
  /// An app admin reads any user. An admin of the entity reads itself and,
  /// of the users that have an access to it, the name and the email stored
  /// in that access: it gives an access to any user id, without asking them,
  /// which must not tell who they are. They are stored when the user joins
  /// (it creates the entity, accepts an invite...) or by an app admin
  /// ([FestenaoEntityHandlerOptions.accountStoredSince] for the accesses
  /// created before they were). Anyone else gets `permission-denied`; an
  /// unknown user `not-found`.
  Future<FsCmsEntityGetUserInfoApiResult<T>> onGetUserInfoCommand(
    ApiRequest apiRequest,
  ) async {
    var query = apiRequest.query<FsCmsEntityGetUserInfoApiQuery<T>>()
      ..fromMap(apiRequest.data.v!);
    var callerUserId = _requireUserId(apiRequest);
    var entityId = _requireId(query.entityId);
    var userId = _requireId(query.userId);
    var access = await _editedUserAccessRef(entityId, userId).get(firestore);
    var hasAccess = access.exists;
    if (!await _isAppAdminOf(entityId, callerUserId)) {
      if (!hasAccess || !await _isEntityAdmin(entityId, callerUserId)) {
        throw (ApiError()
              ..code.v = HttpsErrorCode.permissionDenied
              ..message.v = 'Not allowed to read this user'
              ..noRetry.v = true)
            .exception();
      }
      if (userId != callerUserId &&
          !await _isAccessFromBeforeAccounts(entityId, userId)) {
        return FsCmsEntityGetUserInfoApiResult<T>()
          ..userId.v = userId
          ..name.setValue(access.name.v)
          ..email.setValue(access.email.v)
          ..hasAccess.v = hasAccess;
      }
    }
    var user = await _requireUser(userId);
    return FsCmsEntityGetUserInfoApiResult<T>()
      ..userId.v = userId
      ..name.setValue(user.displayName)
      ..email.setValue(user.email)
      ..emailVerified.v = user.emailVerified
      ..disabled.v = user.disabled
      ..hasAccess.v = hasAccess;
  }

  /// The access of [userId] with the name and the email it holds.
  CvDocumentReference<TkCmsEditedFsUserAccess> _editedUserAccessRef(
    String entityId,
    String userId,
  ) => entityAccess
      .fsEntityUserAccessRef(entityId, userId)
      .cast<TkCmsEditedFsUserAccess>();

  /// True when the access of [userId] was created before the accounts were
  /// stored in them ([FestenaoEntityHandlerOptions.accountStoredSince]), by
  /// the time firestore gives its document: an admin of the entity writes
  /// anything in it, but not that.
  Future<bool> _isAccessFromBeforeAccounts(
    String entityId,
    String userId,
  ) async {
    if (!firestore.service.supportsDocumentSnapshotTime) {
      return false;
    }
    var snapshot = await _editedUserAccessRef(
      entityId,
      userId,
    ).raw(firestore).get();
    var created = snapshot.exists ? snapshot.createTime : null;
    return created != null &&
        created.toDateTime().isBefore(
          options.accountStoredSince ?? festenaoAccountStoredSinceDefault,
        );
  }

  /// Handles the set user access command (entity admin or app admin): gives
  /// a user an access to the entity right away, or removes it (no read
  /// access), without an invite.
  ///
  /// The user is found by id or, when none is given, by email: an email
  /// without an account is `not-found` (the app then sends an email invite).
  /// So is an account whose email is not verified, with the very same answer:
  /// anyone opens an account with the email of someone else, the access would
  /// go to them (the invite, accepted with a verified email only, does not).
  /// The caller cannot change its own access (`leave-entity` exists), grants
  /// only the roles it may ([_requireRolesGrantable]) and changes a super
  /// admin only when it holds that role too (or is an app super admin).
  ///
  /// With `addOnly`, an access the user has is not touched but answered
  /// (`existing`): the caller may list it anyway.
  ///
  /// The name and the email of the account are written in the access (both
  /// sides), for the admins listing it, and answered, when the caller is an
  /// app admin ([onGetUserInfoCommand]). Otherwise those the access holds
  /// already are kept, with only the email the
  /// caller found it by is.
  Future<FsCmsEntitySetUserAccessApiResult<T>> onSetUserAccessCommand(
    ApiRequest apiRequest,
  ) async {
    var query = apiRequest.query<FsCmsEntitySetUserAccessApiQuery<T>>()
      ..fromMap(apiRequest.data.v!);
    var callerUserId = _requireUserId(apiRequest);
    var entityId = _requireId(query.entityId);
    await _requireEntityOrAppAdmin(entityId, callerUserId);
    UserRecord user;
    var foundByEmail = false;
    if (_optionalId(query.userId) case var userId?) {
      user = await _requireUser(userId);
    } else {
      foundByEmail = true;
      var email = tkCmsNormalizeInviteEmail(query.email.v);
      if (email == null) {
        throw (ApiError()
              ..code.v = HttpsErrorCode.invalidArgument
              ..message.v = 'Missing userId or email'
              ..noRetry.v = true)
            .exception();
      }
      var auth = app.firebaseContext.authOrNull;
      var found = await auth?.getUserByEmail(email);
      // Not verified: maybe not the owner of the address. The answer of an
      // unknown email, nothing tells that the account exists.
      if (found == null || !found.emailVerified) {
        throw (ApiError()
              ..code.v = HttpsErrorCode.notFound
              ..message.v = 'No account for $email'
              ..noRetry.v = true)
            .exception();
      }
      user = found;
    }
    var userId = user.uid;
    if (userId == callerUserId) {
      throw (ApiError()
            ..code.v = HttpsErrorCode.permissionDenied
            ..message.v = 'Not allowed to change your own access'
            ..noRetry.v = true)
          .exception();
    }
    var userAccess = TkCmsCvUserAccess()..copyAccessFrom(query);
    var current = await entityAccess
        .fsEntityUserAccessRef(entityId, userId)
        .cast<TkCmsEditedFsUserAccess>()
        .get(firestore);
    // As onGetUserInfoCommand: an entity admin does not look up an arbitrary
    // account by giving it an access.
    var infoAllowed =
        await _isAppAdminOf(entityId, callerUserId) ||
        (current.exists && await _isAccessFromBeforeAccounts(entityId, userId));
    var name = infoAllowed ? user.displayName : current.name.v;
    var email = infoAllowed || foundByEmail ? user.email : current.email.v;
    if ((query.addOnly.v ?? false) && current.exists && _givesAccess(current)) {
      return FsCmsEntitySetUserAccessApiResult<T>()
        ..userId.v = userId
        ..name.setValue(name)
        ..email.setValue(email)
        ..existing.v = true
        ..copyAccessFrom(current);
    }
    // The roles added only: one the user holds is kept by anyone.
    await _requireRolesGrantable(
      entityId,
      callerUserId,
      userAccess,
      current: current,
    );
    if (current.hasSuperAdminRole) {
      await _requireRolesGrantable(
        entityId,
        callerUserId,
        TkCmsCvUserAccess()..role.v = roleSuperAdmin,
      );
    }
    var result = FsCmsEntitySetUserAccessApiResult<T>()
      ..userId.v = userId
      ..name.setValue(name)
      ..email.setValue(email);
    if (!userAccess.isRead) {
      await entityAccess.setEntityUserAccess(
        entityId: entityId,
        userId: userId,
        userAccess: null,
      );
      return result;
    }
    current
      ..copyAccessFrom(userAccess)
      ..name.setValue(name)
      ..email.setValue(email);
    await entityAccess.setEntityUserAccess(
      entityId: entityId,
      userId: userId,
      userAccess: current,
    );
    return result..copyAccessFrom(current);
  }

  /// Whether [access] gives anything: a right or a role.
  bool _givesAccess(TkCmsCvUserAccessCommon access) =>
      access.isRead ||
      access.isWrite ||
      access.isAdmin ||
      access.roles.any((role) => role.isNotEmpty);

  /// Handles the list email invites command (entity admin or app admin):
  /// the invites sent on the entity and what happened to them.
  Future<FsCmsEntityListEmailInvitesApiResult<T>> onListEmailInvitesCommand(
    ApiRequest apiRequest,
  ) async {
    var query = apiRequest.query<FsCmsEntityListEmailInvitesApiQuery<T>>()
      ..fromMap(apiRequest.data.v!);
    var userId = _requireUserId(apiRequest);
    var entityId = _requireId(query.entityId);
    await _requireEntityOrAppAdmin(entityId, userId);
    var invites = await entityAccess.listEntityEmailInvites(
      entityId,
      status: query.status.v,
    );
    return FsCmsEntityListEmailInvitesApiResult<T>()
      ..invites.v = invites.map((invite) => invite.toCvEmailInvite()).toList();
  }

  /// Handles the delete email invite command (entity admin or app admin):
  /// revokes it, whatever its status.
  Future<FsCmsEntityDeleteEmailInviteApiResult<T>> onDeleteEmailInviteCommand(
    ApiRequest apiRequest,
  ) async {
    var query = apiRequest.query<FsCmsEntityDeleteEmailInviteApiQuery<T>>()
      ..fromMap(apiRequest.data.v!);
    var userId = _requireUserId(apiRequest);
    var entityId = _requireId(query.entityId);
    var inviteId = _requireId(query.inviteId);
    await _requireEntityOrAppAdmin(entityId, userId);
    await entityAccess.deleteEmailInviteEntity(
      inviteId: inviteId,
      entityId: entityId,
    );
    return FsCmsEntityDeleteEmailInviteApiResult<T>()
      ..entityId.setValue(entityId)
      ..inviteId.v = inviteId;
  }

  /// Handles the check email invites command (any signed in user, on app
  /// start and after login): the pending invites addressed to the caller's
  /// verified email. An unverified email gets an empty list, not an error,
  /// so that the UI can ask for the verification.
  ///
  /// The silent ones are applied first (`acceptedInvites`), for a verified
  /// email only.
  Future<FsCmsEntityCheckEmailInvitesApiResult<T>> onCheckEmailInvitesCommand(
    ApiRequest apiRequest,
  ) async {
    var query = apiRequest.query<FsCmsEntityCheckEmailInvitesApiQuery<T>>()
      ..fromMap(apiRequest.data.v!);
    var userId = _requireUserId(apiRequest);
    var user = await _requireUser(userId);
    var email = tkCmsNormalizeInviteEmail(user.email);
    var result = FsCmsEntityCheckEmailInvitesApiResult<T>()
      ..email.setValue(email)
      ..emailVerified.v = user.emailVerified
      ..invites.v = <TkCmsCvEmailInvite>[];
    if (email == null || !user.emailVerified) {
      return result;
    }
    var entityId = _optionalId(query.entityId);
    var accepted = await entityAccess.acceptSilentEmailInvites(
      userId: userId,
      email: email,
      entityId: entityId,
      account: TkCmsUserAccount(name: user.displayName, email: user.email),
    );
    if (accepted.isNotEmpty) {
      result.acceptedInvites.v = accepted
          .map((invite) => invite.toCvEmailInvite())
          .toList();
    }
    var invites = await entityAccess.listEmailInvites(
      email,
      status: tkCmsEmailInviteStatusPending,
    );
    if (entityId != null) {
      invites = invites
          .where((invite) => invite.entityId.v == entityId)
          .toList();
    }
    result.invites.v = invites
        .map((invite) => invite.toCvEmailInvite())
        .toList();
    return result;
  }

  /// Handles the accept email invite command (the invitee): the invite must
  /// be pending and addressed to the caller's verified email; its access is
  /// merged into the user's.
  Future<FsCmsEntityAcceptEmailInviteApiResult<T>> onAcceptEmailInviteCommand(
    ApiRequest apiRequest,
  ) async {
    var query = apiRequest.query<FsCmsEntityAcceptEmailInviteApiQuery<T>>()
      ..fromMap(apiRequest.data.v!);
    var userId = _requireUserId(apiRequest);
    var entityId = _requireId(query.entityId);
    var inviteId = _requireId(query.inviteId);
    var email = await _requireVerifiedEmail(userId);
    await _checkEntityEmailInvite(entityId, inviteId);
    await entityAccess.acceptEmailInviteEntity(
      userId: userId,
      email: email,
      inviteId: inviteId,
      account: await _accountOf(userId),
    );
    return FsCmsEntityAcceptEmailInviteApiResult<T>()
      ..entityId.setValue(entityId)
      ..inviteId.v = inviteId;
  }

  /// Handles the discard email invite command (the invitee): the invite must
  /// be pending and addressed to the caller's verified email; no access is
  /// granted and it cannot be accepted any more.
  Future<FsCmsEntityDiscardEmailInviteApiResult<T>> onDiscardEmailInviteCommand(
    ApiRequest apiRequest,
  ) async {
    var query = apiRequest.query<FsCmsEntityDiscardEmailInviteApiQuery<T>>()
      ..fromMap(apiRequest.data.v!);
    var userId = _requireUserId(apiRequest);
    var entityId = _requireId(query.entityId);
    var inviteId = _requireId(query.inviteId);
    var email = await _requireVerifiedEmail(userId);
    await _checkEntityEmailInvite(entityId, inviteId);
    await entityAccess.discardEmailInviteEntity(
      email: email,
      inviteId: inviteId,
    );
    return FsCmsEntityDiscardEmailInviteApiResult<T>()
      ..entityId.setValue(entityId)
      ..inviteId.v = inviteId;
  }
}
