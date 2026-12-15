import 'package:festenao_form/festenao_form.dart';
import 'package:tkcms_common/tkcms_api.dart';

import 'form_constants.dart';
import 'form_fs_models.dart';
import 'form_sheet_models.dart';

/// The form a query is about.
mixin ApiFormRefMixin implements CvModel {
  /// The project.
  final projectId = CvField<String>('projectId');

  /// The data id of the forms in the project, [formDataIdDefault] when
  /// null.
  final dataId = CvField<String>('dataId');

  /// The form.
  final formId = CvField<String>('formId');

  /// The fields of the mixin.
  CvFields get formRefFields => [projectId, dataId, formId];
}

/// Helpers on the form of a query.
extension ApiFormRefMixinExt on ApiFormRefMixin {
  /// Names the form [ref].
  void setFormRef(FormRef ref) {
    projectId.v = ref.projectId;
    dataId.v = ref.dataId;
    formId.v = ref.formId;
  }
}

/// [apiCommandFormGet] query.
class ApiFormGetQuery extends ApiQuery with ApiFormRefMixin {
  @override
  CvFields get fields => formRefFields;
}

/// [apiCommandFormGet] result.
class ApiFormGetResult extends ApiResult {
  /// Whether the form takes entries now: open, and within its schedule.
  final open = CvField<bool>('open');

  /// The definition: all of it when [open], without its questions
  /// otherwise (its texts, its status and its schedule, to say it is closed
  /// or when it opens).
  final form = CvModelField<CvFormDefinition>('form');

  @override
  CvFields get fields => [open, form];
}

/// [apiCommandFormAddEntry] query.
class ApiFormAddEntryQuery extends ApiQuery with ApiFormRefMixin {
  /// The respondent id: a random id the device keeps. Whoever holds it may
  /// withdraw the entry for a day.
  final uid = CvField<String>('uid');

  /// When the form was answered, on the device (ISO 8601). The same [uid]
  /// and time sent again are the same entry.
  final userTimestamp = CvField<String>('userTimestamp');

  /// The version of the form that was played.
  final formVersion = CvField<int>('formVersion');

  /// The answers.
  final answers = CvModelListField<CvFormAnswer>('answers');

  /// An entry of the preview of an editor (a writer of the project, signed
  /// in): accepted whatever the status of the form, out of its summary.
  final test = CvField<bool>('test');

  @override
  CvFields get fields => [
    ...formRefFields,
    uid,
    userTimestamp,
    formVersion,
    answers,
    test,
  ];
}

/// Why an answer was refused, in the api (`FormAnswerError`).
class CvFormAnswerError extends CvModelBase {
  /// The question.
  final questionId = CvField<String>('questionId');

  /// One of the `formAnswerError*` codes.
  final code = CvField<String>('code');

  /// The bound not respected, when the code has one.
  final limit = CvField<int>('limit');

  /// The day not respected (`yyyy-MM-dd`), when the code has one.
  final dateLimit = CvField<String>('dateLimit');

  @override
  CvFields get fields => [questionId, code, limit, dateLimit];
}

/// Conversions of an answer error.
extension CvFormAnswerErrorExt on CvFormAnswerError {
  /// The error of the forms core.
  FormAnswerError toFormAnswerError() => FormAnswerError(
    questionId: questionId.v ?? '',
    code: code.v ?? '',
    limit: limit.v,
    dateLimit: dateLimit.v,
  );
}

/// The api form of an answer error.
CvFormAnswerError formAnswerErrorToApi(FormAnswerError error) =>
    CvFormAnswerError()
      ..questionId.v = error.questionId
      ..code.v = error.code
      ..limit.setValue(error.limit)
      ..dateLimit.setValue(error.dateLimit);

/// [apiCommandFormAddEntry] result: an entry stored ([entryId]), or the
/// answers refused ([errors]).
class ApiFormAddEntryResult extends ApiResult {
  /// The id of the entry stored, the same one when it is sent again; null
  /// when the answers were refused.
  final entryId = CvField<String>('entryId');

  /// The version of the form the answers were checked against: another one
  /// than the version played means the form changed meanwhile.
  final formVersion = CvField<int>('formVersion');

  /// The answers refused, nothing stored: the form changed since it was
  /// read (a question now required), read it again and ask what is missing.
  final errors = CvModelListField<CvFormAnswerError>('errors');

  @override
  CvFields get fields => [entryId, formVersion, errors];
}

/// Helpers on the result of an entry.
extension ApiFormAddEntryResultExt on ApiFormAddEntryResult {
  /// Whether the entry was stored.
  bool get isStored => entryId.v != null;

  /// The answers refused, by question id.
  Map<String, FormAnswerError> get errorsByQuestionId => {
    for (var error in errors.v ?? const <CvFormAnswerError>[])
      ?error.questionId.v: error.toFormAnswerError(),
  };
}

/// [apiCommandFormDeleteEntry] query: with [uid], someone withdraws their
/// entry; without, a writer of the project deletes one.
class ApiFormDeleteEntryQuery extends ApiQuery with ApiFormRefMixin {
  /// The entry.
  final entryId = CvField<String>('entryId');

  /// The respondent id the entry was sent with.
  final uid = CvField<String>('uid');

  @override
  CvFields get fields => [...formRefFields, entryId, uid];
}

/// [apiCommandFormDeleteEntry] result.
class ApiFormDeleteEntryResult extends ApiResult {
  /// The entry deleted.
  final entryId = CvField<String>('entryId');

  @override
  CvFields get fields => [entryId];
}

/// [apiCommandFormReport] query: someone (their respondent id [uid])
/// reports a form to the app for a reason of [formReportReasons], with an
/// optional [message].
class ApiFormReportQuery extends ApiQuery with ApiFormRefMixin {
  /// The respondent id of the device reporting.
  final uid = CvField<String>('uid');

  /// One of [formReportReasons].
  final reason = CvField<String>('reason');

  /// What the reporter adds, [formReportMessageMaxLength] characters at
  /// most.
  final message = CvField<String>('message');

  @override
  CvFields get fields => [...formRefFields, uid, reason, message];
}

/// [apiCommandFormReport] result.
class ApiFormReportResult extends ApiResult {
  /// The report stored.
  final reportId = CvField<String>('reportId');

  @override
  CvFields get fields => [reportId];
}

/// [apiCommandFormReportList] query: the reports of the app of the
/// request.
class ApiFormReportListQuery extends ApiQuery {
  /// The most reports wanted, [formReportListLimitDefault] when null,
  /// [formReportListLimitMax] at most.
  final limit = CvField<int>('limit');

  /// Only the reports stored before this time (ISO 8601): the `created` of
  /// the last report of the previous page.
  final before = CvField<String>('before');

  @override
  CvFields get fields => [limit, before];
}

/// [apiCommandFormReportList] result.
class ApiFormReportListResult extends ApiResult {
  /// The reports, the last stored first.
  final reports = CvModelListField<CvFormReport>('reports');

  @override
  CvFields get fields => [reports];
}

/// [apiCommandFormReportSet] query: marks the report [reportId] handled or
/// not.
class ApiFormReportSetQuery extends ApiQuery {
  /// The report.
  final reportId = CvField<String>('reportId');

  /// Handled (true) or to handle again (false).
  final handled = CvField<bool>('handled');

  @override
  CvFields get fields => [reportId, handled];
}

/// [apiCommandFormReportSet] result.
class ApiFormReportSetResult extends ApiResult {
  /// The report as stored now.
  final report = CvModelField<CvFormReport>('report');

  @override
  CvFields get fields => [report];
}

/// [apiCommandFormEntryList] query.
class ApiFormEntryListQuery extends ApiQuery with ApiFormRefMixin {
  /// The most entries wanted, [formEntryListLimitDefault] when null,
  /// [formEntryListLimitMax] at most.
  final limit = CvField<int>('limit');

  /// Only the entries stored before this time (ISO 8601): the `created` of
  /// the last entry of the previous page.
  final before = CvField<String>('before');

  @override
  CvFields get fields => [...formRefFields, limit, before];
}

/// [apiCommandFormEntryList] result.
class ApiFormEntryListResult extends ApiResult {
  /// The entries, the last stored first, the test ones among them.
  final entries = CvModelListField<CvFormEntry>('entries');

  /// The summary, null before the first entry.
  final summary = CvModelField<CvFormSummary>('summary');

  @override
  CvFields get fields => [entries, summary];
}

/// [apiCommandFormSheetGet] query.
class ApiFormSheetGetQuery extends ApiQuery with ApiFormRefMixin {
  @override
  CvFields get fields => formRefFields;
}

/// [apiCommandFormSheetSet] query: links the spreadsheet [spreadsheetId]
/// to the form, or unlinks the one it has when null.
class ApiFormSheetSetQuery extends ApiQuery with ApiFormRefMixin {
  /// The spreadsheet, shared with the server as an editor; null to unlink.
  final spreadsheetId = CvField<String>('spreadsheetId');

  /// The tab the answers are written to, created when missing and
  /// rewritten at each sync; `formSheetTabDefault` of the language of the
  /// form when null.
  final tab = CvField<String>('tab');

  /// Whether each new entry is added to the tab when it is stored.
  final auto = CvField<bool>('auto');

  @override
  CvFields get fields => [...formRefFields, spreadsheetId, tab, auto];
}

/// [apiCommandFormSheetSync] query.
class ApiFormSheetSyncQuery extends ApiQuery with ApiFormRefMixin {
  @override
  CvFields get fields => formRefFields;
}

/// The result of the sheet commands: the sheet of the form, and what an
/// organizer needs to link one.
class ApiFormSheetResult extends ApiResult {
  /// Whether the server can write sheets at all.
  final available = CvField<bool>('available');

  /// The address to share a spreadsheet with, as an editor.
  final shareWith = CvField<String>('shareWith');

  /// The sheet of the form, null when it has none.
  final sheet = CvModelField<CvFormSheet>('sheet');

  @override
  CvFields get fields => [available, shareWith, sheet];
}

var _buildersInitialized = false;

/// Registers the form api models (idempotent).
void initFormApiBuilders() {
  if (_buildersInitialized) {
    return;
  }
  _buildersInitialized = true;
  initTkCmsApiBuilders();
  initFormFsBuilders();
  initFormSheetBuilders();
  cvAddConstructors([
    ApiFormGetQuery.new,
    ApiFormGetResult.new,
    ApiFormAddEntryQuery.new,
    CvFormAnswerError.new,
    ApiFormAddEntryResult.new,
    ApiFormDeleteEntryQuery.new,
    ApiFormDeleteEntryResult.new,
    ApiFormReportQuery.new,
    ApiFormReportResult.new,
    CvFormReport.new,
    ApiFormReportListQuery.new,
    ApiFormReportListResult.new,
    ApiFormReportSetQuery.new,
    ApiFormReportSetResult.new,
    ApiFormEntryListQuery.new,
    ApiFormEntryListResult.new,
    ApiFormSheetGetQuery.new,
    ApiFormSheetSetQuery.new,
    ApiFormSheetSyncQuery.new,
    ApiFormSheetResult.new,
  ]);
}
