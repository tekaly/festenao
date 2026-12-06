import 'package:festenao_common/festenao_firestore.dart';
import 'package:festenao_common/festenao_server.dart';
import 'package:festenao_form/festenao_form.dart';

import 'form_api_models.dart';
import 'form_constants.dart';
import 'form_firestore_database.dart';
import 'form_fs_models.dart';

/// Requires [userId] to write the project [projectId] of [app]; throws an
/// api `permission-denied` otherwise.
typedef FormRequireProjectWriter =
    Future<void> Function({
      required String app,
      required String projectId,
      required String userId,
    });

/// Limits what one key (a respondent id) sends in a window of time, in the
/// memory of one server instance: it slows a script down, it is not a
/// protection (an instance restarts, a script changes its id).
class FormRateLimiter {
  /// The hits allowed per key in [window].
  final int max;

  /// The window.
  final Duration window;

  final _hits = <String, List<DateTime>>{};

  /// [max] hits per key in [window].
  FormRateLimiter({
    this.max = formEntryRateMax,
    this.window = formEntryRateWindow,
  });

  /// Counts a hit of [key] at [now]; false when it has had [max] in
  /// [window] already.
  bool allow(String key, DateTime now) {
    var limit = now.subtract(window);
    if (_hits.length > 10000) {
      _hits.removeWhere((_, hits) => hits.every((hit) => hit.isBefore(limit)));
    }
    var hits = _hits[key] ??= [];
    hits.removeWhere((hit) => hit.isBefore(limit));
    if (hits.length >= max) {
      return false;
    }
    hits.add(now);
    return true;
  }
}

/// Options of [FormServerHandler].
class FormServerHandlerOptions {
  /// The apps whose projects it serves (`app/<app>`): a request names one
  /// of them.
  final List<String> apps;

  /// The firestore.
  final Firestore firestore;

  /// The writer check of the projects: a project handler's
  /// `requireUserAccess(write: true)`.
  final FormRequireProjectWriter requireProjectWriter;

  /// The clock, now by default.
  final DateTime Function()? now;

  /// The limit of the entries per respondent id, a default
  /// [FormRateLimiter] when null.
  final FormRateLimiter? rateLimiter;

  /// Creates the options.
  FormServerHandlerOptions({
    required this.apps,
    required this.firestore,
    required this.requireProjectWriter,
    this.now,
    this.rateLimiter,
  }) : assert(apps.isNotEmpty);
}

/// The form commands of a server app: [apiCommandFormGet] gives the
/// definition of an open form to anyone, [apiCommandFormAddEntry] checks
/// the answers of someone against the stored form (the same rules as the
/// player, `formValidateAnswers`) and stores them,
/// [apiCommandFormDeleteEntry] withdraws an entry, [apiCommandFormEntryList]
/// gives the entries and the summary to the writers of the project.
///
/// The definitions are read in the synced tree of the project, never
/// written; the results are in `app/<app>/form_result`
/// ([FormFirestoreDatabase]). Add it to a server app's handlers
/// (`moduleApiHandlers`), see [FormServerHandler.forProjectsServerApp].
class FormServerHandler
    implements FestenaoApiHandler, ApiCommandCatalogProvider {
  /// The options.
  final FormServerHandlerOptions options;

  /// Creates the handler.
  FormServerHandler({required this.options}) {
    initFormApiBuilders();
  }

  /// The handler of [serverApp] for the projects of its own app, the writer
  /// check being the one of its project handler.
  factory FormServerHandler.forProjectsServerApp(
    FestenaoProjectsServerApp serverApp, {
    DateTime Function()? now,
    FormRateLimiter? rateLimiter,
  }) => FormServerHandler(
    options: FormServerHandlerOptions(
      apps: [serverApp.app],
      firestore: serverApp.fsDatabase.firestore,
      requireProjectWriter:
          ({required app, required projectId, required userId}) =>
              serverApp.projectHandler.requireUserAccess(
                entityId: projectId,
                userId: userId,
                write: true,
              ),
      now: now,
      rateLimiter: rateLimiter,
    ),
  );

  late final _rateLimiter = options.rateLimiter ?? FormRateLimiter();

  DateTime get _now => options.now?.call() ?? DateTime.timestamp();

  final _databases = <String, FormFirestoreDatabase>{};

  /// The forms of an app it serves.
  FormFirestoreDatabase database(String app) => _databases[app] ??=
      FormFirestoreDatabase(firestore: options.firestore, app: app);

  @override
  List<ApiCommandDef> get commandDefs => [
    ApiCommandDef(
      name: apiCommandFormGet,
      description:
          'The definition of a form of a project: all of it when it takes '
          'entries now, without its questions when it is closed; a draft is '
          'not found.',
      readOnly: true,
      newQuery: ApiFormGetQuery.new,
      newResult: ApiFormGetResult.new,
    ),
    ApiCommandDef(
      name: apiCommandFormAddEntry,
      description:
          'Stores the answers of someone to an open form, checked against '
          'its stored definition; the same respondent id and user timestamp '
          'sent again answer the same entryId. Answers refused come back as '
          'errors, nothing stored.',
      newQuery: ApiFormAddEntryQuery.new,
      newResult: ApiFormAddEntryResult.new,
    ),
    ApiCommandDef(
      name: apiCommandFormDeleteEntry,
      description:
          'Deletes an entry: its respondent (their id) within a day, or a '
          'writer of the project.',
      newQuery: ApiFormDeleteEntryQuery.new,
      newResult: ApiFormDeleteEntryResult.new,
    ),
    ApiCommandDef(
      name: apiCommandFormEntryList,
      description:
          'The entries (the last first) and the summary of a form, for the '
          'writers of its project.',
      access: ApiCommandAccess.entity,
      readOnly: true,
      newQuery: ApiFormEntryListQuery.new,
      newResult: ApiFormEntryListResult.new,
    ),
  ];

  @override
  Future<ApiResult?> onCommandOrNull(ApiRequest apiRequest) async {
    switch (apiRequest.command.v) {
      case apiCommandFormGet:
        return await onGetCommand(apiRequest);
      case apiCommandFormAddEntry:
        return await onAddEntryCommand(apiRequest);
      case apiCommandFormDeleteEntry:
        return await onDeleteEntryCommand(apiRequest);
      case apiCommandFormEntryList:
        return await onEntryListCommand(apiRequest);
    }
    return null;
  }

  static Never _error(String code, String message) {
    throw (ApiError()
          ..code.v = code
          ..message.v = message
          ..noRetry.v = true)
        .exception();
  }

  /// The app of a request: one of those served, never a default.
  String _appOf(ApiRequest apiRequest) {
    var app = apiRequest.app.v;
    if (app == null) {
      _error(HttpsErrorCode.invalidArgument, 'Missing app');
    }
    if (!options.apps.contains(app)) {
      _error(HttpsErrorCode.permissionDenied, 'App $app not served');
    }
    return app;
  }

  /// A required id of a query, never a path.
  static String _requireId(CvField<String> field) {
    var value = field.v;
    if (value == null || value.isEmpty) {
      _error(HttpsErrorCode.invalidArgument, 'Missing ${field.name}');
    }
    if (!tkCmsIsValidStrictDocumentId(value)) {
      _error(HttpsErrorCode.invalidArgument, 'Invalid ${field.name}');
    }
    return value;
  }

  /// The form of a query, its ids checked.
  static FormRef _formRef(ApiFormRefMixin query) {
    var projectId = _requireId(query.projectId);
    var formId = _requireId(query.formId);
    var dataId = query.dataId.v == null ? null : _requireId(query.dataId);
    return FormRef(projectId: projectId, dataId: dataId, formId: formId);
  }

  static String _requireUserId(ApiRequest apiRequest) =>
      apiRequest.userId.v ??
      _error(HttpsErrorCode.unauthenticated, 'User not authenticated');

  /// A short text a client keys an entry with.
  static String _requireKey(CvField<String> field) {
    var value = field.v;
    if (value == null ||
        value.isEmpty ||
        value.length > formEntryKeyMaxLength) {
      _error(HttpsErrorCode.invalidArgument, 'Invalid ${field.name}');
    }
    return value;
  }

  /// The stored form [ref]; `not-found` when there is none. A form with
  /// issues (an editor refuses to open it) is not served.
  Future<CvFormDefinition> _requireForm(
    FormFirestoreDatabase database,
    FormRef ref,
  ) async {
    var form = await database.readForm(ref);
    if (form == null) {
      _error(HttpsErrorCode.notFound, 'Form not found');
    }
    if (formDefinitionIssues(form).isNotEmpty) {
      _error(HttpsErrorCode.failedPrecondition, 'Form not ready');
    }
    return form;
  }

  /// Handles [apiCommandFormGet].
  Future<ApiFormGetResult> onGetCommand(ApiRequest apiRequest) async {
    var app = _appOf(apiRequest);
    var ref = _formRef(apiRequest.query<ApiFormGetQuery>());
    var form = await database(app).readForm(ref);
    // A draft is its editors' only: as if it did not exist.
    if (form == null || form.effectiveStatus == formStatusDraft) {
      _error(HttpsErrorCode.notFound, 'Form not found');
    }
    if (formDefinitionIssues(form).isNotEmpty) {
      _error(HttpsErrorCode.failedPrecondition, 'Form not ready');
    }
    var open = form.isOpenAt(_now);
    if (!open) {
      form.questions.clear();
    }
    return ApiFormGetResult()
      ..open.v = open
      ..form.v = form;
  }

  /// Handles [apiCommandFormAddEntry].
  Future<ApiFormAddEntryResult> onAddEntryCommand(ApiRequest apiRequest) async {
    var app = _appOf(apiRequest);
    var query = apiRequest.query<ApiFormAddEntryQuery>();
    var ref = _formRef(query);
    var uid = _requireKey(query.uid);
    var userTimestamp = _requireKey(query.userTimestamp);
    if (DateTime.tryParse(userTimestamp) == null) {
      _error(HttpsErrorCode.invalidArgument, 'Invalid userTimestamp');
    }
    var test = query.test.v ?? false;
    var now = _now;
    if (test) {
      // A preview: the editors of the project only, whatever its status.
      await options.requireProjectWriter(
        app: app,
        projectId: ref.projectId,
        userId: _requireUserId(apiRequest),
      );
    } else if (!_rateLimiter.allow(uid, now)) {
      _error(HttpsErrorCode.resourceExhausted, 'Too many entries');
    }
    var database = this.database(app);
    var form = await _requireForm(database, ref);
    if (!test) {
      if (form.effectiveStatus == formStatusDraft) {
        _error(HttpsErrorCode.notFound, 'Form not found');
      }
      if (!form.isOpenAt(now)) {
        _error(HttpsErrorCode.failedPrecondition, 'Form closed');
      }
    }
    var validation = formValidateAnswers(
      form,
      query.answers.v ?? const <CvFormAnswer>[],
    );
    var result = ApiFormAddEntryResult()..formVersion.setValue(form.version.v);
    if (!validation.isValid) {
      return result
        ..errors.v = validation.errors.values
            .map(formAnswerErrorToApi)
            .toList();
    }
    var entry = await database.addEntry(
      ref,
      FsFormEntry()
        ..projectId.v = ref.projectId
        ..dataId.v = ref.dataId
        ..formId.v = ref.formId
        ..formVersion.setValue(form.version.v)
        ..uid.v = uid
        ..userTimestamp.v = userTimestamp
        ..userId.setValue(apiRequest.userId.v)
        ..answers.v = validation.answers
        ..test.setValue(test ? true : null)
        ..created.v = Timestamp.fromDateTime(now),
    );
    return result..entryId.v = entry.id;
  }

  /// Handles [apiCommandFormDeleteEntry].
  Future<ApiFormDeleteEntryResult> onDeleteEntryCommand(
    ApiRequest apiRequest,
  ) async {
    var app = _appOf(apiRequest);
    var query = apiRequest.query<ApiFormDeleteEntryQuery>();
    var ref = _formRef(query);
    var entryId = _requireId(query.entryId);
    var uid = query.uid.v == null ? null : _requireKey(query.uid);
    if (uid == null) {
      await options.requireProjectWriter(
        app: app,
        projectId: ref.projectId,
        userId: _requireUserId(apiRequest),
      );
    }
    var deleted = await database(
      app,
    ).deleteEntry(ref, entryId, uid: uid, now: _now);
    switch (deleted) {
      case FormEntryDeleteResult.deleted:
        return ApiFormDeleteEntryResult()..entryId.v = entryId;
      case FormEntryDeleteResult.notFound:
        _error(HttpsErrorCode.notFound, 'Entry not found');
      case FormEntryDeleteResult.tooLate:
        _error(HttpsErrorCode.failedPrecondition, 'Too late to withdraw');
    }
  }

  /// Handles [apiCommandFormEntryList].
  Future<ApiFormEntryListResult> onEntryListCommand(
    ApiRequest apiRequest,
  ) async {
    var app = _appOf(apiRequest);
    var query = apiRequest.query<ApiFormEntryListQuery>();
    var ref = _formRef(query);
    await options.requireProjectWriter(
      app: app,
      projectId: ref.projectId,
      userId: _requireUserId(apiRequest),
    );
    var limit = query.limit.v ?? formEntryListLimitDefault;
    if (limit < 1 || limit > formEntryListLimitMax) {
      _error(HttpsErrorCode.invalidArgument, 'Invalid limit');
    }
    var database = this.database(app);
    var entries = await database.getEntries(ref, limit: limit);
    var summary = await database.getSummary(ref);
    return ApiFormEntryListResult()
      ..entries.v = entries.map(formEntryToApi).toList()
      ..summary.setValue(summary == null ? null : formSummaryToApi(summary));
  }
}
