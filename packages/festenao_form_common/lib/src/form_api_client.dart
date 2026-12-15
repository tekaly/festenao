import 'package:festenao_form/festenao_form.dart';
import 'package:tkcms_common/tkcms_api.dart';

import 'form_api_models.dart';
import 'form_constants.dart';
import 'form_fs_models.dart';

/// The form api of a project, on top of any api service
/// (`FestenaoApiService` or the one of an app built on festenao): the
/// client side of `FormServerHandler`.
class FormApiClient {
  /// The api service used.
  final TkCmsApiServiceBaseV2 apiService;

  /// The project.
  final String projectId;

  /// The data id of the forms in the project ([formDataIdDefault] by
  /// default).
  final String dataId;

  /// The form api of [projectId] through [apiService].
  FormApiClient({
    required this.apiService,
    required this.projectId,
    String? dataId,
  }) : dataId = dataId ?? formDataIdDefault {
    initFormApiBuilders();
  }

  /// The form [formId] of this project.
  FormRef formRef(String formId) =>
      FormRef(projectId: projectId, dataId: dataId, formId: formId);

  /// The definition of an open form (all of it), or of a closed one
  /// (without its questions): for anyone. A draft, or a form that does not
  /// exist, fails with `not-found`.
  Future<ApiFormGetResult> getForm(String formId) =>
      apiService.getApiResult<ApiFormGetResult>(
        ApiRequest(command: apiCommandFormGet)
          ..setQuery(ApiFormGetQuery()..setFormRef(formRef(formId))),
      );

  /// Sends the [answers] of the respondent [uid] (a random id the device
  /// keeps) to the form [formId], played at its version [formVersion] at
  /// [userTimestamp] (the device time). Sent again with the same [uid] and
  /// [userTimestamp], it stays one entry: retry at will.
  ///
  /// With [test] (a writer of the project, signed in), an entry of a
  /// preview.
  ///
  /// The result holds the entry id, or the answers refused when the form
  /// changed meanwhile. A closed form fails with `failed-precondition`.
  Future<ApiFormAddEntryResult> addEntry({
    required String formId,
    required String uid,
    required DateTime userTimestamp,
    required List<CvFormAnswer> answers,
    int? formVersion,
    bool test = false,
  }) => apiService.getApiResult<ApiFormAddEntryResult>(
    ApiRequest(command: apiCommandFormAddEntry)..setQuery(
      ApiFormAddEntryQuery()
        ..setFormRef(formRef(formId))
        ..uid.v = uid
        ..userTimestamp.v = userTimestamp.toUtc().toIso8601String()
        ..formVersion.setValue(formVersion)
        ..answers.v = answers
        ..test.setValue(test ? true : null),
    ),
  );

  /// Reports the form [formId] to the app for [reason] (one of
  /// `formReportReasons`), with an optional [message], as the respondent
  /// [uid] (the id the device keeps): for anyone. A draft, or a form that
  /// does not exist, fails with `not-found`; too many reports from [uid]
  /// with `resource-exhausted`.
  Future<ApiFormReportResult> report({
    required String formId,
    required String uid,
    required String reason,
    String? message,
  }) => apiService.getApiResult<ApiFormReportResult>(
    ApiRequest(command: apiCommandFormReport)..setQuery(
      ApiFormReportQuery()
        ..setFormRef(formRef(formId))
        ..uid.v = uid
        ..reason.v = reason
        ..message.setValue(message),
    ),
  );

  /// The respondent [uid] withdraws their entry [entryId], within a day
  /// (`failed-precondition` after).
  Future<ApiFormDeleteEntryResult> withdrawEntry({
    required String formId,
    required String entryId,
    required String uid,
  }) => _deleteEntry(formId: formId, entryId: entryId, uid: uid);

  /// A writer of the project (signed in) deletes the entry [entryId].
  Future<ApiFormDeleteEntryResult> deleteEntry({
    required String formId,
    required String entryId,
  }) => _deleteEntry(formId: formId, entryId: entryId);

  Future<ApiFormDeleteEntryResult> _deleteEntry({
    required String formId,
    required String entryId,
    String? uid,
  }) => apiService.getApiResult<ApiFormDeleteEntryResult>(
    ApiRequest(command: apiCommandFormDeleteEntry)..setQuery(
      ApiFormDeleteEntryQuery()
        ..setFormRef(formRef(formId))
        ..entryId.v = entryId
        ..uid.setValue(uid),
    ),
  );

  /// The entries (the last first, [limit] at most, only those stored before
  /// [before] when set: the `created` of the last entry of the previous
  /// page) and the summary of the form [formId], for a writer of the
  /// project (signed in).
  Future<ApiFormEntryListResult> getEntries(
    String formId, {
    int? limit,
    String? before,
  }) => apiService.getApiResult<ApiFormEntryListResult>(
    ApiRequest(command: apiCommandFormEntryList)..setQuery(
      ApiFormEntryListQuery()
        ..setFormRef(formRef(formId))
        ..limit.setValue(limit)
        ..before.setValue(before),
    ),
  );

  /// Every entry of the form [formId], the last first, read page by page
  /// ([formEntryListLimitMax] each), for a writer of the project: what an
  /// export holds.
  Future<List<CvFormEntry>> getAllEntries(String formId) async {
    var entries = <CvFormEntry>[];
    String? before;
    while (true) {
      var page =
          (await getEntries(
            formId,
            limit: formEntryListLimitMax,
            before: before,
          )).entries.v ??
          const <CvFormEntry>[];
      entries.addAll(page);
      before = page.isEmpty ? null : page.last.created.v;
      if (page.length < formEntryListLimitMax || before == null) {
        return entries;
      }
    }
  }

  /// The sheet of the form [formId] and the address to share a spreadsheet
  /// with, for a writer of the project.
  Future<ApiFormSheetResult> getSheet(String formId) =>
      apiService.getApiResult<ApiFormSheetResult>(
        ApiRequest(command: apiCommandFormSheetGet)
          ..setQuery(ApiFormSheetGetQuery()..setFormRef(formRef(formId))),
      );

  /// Links the spreadsheet [spreadsheetId] (shared with the server as an
  /// editor) to the form [formId] and writes its answers in [tab]
  /// (`formSheetTabDefault` when null); with [auto], each new entry is
  /// added at once. Null [spreadsheetId] unlinks the one it has. For a
  /// writer of the project.
  ///
  /// Fails with `permission-denied` when the spreadsheet is not shared with
  /// the server, `failed-precondition` when it is linked to another form.
  Future<ApiFormSheetResult> setSheet(
    String formId, {
    required String? spreadsheetId,
    String? tab,
    bool auto = false,
  }) => apiService.getApiResult<ApiFormSheetResult>(
    ApiRequest(command: apiCommandFormSheetSet)..setQuery(
      ApiFormSheetSetQuery()
        ..setFormRef(formRef(formId))
        ..spreadsheetId.setValue(spreadsheetId)
        ..tab.setValue(tab)
        ..auto.setValue(auto ? true : null),
    ),
  );

  /// Writes all the answers of the form [formId] to its sheet again, for a
  /// writer of the project.
  Future<ApiFormSheetResult> syncSheet(String formId) =>
      apiService.getApiResult<ApiFormSheetResult>(
        ApiRequest(command: apiCommandFormSheetSync)
          ..setQuery(ApiFormSheetSyncQuery()..setFormRef(formRef(formId))),
      );
}

/// The reports of the forms of an app ([apiCommandFormReportList],
/// [apiCommandFormReportSet]), for its admins: the app is the one of
/// [apiService].
class FormReportApiClient {
  /// The api service used.
  final TkCmsApiServiceBaseV2 apiService;

  /// The report api through [apiService].
  FormReportApiClient({required this.apiService}) {
    initFormApiBuilders();
  }

  /// [limit] reports ([formReportListLimitDefault] when null), the last
  /// first, those stored [before] a time (the `created` of the last report
  /// of the previous page).
  Future<List<CvFormReport>> getReports({int? limit, String? before}) async =>
      (await apiService.getApiResult<ApiFormReportListResult>(
        ApiRequest(command: apiCommandFormReportList)..setQuery(
          ApiFormReportListQuery()
            ..limit.setValue(limit)
            ..before.setValue(before),
        ),
      )).reports.v ??
      const <CvFormReport>[];

  /// Marks the report [reportId] [handled] (or to handle again); the report
  /// as stored now.
  Future<CvFormReport> setReportHandled(
    String reportId, {
    required bool handled,
  }) async => (await apiService.getApiResult<ApiFormReportSetResult>(
    ApiRequest(command: apiCommandFormReportSet)..setQuery(
      ApiFormReportSetQuery()
        ..reportId.v = reportId
        ..handled.v = handled,
    ),
  )).report.v!;
}
