import 'dart:async';

import 'package:festenao_common/festenao_firestore.dart';
import 'package:festenao_common/festenao_server.dart';
import 'package:festenao_form/festenao_form.dart';

import 'form_api_models.dart';
import 'form_constants.dart';
import 'form_firestore_database.dart';
import 'form_fs_models.dart';
import 'form_sheet.dart';
import 'form_sheet_models.dart';

/// Requires [userId] to write the project [projectId] of [app]; throws an
/// api `permission-denied` otherwise.
typedef FormRequireProjectWriter =
    Future<void> Function({
      required String app,
      required String projectId,
      required String userId,
    });

/// Whether [userId] is an admin of [app] (its reports: list, mark handled).
typedef FormIsAppAdmin =
    Future<bool> Function({required String app, required String userId});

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

  /// Google Sheets, to keep the answers of a form in a spreadsheet its
  /// organizer shared with the server; no sheet export when null.
  final FormSheetService? sheetService;

  /// How long storing an entry waits for its row in the sheet,
  /// [formSheetAutoTimeout] when null.
  final Duration? sheetAutoTimeout;

  /// The limit of the reports per respondent id, a [FormRateLimiter] of
  /// [formReportRateMax] in [formReportRateWindow] when null.
  final FormRateLimiter? reportRateLimiter;

  /// The admins of the apps, who read the reports
  /// ([apiCommandFormReportList], [apiCommandFormReportSet]); nobody when
  /// null (both refused).
  final FormIsAppAdmin? isAppAdmin;

  /// Creates the options.
  FormServerHandlerOptions({
    required this.apps,
    required this.firestore,
    required this.requireProjectWriter,
    this.now,
    this.rateLimiter,
    this.sheetService,
    this.sheetAutoTimeout,
    this.reportRateLimiter,
    this.isAppAdmin,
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
/// ([FormFirestoreDatabase]). The forms of a project that is missing or
/// deleted are `not-found` for anyone. Add it to a server app's handlers
/// (`moduleApiHandlers`), see [FormServerHandler.forProjectsServerApp].
///
/// The results of a project go with it, when it is purged ([onEntityPurge]).
class FormServerHandler
    implements
        FestenaoApiHandler,
        ApiCommandCatalogProvider,
        FestenaoEntityPurgeHandler {
  /// The options.
  final FormServerHandlerOptions options;

  /// Creates the handler.
  FormServerHandler({required this.options}) {
    initFormApiBuilders();
    // Its lists read, in read only too: their names do not say it.
    festenaoAppStatusAddCommandDefs(commandDefs);
  }

  /// The handler of [serverApp] for the projects of its own app, the writer
  /// check being the one of its project handler, its app admins those of
  /// its user plan handler (none without one); with [sheetService], the
  /// sheet export.
  factory FormServerHandler.forProjectsServerApp(
    FestenaoProjectsServerApp serverApp, {
    DateTime Function()? now,
    FormRateLimiter? rateLimiter,
    FormSheetService? sheetService,
    Duration? sheetAutoTimeout,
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
      sheetService: sheetService,
      sheetAutoTimeout: sheetAutoTimeout,
      isAppAdmin: ({required app, required userId}) async =>
          await serverApp.userPlanHandler?.isAppAdmin(app, userId) ?? false,
    ),
  );

  late final _rateLimiter = options.rateLimiter ?? FormRateLimiter();

  late final _reportRateLimiter =
      options.reportRateLimiter ??
      FormRateLimiter(max: formReportRateMax, window: formReportRateWindow);

  DateTime get _now => options.now?.call() ?? DateTime.timestamp();

  final _databases = <String, FormFirestoreDatabase>{};

  /// The forms of an app it serves.
  FormFirestoreDatabase database(String app) => _databases[app] ??=
      FormFirestoreDatabase(firestore: options.firestore, app: app);

  /// Deletes the results of the forms of a project about to be purged
  /// ([FormFirestoreDatabase.purgeProject]).
  @override
  Future<void> onEntityPurge({
    required String app,
    required String entityType,
    required String entityId,
  }) async {
    if (options.apps.contains(app) &&
        entityType == fsProjectCollectionInfo.id) {
      await database(app).purgeProject(entityId);
    }
  }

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
          'sent again answer the same entryId, other answers replacing the '
          'ones stored for a day (already-exists after). Answers refused '
          'come back as errors, nothing stored.',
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
      name: apiCommandFormReport,
      description:
          'Someone reports a form to the app (a scam, offensive, spam...): '
          'its reason, an optional message, stored for the admins of the '
          'app; a draft or a missing form is not found.',
      newQuery: ApiFormReportQuery.new,
      newResult: ApiFormReportResult.new,
    ),
    ApiCommandDef(
      name: apiCommandFormReportList,
      description:
          'The reports of the forms of the app, the last first (limit, '
          'before), for an admin of the app.',
      readOnly: true,
      newQuery: ApiFormReportListQuery.new,
      newResult: ApiFormReportListResult.new,
    ),
    ApiCommandDef(
      name: apiCommandFormReportSet,
      description:
          'Marks a report handled, or to handle again, for an admin of the '
          'app.',
      newQuery: ApiFormReportSetQuery.new,
      newResult: ApiFormReportSetResult.new,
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
    ApiCommandDef(
      name: apiCommandFormSheetGet,
      description:
          'The Google sheet of a form (the spreadsheet linked, its tab, the '
          'last write) and the address to share a spreadsheet with, for the '
          'writers of its project.',
      access: ApiCommandAccess.entity,
      readOnly: true,
      newQuery: ApiFormSheetGetQuery.new,
      newResult: ApiFormSheetResult.new,
    ),
    ApiCommandDef(
      name: apiCommandFormSheetSet,
      description:
          'Links a spreadsheet (shared with the server as an editor) to a '
          'form and writes its answers in a tab of it, or unlinks it '
          '(spreadsheetId null); auto adds each new entry at once. For the '
          'writers of its project.',
      access: ApiCommandAccess.entity,
      newQuery: ApiFormSheetSetQuery.new,
      newResult: ApiFormSheetResult.new,
    ),
    ApiCommandDef(
      name: apiCommandFormSheetSync,
      description:
          'Writes all the answers of a form to the tab of its spreadsheet '
          'again (the test ones left out), for the writers of its project.',
      access: ApiCommandAccess.entity,
      newQuery: ApiFormSheetSyncQuery.new,
      newResult: ApiFormSheetResult.new,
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
      case apiCommandFormReport:
        return await onReportCommand(apiRequest);
      case apiCommandFormReportList:
        return await onReportListCommand(apiRequest);
      case apiCommandFormReportSet:
        return await onReportSetCommand(apiRequest);
      case apiCommandFormEntryList:
        return await onEntryListCommand(apiRequest);
      case apiCommandFormSheetGet:
        return await onSheetGetCommand(apiRequest);
      case apiCommandFormSheetSet:
        return await onSheetSetCommand(apiRequest);
      case apiCommandFormSheetSync:
        return await onSheetSyncCommand(apiRequest);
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

  /// The stored form [ref]; `not-found` when there is none, when its project
  /// is missing or deleted and, unless [draft], when it is a draft: its
  /// editors' only, as if it did not exist.
  Future<CvFormDefinition> _requireForm(
    FormFirestoreDatabase database,
    FormRef ref, {
    bool draft = false,
  }) async {
    var form = await database.hasProject(ref.projectId)
        ? await database.readForm(ref)
        : null;
    if (form == null || (!draft && form.effectiveStatus == formStatusDraft)) {
      _error(HttpsErrorCode.notFound, 'Form not found');
    }
    return form;
  }

  /// A form with issues (an editor refuses to open it) is not served.
  static void _requireNoIssue(CvFormDefinition form) {
    if (formDefinitionIssues(form).isNotEmpty) {
      _error(HttpsErrorCode.failedPrecondition, 'Form not ready');
    }
  }

  /// Handles [apiCommandFormGet].
  Future<ApiFormGetResult> onGetCommand(ApiRequest apiRequest) async {
    var app = _appOf(apiRequest);
    var ref = _formRef(apiRequest.query<ApiFormGetQuery>());
    var form = await _requireForm(database(app), ref);
    _requireNoIssue(form);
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
    var form = await _requireForm(database, ref, draft: test);
    _requireNoIssue(form);
    if (!test && !form.isOpenAt(now)) {
      _error(HttpsErrorCode.failedPrecondition, 'Form closed');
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
    var (:entry, result: put) = await database.putEntry(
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
      form: form,
    );
    switch (put) {
      case FormEntryPutResult.added:
        if (!test) {
          await _addToSheet(database, ref, form, entry);
        }
      case FormEntryPutResult.changed:
        await _rewriteSheet(database, ref, form: form);
      case FormEntryPutResult.unchanged:
        break;
      case FormEntryPutResult.tooLate:
        _error(HttpsErrorCode.alreadyExists, 'Too late to change the entry');
    }
    return result..entryId.v = entry.id;
  }

  /// Handles [apiCommandFormReport]: anyone, a form that exists (open or
  /// closed, not a draft), a reason of [formReportReasons], a message of
  /// [formReportMessageMaxLength] characters at most;
  /// [formReportRateMax] reports per respondent id in
  /// [formReportRateWindow].
  Future<ApiFormReportResult> onReportCommand(ApiRequest apiRequest) async {
    var app = _appOf(apiRequest);
    var query = apiRequest.query<ApiFormReportQuery>();
    var ref = _formRef(query);
    var uid = _requireKey(query.uid);
    var reason = query.reason.v;
    if (reason == null || !formReportReasons.contains(reason)) {
      _error(HttpsErrorCode.invalidArgument, 'Invalid reason');
    }
    var message = query.message.v?.trim();
    if (message != null && message.length > formReportMessageMaxLength) {
      _error(HttpsErrorCode.invalidArgument, 'Message too long');
    }
    if (!_reportRateLimiter.allow(uid, _now)) {
      _error(HttpsErrorCode.resourceExhausted, 'Too many reports');
    }
    var database = this.database(app);
    var form = await _requireForm(database, ref);
    var report = await database.addReport(
      FsFormReport()
        ..projectId.v = ref.projectId
        ..dataId.v = ref.dataId
        ..formId.v = ref.formId
        ..formName.v = form.name.v
        ..reason.v = reason
        ..message.v = (message == null || message.isEmpty) ? null : message
        ..uid.v = uid
        ..created.v = Timestamp.fromDateTime(_now),
    );
    return ApiFormReportResult()..reportId.v = report.id;
  }

  /// The app of a request of an admin of the app, refused
  /// (`permission-denied`) to anyone else.
  Future<({String app, String userId})> _requireAppAdmin(
    ApiRequest apiRequest,
  ) async {
    var app = _appOf(apiRequest);
    var userId = _requireUserId(apiRequest);
    var isAppAdmin = options.isAppAdmin;
    if (isAppAdmin == null || !await isAppAdmin(app: app, userId: userId)) {
      _error(HttpsErrorCode.permissionDenied, 'Not an admin of the app');
    }
    return (app: app, userId: userId);
  }

  /// Handles [apiCommandFormReportList].
  Future<ApiFormReportListResult> onReportListCommand(
    ApiRequest apiRequest,
  ) async {
    var (:app, userId: _) = await _requireAppAdmin(apiRequest);
    var query = apiRequest.query<ApiFormReportListQuery>();
    var limit = query.limit.v ?? formReportListLimitDefault;
    if (limit < 1 || limit > formReportListLimitMax) {
      _error(HttpsErrorCode.invalidArgument, 'Invalid limit');
    }
    Timestamp? before;
    if (query.before.v case var text?) {
      before = Timestamp.tryParse(text);
      if (before == null) {
        _error(HttpsErrorCode.invalidArgument, 'Invalid before');
      }
    }
    var reports = await database(app).getReports(limit: limit, before: before);
    return ApiFormReportListResult()
      ..reports.v = reports.map(formReportToApi).toList();
  }

  /// Handles [apiCommandFormReportSet].
  Future<ApiFormReportSetResult> onReportSetCommand(
    ApiRequest apiRequest,
  ) async {
    var (:app, :userId) = await _requireAppAdmin(apiRequest);
    var query = apiRequest.query<ApiFormReportSetQuery>();
    var reportId = _requireId(query.reportId);
    var handled = query.handled.v;
    if (handled == null) {
      _error(HttpsErrorCode.invalidArgument, 'Missing handled');
    }
    var report = await database(
      app,
    ).setReportHandled(reportId, handled: handled, userId: userId, now: _now);
    if (report == null) {
      _error(HttpsErrorCode.notFound, 'Report not found');
    }
    return ApiFormReportSetResult()..report.v = formReportToApi(report);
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
    var database = this.database(app);
    var deleted = await database.deleteEntry(ref, entryId, uid: uid, now: _now);
    switch (deleted) {
      case FormEntryDeleteResult.deleted:
        await _rewriteSheet(database, ref);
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
    Timestamp? before;
    if (query.before.v case var text?) {
      before = Timestamp.tryParse(text);
      if (before == null) {
        _error(HttpsErrorCode.invalidArgument, 'Invalid before');
      }
    }
    var database = this.database(app);
    var entries = await database.getEntries(ref, limit: limit, before: before);
    var summary = await database.getSummary(ref);
    return ApiFormEntryListResult()
      ..entries.v = entries.map(formEntryToApi).toList()
      ..summary.setValue(summary == null ? null : formSummaryToApi(summary));
  }

  /// The writer check of a sheet command: its app and its form.
  Future<({String app, FormRef ref})> _requireSheetWriter(
    ApiRequest apiRequest,
    ApiFormRefMixin query,
  ) async {
    var app = _appOf(apiRequest);
    var ref = _formRef(query);
    await options.requireProjectWriter(
      app: app,
      projectId: ref.projectId,
      userId: _requireUserId(apiRequest),
    );
    return (app: app, ref: ref);
  }

  FormSheetService _requireSheetService() =>
      options.sheetService ??
      _error(HttpsErrorCode.failedPrecondition, 'No sheet export on server');

  /// The result of a sheet command: [sheet] and the address to share with.
  Future<ApiFormSheetResult> _sheetResult(FsFormSheet? sheet) async {
    var service = options.sheetService;
    return ApiFormSheetResult()
      ..available.v = service != null
      ..shareWith.setValue(await service?.shareWith)
      ..sheet.setValue(sheet == null ? null : formSheetToApi(sheet));
  }

  /// An api error for a failure of Google Sheets.
  Future<Never> _sheetError(Object error) async {
    if (error is FormSheetException) {
      var message = error.message;
      if (error.code == FormSheetException.permissionDenied) {
        var shareWith = await options.sheetService?.shareWith;
        if (shareWith != null) {
          message = 'Share the spreadsheet with $shareWith as an editor';
        }
      }
      // Not retried by the client: the organizer shares the spreadsheet,
      // or tries again later.
      _error(error.code, message);
    }
    _error(HttpsErrorCode.unavailable, 'Sheet: $error');
  }

  /// Handles [apiCommandFormSheetGet].
  Future<ApiFormSheetResult> onSheetGetCommand(ApiRequest apiRequest) async {
    var (:app, :ref) = await _requireSheetWriter(
      apiRequest,
      apiRequest.query<ApiFormSheetGetQuery>(),
    );
    return await _sheetResult(await database(app).getSheet(ref));
  }

  /// Handles [apiCommandFormSheetSet].
  Future<ApiFormSheetResult> onSheetSetCommand(ApiRequest apiRequest) async {
    var query = apiRequest.query<ApiFormSheetSetQuery>();
    var (:app, :ref) = await _requireSheetWriter(apiRequest, query);
    var database = this.database(app);
    var spreadsheetId = query.spreadsheetId.v;
    if (spreadsheetId == null) {
      await database.unlinkSheet(ref);
      return await _sheetResult(null);
    }
    var service = _requireSheetService();
    if (!formIsValidSpreadsheetId(spreadsheetId)) {
      _error(HttpsErrorCode.invalidArgument, 'Invalid spreadsheetId');
    }
    var form = await database.readForm(ref);
    if (form == null) {
      _error(HttpsErrorCode.notFound, 'Form not found');
    }
    var tab = query.tab.v?.trim();
    if (tab == null || tab.isEmpty) {
      tab = formSheetTabDefault(form.language.v);
    }
    if (tab.length > formSheetTabMaxLength || tab.contains('\n')) {
      _error(HttpsErrorCode.invalidArgument, 'Invalid tab');
    }
    FormSpreadsheetInfo info;
    try {
      info = await service.getSpreadsheet(spreadsheetId);
    } catch (e) {
      await _sheetError(e);
    }
    var sheet = FsFormSheet()
      ..spreadsheetId.v = spreadsheetId
      ..tab.v = tab
      ..auto.setValue(query.auto.v == true ? true : null)
      ..title.setValue(info.title)
      ..timeZone.setValue(info.timeZone)
      ..linkedBy.v = apiRequest.userId.v
      ..linked.v = Timestamp.fromDateTime(_now);
    if (!await database.linkSheet(ref, sheet)) {
      _error(
        HttpsErrorCode.failedPrecondition,
        'Spreadsheet linked to another form',
      );
    }
    return await _sheetResult(
      await _writeSheet(database, ref, sheet, form: form, info: info),
    );
  }

  /// Handles [apiCommandFormSheetSync].
  Future<ApiFormSheetResult> onSheetSyncCommand(ApiRequest apiRequest) async {
    var (:app, :ref) = await _requireSheetWriter(
      apiRequest,
      apiRequest.query<ApiFormSheetSyncQuery>(),
    );
    _requireSheetService();
    var database = this.database(app);
    var sheet = await database.getSheet(ref);
    if (sheet == null) {
      _error(HttpsErrorCode.failedPrecondition, 'No sheet linked');
    }
    var form = await database.readForm(ref);
    if (form == null) {
      _error(HttpsErrorCode.notFound, 'Form not found');
    }
    return await _sheetResult(
      await _writeSheet(database, ref, sheet, form: form),
    );
  }

  /// Writes every entry of the form [ref] (the tests left out, the oldest
  /// first) to the tab of [sheet], then stores what was written. A failure
  /// is stored on the sheet and thrown as an api error.
  ///
  /// Written again when the entries changed meanwhile, or when a row was
  /// added or the tab written by another call: a row could be missing, or
  /// there twice.
  Future<FsFormSheet> _writeSheet(
    FormFirestoreDatabase database,
    FormRef ref,
    FsFormSheet sheet, {
    required CvFormDefinition form,
    FormSpreadsheetInfo? info,
  }) async {
    var service = _requireSheetService();
    var spreadsheetId = sheet.spreadsheetId.v!;
    try {
      info ??= await service.getSpreadsheet(spreadsheetId);
      var timeZone = info.timeZone;
      for (var count = 1; ; count++) {
        var summary = await database.getSummary(ref);
        var read = Timestamp.fromDateTime(_now);
        var entries = [
          for (var entry in await database.getEntries(ref))
            if (!entry.isTest) entry,
        ]..sort((a, b) => _createdOf(a).compareTo(_createdOf(b)));
        var table = formExportTable(form, [
          for (var entry in entries)
            FormExportEntry(
              time: entry.created.v?.toDateTime(),
              answers: entry.answers.v ?? const [],
            ),
        ], formatTime: (time) => service.formatTime(time, timeZone: timeZone));
        await service.writeTab(spreadsheetId, sheet.tab.v!, table.values);
        var now = Timestamp.fromDateTime(_now);
        var before = sheet;
        var crossed = false;
        var written = await database.updateSheet(ref, spreadsheetId, (sheet) {
          crossed =
              sheet.rowCount.v != before.rowCount.v ||
              sheet.writeCount.v != before.writeCount.v;
          sheet
            ..title.setValue(info!.title)
            ..timeZone.setValue(timeZone)
            ..columns.v = formSheetColumnsFromExport(table.columns)
            ..rowCount.v = table.rows.length
            ..synced.v = now
            ..writeCount.v = (sheet.writeCount.v ?? 0) + 1
            ..read.v = read
            ..error.clear()
            ..errorTime.clear();
        });
        if (written == null) {
          // Unlinked, or linked to another spreadsheet, meanwhile.
          return sheet;
        }
        if (count >= _sheetWriteMax ||
            (!crossed &&
                _sameSummary(summary, await database.getSummary(ref)))) {
          return written;
        }
        sheet = written;
      }
    } catch (e) {
      await _storeSheetError(database, ref, spreadsheetId, e);
      await _sheetError(e);
    }
  }

  /// How many times in a row the whole tab is written at most: when entries
  /// keep coming, those added meanwhile write it again ([_addToSheet]).
  static const _sheetWriteMax = 3;

  /// Whether no entry was added, changed or deleted between two reads of the
  /// summary.
  static bool _sameSummary(FsFormSummary? before, FsFormSummary? after) =>
      cvValuesAreEqual(before?.toMap(), after?.toMap());

  static Timestamp _createdOf(FsFormEntry entry) =>
      entry.created.v ?? Timestamp(0, 0);

  Future<void> _storeSheetError(
    FormFirestoreDatabase database,
    FormRef ref,
    String spreadsheetId,
    Object error,
  ) async {
    var message = error is FormSheetException ? error.message : '$error';
    try {
      await database.updateSheet(ref, spreadsheetId, (sheet) {
        sheet
          ..error.v = message
          ..errorTime.v = Timestamp.fromDateTime(_now);
      });
    } catch (e) {
      // ignore: avoid_print
      print('form sheet error not stored: $e');
    }
  }

  /// Runs [action] on the sheet of the form [ref] when it has one that takes
  /// each entry ([FsFormSheet.auto]). Never fails: the entry is stored (or
  /// deleted), a failure stays on the sheet until the next write.
  Future<void> _onAutoSheet(
    FormFirestoreDatabase database,
    FormRef ref,
    Future<void> Function(FormSheetService service, FsFormSheet sheet) action,
  ) async {
    var service = options.sheetService;
    if (service == null) {
      return;
    }
    String? spreadsheetId;
    try {
      await () async {
        var sheet = await database.getSheet(ref);
        if (sheet != null && sheet.isAuto) {
          spreadsheetId = sheet.spreadsheetId.v;
          await action(service, sheet);
        }
      }().timeout(options.sheetAutoTimeout ?? formSheetAutoTimeout);
    } catch (e) {
      // Stored on the sheet by the action, but a timeout.
      // ignore: avoid_print
      print('form sheet not updated for $ref: $e');
      if (e is TimeoutException && spreadsheetId != null) {
        // Written or not: with an error, the next write is of the whole tab.
        await _storeSheetError(
          database,
          ref,
          spreadsheetId!,
          e,
        ).timeout(const Duration(seconds: 5), onTimeout: () {});
      }
    }
  }

  /// Writes the whole tab of the form [ref] again when its sheet takes each
  /// entry ([_onAutoSheet]): an entry was deleted or changed, its row is no
  /// longer right. [form] is read when null; a form deleted since leaves the
  /// sheet as it is.
  Future<void> _rewriteSheet(
    FormFirestoreDatabase database,
    FormRef ref, {
    CvFormDefinition? form,
  }) => _onAutoSheet(database, ref, (service, sheet) async {
    var definition = form ?? await database.readForm(ref);
    if (definition != null) {
      await _writeSheet(database, ref, sheet, form: definition);
    }
  });

  /// Adds the new [entry], just stored, to the sheet of the form [ref] when
  /// it takes each entry ([_onAutoSheet]): a row at the end of its tab when
  /// the columns written are still those of [form], the whole tab written
  /// again otherwise (or after a failure, or when it was written meanwhile).
  Future<void> _addToSheet(
    FormFirestoreDatabase database,
    FormRef ref,
    CvFormDefinition form,
    FsFormEntry entry,
  ) {
    var stored = Timestamp.fromDateTime(_now);
    return _onAutoSheet(
      database,
      ref,
      (service, sheet) =>
          _addRow(database, ref, form, entry, service, sheet, stored: stored),
    );
  }

  /// [_addToSheet] on [sheet], the [entry] being in the database at [stored]
  /// (since its `created` at the earliest).
  Future<void> _addRow(
    FormFirestoreDatabase database,
    FormRef ref,
    CvFormDefinition form,
    FsFormEntry entry,
    FormSheetService service,
    FsFormSheet sheet, {
    required Timestamp stored,
  }) async {
    var spreadsheetId = sheet.spreadsheetId.v!;
    var columns = sheet.columnList;
    var answers = entry.answers.v ?? const <CvFormAnswer>[];
    // The whole tab written since the entry came: it has the row already,
    // or, read while the entry was being stored, maybe not.
    var read = sheet.read.v;
    if (sheet.error.v == null && read != null && read.compareTo(stored) > 0) {
      return;
    }
    if (sheet.error.v != null ||
        !_columnsFit(columns, form, answers) ||
        (read != null && read.compareTo(_createdOf(entry)) > 0)) {
      await _writeSheet(database, ref, sheet, form: form);
      return;
    }
    var texts = FormExportTexts.of(form.language.v);
    var byId = formAnswersById(answers);
    var created = entry.created.v?.toDateTime();
    var row = [
      for (var column in columns)
        if (column.questionId.v case var questionId?)
          formExportCell(
            form.question(questionId),
            byId[questionId],
            texts: texts,
          )
        else if (created != null)
          service.formatTime(created, timeZone: sheet.timeZone.v)
        else
          null,
    ];
    try {
      await service.appendRows(spreadsheetId, sheet.tab.v!, [row]);
    } catch (e) {
      await _storeSheetError(database, ref, spreadsheetId, e);
      return;
    }
    var crossed = false;
    var written = await database.updateSheet(ref, spreadsheetId, (current) {
      crossed = current.writeCount.v != sheet.writeCount.v;
      current
        ..rowCount.v = (current.rowCount.v ?? 0) + 1
        ..synced.v = Timestamp.fromDateTime(_now);
    });
    if (crossed && written != null) {
      // The whole tab written while the row was added: lost, or twice.
      await _writeSheet(database, ref, written, form: form);
    }
  }

  /// Whether a row of [answers] fits the [columns] written: they start
  /// with the columns of [form] as they are now, and hold every question
  /// answered.
  static bool _columnsFit(
    List<CvFormSheetColumn> columns,
    CvFormDefinition form,
    List<CvFormAnswer> answers,
  ) {
    var expected = formExportColumns(form);
    if (columns.length < expected.length) {
      return false;
    }
    for (var (index, column) in expected.indexed) {
      if (columns[index].title.v != column.title ||
          columns[index].questionId.v != column.questionId) {
        return false;
      }
    }
    var ids = {for (var column in columns) ?column.questionId.v};
    return answers.every((answer) => ids.contains(answer.id.v));
  }
}
