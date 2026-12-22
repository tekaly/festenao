import 'package:festenao_common/festenao_api.dart';
import 'package:festenao_common/festenao_firestore.dart';

/// Client for managing Festenao CMS entities via API and Firestore.
///
/// [apiService] is any secured api client ([FestenaoApiService], or the
/// api service of an app built on festenao): only its `getApiResult` is
/// used.
class FestenaoApiFsEntityClient<T extends TkCmsFsEntity> {
  /// The API service used for CMS operations.
  final TkCmsApiServiceBaseV2 apiService;

  /// The entity access service for Firestore operations.
  /// firestore is not used as an accessor here but for data conversion
  final TkCmsFirestoreDatabaseServiceEntityAccess<T> entityAccess;

  /// Creates a new [FestenaoApiFsEntityClient] instance.
  ///
  /// The api models are generic on the entity type: the builders for [T] are
  /// registered here, whatever the app registered for its own entity types.
  FestenaoApiFsEntityClient({
    required this.apiService,
    required this.entityAccess,
  }) {
    initFestenaoFsEntityApiBuilders<T>();
  }

  /// Creates a new entity in the CMS and returns the created entity, at
  /// [entityId] when given (`already-exists` when an entity has it).
  ///
  /// The request is sent again when it fails or when its answer is lost: one
  /// entity is created whatever the number of tries. Without an [entityId]
  /// the id is chosen here, the same for every try.
  Future<T> createEntity({required T entity, String? entityId}) async {
    var data = entity.fsDataToJsonMap();
    var newEntityId = entityId ?? AutoIdGenerator.autoId();
    FsCmsEntityCreateApiResult<T> result;
    try {
      result = await apiService.getApiResult<FsCmsEntityCreateApiResult<T>>(
        ApiRequest(command: entityAccess.info.createCommand)..setQuery(
          FsCmsEntityCreateApiQuery<T>()
            ..entityId.setValue(newEntityId)
            ..data.v = data,
        ),
      );
    } on ApiException catch (e) {
      // Nobody else has an id chosen here: created by a former try, whose
      // answer was lost (a server recognizing it answers the entity).
      if (entityId == null && _isEntityIdTakenError(e, newEntityId)) {
        return entityAccess.fsEntityRef(newEntityId).cv()
          ..fsDataFromJsonMap(entityAccess.firestore, data);
      }
      rethrow;
    }
    var jsonMap = result.entity.v!;
    var resultEntityId = result.entityId.v!;

    return entityAccess.fsEntityRef(resultEntityId).cv()
      ..fsDataFromJsonMap(entityAccess.firestore, jsonMap);
  }

  /// Deletes an entity by [entityId]. Always succeeds (ok if not exists).
  Future<void> deleteEntity({required String entityId}) async {
    await apiService.getApiResult<FsCmsEntityDeleteApiResult<T>>(
      ApiRequest(command: entityAccess.info.deleteCommand)
        ..setQuery(FsCmsEntityDeleteApiQuery<T>()..entityId.setValue(entityId)),
    );
  }

  /// Purges an entity by [entityId]. Always succeeds (ok if not exists).
  Future<void> purgeEntity({required String entityId}) async {
    await apiService.getApiResult<FsCmsEntityPurgeApiResult<T>>(
      ApiRequest(command: entityAccess.info.purgeCommand)
        ..setQuery(FsCmsEntityPurgeApiQuery<T>()..entityId.setValue(entityId)),
    );
  }

  /// Joins an entity by [entityId] with the given [fsUserAccess]. Always succeeds (ok if not exists).
  Future<void> joinEntity({
    required String entityId,
    required TkCmsFsUserAccess fsUserAccess,
  }) async {
    await apiService.getApiResult<FsCmsEntityJoinApiResult<T>>(
      ApiRequest(command: entityAccess.info.joinCommand)..setQuery(
        FsCmsEntityJoinApiQuery<T>()
          ..entityId.setValue(entityId)
          ..access.v = fsUserAccess.fsDataToJsonMap(),
      ),
    );
  }

  /// Leaves an entity by [entityId]. Always succeeds (ok if not exists).
  Future<void> leaveEntity({required String entityId}) async {
    await apiService.getApiResult<FsCmsEntityLeaveApiResult<T>>(
      ApiRequest(command: entityAccess.info.leaveCommand)
        ..setQuery(FsCmsEntityLeaveApiQuery<T>()..entityId.setValue(entityId)),
    );
  }

  /// Creates a new invite for the entity. Returns the invite ID.
  ///
  /// When [email] is set, the invite is reserved to this email: only a user
  /// with this email can accept it (see [acceptEntityInvite]).
  Future<String> createEntityInvite({
    required String entityId,
    required TkCmsFsUserAccess fsUserAccess,
    String? email,
  }) async {
    var result = await apiService
        .getApiResult<FsCmsEntityCreateInviteApiResult<T>>(
          ApiRequest(command: entityAccess.info.createInviteCommand)..setQuery(
            FsCmsEntityCreateInviteApiQuery<T>()
              ..entityId.setValue(entityId)
              ..email.setValue(email)
              ..write.v = fsUserAccess.write.v
              ..admin.v = fsUserAccess.admin.v
              ..read.v = fsUserAccess.read.v,
          ),
        );
    return result.inviteId.v!;
  }

  /// Sends an addressed email invite for the entity: only the user whose
  /// verified email is [email] can accept it, after finding it with
  /// [checkEmailInvites]. Returns the invite id, the normalized email and
  /// whether the invite mail went (`mailSent`: false when the app sends none,
  /// or when it failed; the invite exists either way).
  ///
  /// The server only lets an admin of the entity or a global app admin do it
  /// (`permission-denied` otherwise), and refuses an access greater than the
  /// inviter's own. Inviting the same email again updates the pending invite
  /// (same id) and sends the mail again.
  ///
  /// A [silent] invite sends no mail and has nothing to accept: the user has
  /// the access once signed in ([checkEmailInvites] applies it). Only a
  /// global app admin may (`permission-denied` otherwise). The result says
  /// `silent` when the server knows them; an older one makes an invite to
  /// accept.
  Future<FsCmsEntityCreateEmailInviteApiResult<T>> sendEntityEmailInvite({
    required String entityId,
    required String email,
    required TkCmsFsUserAccess fsUserAccess,
    bool silent = false,
  }) async {
    return await apiService
        .getApiResult<FsCmsEntityCreateEmailInviteApiResult<T>>(
          ApiRequest(command: entityAccess.info.createEmailInviteCommand)
            ..setQuery(
              FsCmsEntityCreateEmailInviteApiQuery<T>()
                ..entityId.setValue(entityId)
                ..email.setValue(email)
                ..write.v = fsUserAccess.write.v
                ..admin.v = fsUserAccess.admin.v
                ..read.v = fsUserAccess.read.v
                // A role only when given (the server checks the inviter may
                // grant it).
                ..role.setValue(fsUserAccess.role.v)
                ..silent.setValue(silent ? true : null),
            ),
        );
  }

  /// [sendEntityEmailInvite], returning the invite ID only.
  Future<String> createEntityEmailInvite({
    required String entityId,
    required String email,
    required TkCmsFsUserAccess fsUserAccess,
  }) async => (await sendEntityEmailInvite(
    entityId: entityId,
    email: email,
    fsUserAccess: fsUserAccess,
  )).inviteId.v!;

  /// The email invites sent on the entity (admin side), most recent first,
  /// with what happened to them; optionally only the ones with [status]
  /// (`pending`, `accepted`, `discarded`).
  Future<List<TkCmsCvEmailInvite>> listEntityEmailInvites({
    required String entityId,
    String? status,
  }) async {
    var result = await apiService
        .getApiResult<FsCmsEntityListEmailInvitesApiResult<T>>(
          ApiRequest(command: entityAccess.info.listEmailInvitesCommand)
            ..setQuery(
              FsCmsEntityListEmailInvitesApiQuery<T>()
                ..entityId.setValue(entityId)
                ..status.setValue(status),
            ),
        );
    return result.invites.v ?? <TkCmsCvEmailInvite>[];
  }

  /// The account information of [userId] (name, email) to fill an access
  /// being edited: an app admin reads any user, an admin of [entityId] the
  /// users that have an access to it (`permission-denied` otherwise,
  /// `not-found` for an unknown user).
  Future<FsCmsEntityGetUserInfoApiResult<T>> getEntityUserInfo({
    required String entityId,
    required String userId,
  }) async {
    return await apiService.getApiResult<FsCmsEntityGetUserInfoApiResult<T>>(
      ApiRequest(command: entityAccess.info.getUserInfoCommand)..setQuery(
        FsCmsEntityGetUserInfoApiQuery<T>()
          ..entityId.setValue(entityId)
          ..userId.setValue(userId),
      ),
    );
  }

  /// Gives the user [userId] or, when not set, the user whose account has
  /// [email] the access [userAccess] to [entityId] right away (entity admin
  /// or app admin), without an invite; no read access removes it.
  ///
  /// An email without an account, or whose account did not verify it, fails
  /// with `not-found` (`HttpsErrorCode.notFound`): invite it then
  /// ([sendEntityEmailInvite]).
  ///
  /// The name of the account is answered to an app admin, or when the user
  /// had an access to the entity already ([getEntityUserInfo] reads it once
  /// the access is given).
  ///
  /// The access the user has is replaced: to add a user, use
  /// [addEntityUserAccess].
  Future<FsCmsEntitySetUserAccessApiResult<T>> setEntityUserAccess({
    required String entityId,
    String? userId,
    String? email,
    required TkCmsCvUserAccessCommon userAccess,
  }) => _setEntityUserAccess(
    entityId: entityId,
    userId: userId,
    email: email,
    userAccess: userAccess,
  );

  /// As [setEntityUserAccess], for a user who has no access to [entityId]
  /// yet: an access they have is left as it is, the result is then this
  /// access and its `existing` is true. Ask before replacing it
  /// ([setEntityUserAccess] with the `userId` of the result).
  ///
  /// A server that does not know it (older than 2026-12-22) replaces the
  /// access.
  Future<FsCmsEntitySetUserAccessApiResult<T>> addEntityUserAccess({
    required String entityId,
    String? userId,
    String? email,
    required TkCmsCvUserAccessCommon userAccess,
  }) => _setEntityUserAccess(
    entityId: entityId,
    userId: userId,
    email: email,
    userAccess: userAccess,
    addOnly: true,
  );

  Future<FsCmsEntitySetUserAccessApiResult<T>> _setEntityUserAccess({
    required String entityId,
    String? userId,
    String? email,
    required TkCmsCvUserAccessCommon userAccess,
    bool? addOnly,
  }) async {
    return await apiService.getApiResult<FsCmsEntitySetUserAccessApiResult<T>>(
      ApiRequest(command: entityAccess.info.setUserAccessCommand)..setQuery(
        FsCmsEntitySetUserAccessApiQuery<T>()
          ..entityId.setValue(entityId)
          ..userId.setValue(userId)
          ..email.setValue(email)
          ..addOnly.setValue(addOnly)
          ..copyAccessFrom(userAccess),
      ),
      noRetry: true,
    );
  }

  /// How many entities the signed in user may create and created, or
  /// [userId] for an app admin (`permission-denied` otherwise); served when
  /// the entity handler of the server has a create limit.
  Future<FsCmsEntityGetCreateLimitApiResult<T>> getCreateLimit({
    String? userId,
  }) async {
    return await apiService.getApiResult<FsCmsEntityGetCreateLimitApiResult<T>>(
      ApiRequest(command: entityAccess.info.getCreateLimitCommand)..setQuery(
        FsCmsEntityGetCreateLimitApiQuery<T>()..userId.setValue(userId),
      ),
    );
  }

  /// Deletes (revokes) an email invite of the entity (admin side), whatever
  /// its status.
  Future<void> deleteEntityEmailInvite({
    required String entityId,
    required String inviteId,
  }) async {
    await apiService.getApiResult<FsCmsEntityDeleteEmailInviteApiResult<T>>(
      ApiRequest(command: entityAccess.info.deleteEmailInviteCommand)..setQuery(
        FsCmsEntityDeleteEmailInviteApiQuery<T>()
          ..entityId.setValue(entityId)
          ..inviteId.setValue(inviteId),
      ),
    );
  }

  /// The pending email invites addressed to the signed in user, to call on
  /// app start and after login; optionally only the ones of [entityId].
  ///
  /// When the user email is not verified the result says so and lists no
  /// invite: none can be accepted until then.
  ///
  /// The silent invites are applied by this call: the user has their access
  /// when it returns, they are listed in `acceptedInvites`.
  Future<FsCmsEntityCheckEmailInvitesApiResult<T>> checkEmailInvites({
    String? entityId,
  }) async {
    return await apiService
        .getApiResult<FsCmsEntityCheckEmailInvitesApiResult<T>>(
          ApiRequest(command: entityAccess.info.checkEmailInvitesCommand)
            ..setQuery(
              FsCmsEntityCheckEmailInvitesApiQuery<T>()
                ..entityId.setValue(entityId),
            ),
        );
  }

  /// Accepts an email invite addressed to the signed in user, whose email
  /// must be verified: the invite access is merged into the user's.
  Future<void> acceptEntityEmailInvite({
    required String entityId,
    required String inviteId,
  }) async {
    await apiService.getApiResult<FsCmsEntityAcceptEmailInviteApiResult<T>>(
      ApiRequest(command: entityAccess.info.acceptEmailInviteCommand)..setQuery(
        FsCmsEntityAcceptEmailInviteApiQuery<T>()
          ..entityId.setValue(entityId)
          ..inviteId.setValue(inviteId),
      ),
    );
  }

  /// Discards an email invite addressed to the signed in user, whose email
  /// must be verified: no access is granted, it cannot be accepted any more.
  Future<void> discardEntityEmailInvite({
    required String entityId,
    required String inviteId,
  }) async {
    await apiService.getApiResult<FsCmsEntityDiscardEmailInviteApiResult<T>>(
      ApiRequest(command: entityAccess.info.discardEmailInviteCommand)
        ..setQuery(
          FsCmsEntityDiscardEmailInviteApiQuery<T>()
            ..entityId.setValue(entityId)
            ..inviteId.setValue(inviteId),
        ),
    );
  }

  /// Accepts an invite for the entity.
  ///
  /// [email] is the current user email, it is required for an invite created
  /// with an email, it must match (case insensitive) or the call fails.
  Future<void> acceptEntityInvite({
    required String entityId,
    required String inviteId,
    String? email,
  }) async {
    await apiService.getApiResult<FsCmsEntityAcceptInviteApiResult<T>>(
      ApiRequest(command: entityAccess.info.acceptInviteCommand)..setQuery(
        FsCmsEntityAcceptInviteApiQuery<T>()
          ..entityId.setValue(entityId)
          ..inviteId.setValue(inviteId)
          ..email.setValue(email),
      ),
    );
  }

  /// Makes the entity public — readable by anyone, signed in or not — or
  /// private again. Returns whether it is public afterwards.
  ///
  /// The server only lets an admin of the entity do it, and the app may add
  /// a condition of its own (see `FestenaoEntityHandlerOptions.setPublicCheck`):
  /// the call fails with `permission-denied` otherwise.
  Future<bool> setEntityPublic({
    required String entityId,
    required bool public,
  }) async {
    var result = await apiService
        .getApiResult<FsCmsEntitySetPublicApiResult<T>>(
          ApiRequest(command: entityAccess.info.setPublicCommand)..setQuery(
            FsCmsEntitySetPublicApiQuery<T>()
              ..entityId.setValue(entityId)
              ..public.v = public,
          ),
        );
    return result.public.v ?? public;
  }

  /// Deletes an invite for the entity.
  Future<void> deleteEntityInvite({
    required String entityId,
    required String inviteId,
  }) async {
    await apiService.getApiResult<FsCmsEntityDeleteInviteApiResult<T>>(
      ApiRequest(command: entityAccess.info.deleteInviteCommand)..setQuery(
        FsCmsEntityDeleteInviteApiQuery<T>()
          ..entityId.setValue(entityId)
          ..inviteId.setValue(inviteId),
      ),
    );
  }
}

/// Creates [entity] in [entityAccess] for the signed in user [userId], its
/// admin, at [entityId] when given (generated otherwise), and returns its
/// id.
///
/// With an [apiService] and a [userId], the server creates it (its create
/// command, [FestenaoApiFsEntityClient.createEntity]) and applies the checks
/// of its app: a verified email when it requires one, the create limit of
/// the user, an [entityId] taken refused (`already-exists`). An
/// [apiService] serves one app: give it only for the app of
/// [entityAccess].
///
/// Without (a local app with no server; a service account, [userId] null,
/// whose writes no rule checks), it is written here
/// ([TkCmsFirestoreDatabaseServiceEntityAccess.createEntity]).
Future<String> festenaoCreateEntity<T extends TkCmsFsEntity>({
  required TkCmsFirestoreDatabaseServiceEntityAccess<T> entityAccess,
  required T entity,
  required String? userId,
  String? entityId,
  TkCmsApiServiceBaseV2? apiService,
}) async {
  if (apiService != null && userId != null) {
    var created = await FestenaoApiFsEntityClient<T>(
      apiService: apiService,
      entityAccess: entityAccess,
    ).createEntity(entity: entity, entityId: entityId);
    return created.id;
  }
  return await entityAccess.createEntity(
    userId: userId,
    entity: entity,
    entityId: entityId,
  );
}

/// True when [error] says that an entity has the id [entityId]: its code, or
/// its message (a server older than the code).
bool _isEntityIdTakenError(ApiException error, String entityId) =>
    error.error?.code.v == 'already-exists' ||
    (error.message ?? '').contains('$entityId already exists');

/// True when [error] is a `not-found` api error (`HttpsErrorCode.notFound`):
/// for [FestenaoApiFsEntityClient.setEntityUserAccess] by email, the address
/// has no account yet (invite it instead).
bool festenaoApiIsNotFoundError(Object error) =>
    error is ApiException && error.error?.code.v == 'not-found';
