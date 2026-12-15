/// The client side of the forms of a festenao project: the form api
/// ([FormApiClient], its queries and results, the entries and the summary
/// it returns), without the server and its Firestore database.
///
/// Nothing here imports `dart:io`, even indirectly: a web page compiles it
/// (a jaspr page refuses a module reaching `dart:io`). The whole package,
/// the server included, is `festenao_form_common.dart`.
library;

export 'src/form_api_client.dart' show FormApiClient, FormReportApiClient;
export 'src/form_api_models.dart'
    show
        ApiFormAddEntryQuery,
        ApiFormAddEntryResult,
        ApiFormAddEntryResultExt,
        ApiFormDeleteEntryQuery,
        ApiFormDeleteEntryResult,
        ApiFormEntryListQuery,
        ApiFormEntryListResult,
        ApiFormGetQuery,
        ApiFormGetResult,
        ApiFormRefMixin,
        ApiFormRefMixinExt,
        ApiFormReportListQuery,
        ApiFormReportListResult,
        ApiFormReportQuery,
        ApiFormReportResult,
        ApiFormReportSetQuery,
        ApiFormReportSetResult,
        ApiFormSheetGetQuery,
        ApiFormSheetResult,
        ApiFormSheetSetQuery,
        ApiFormSheetSyncQuery,
        CvFormAnswerError,
        CvFormAnswerErrorExt,
        formAnswerErrorToApi,
        initFormApiBuilders;
export 'src/form_constants.dart'
    show
        apiCommandFormAddEntry,
        apiCommandFormDeleteEntry,
        apiCommandFormEntryList,
        apiCommandFormGet,
        apiCommandFormReport,
        apiCommandFormReportList,
        apiCommandFormReportSet,
        apiCommandFormSheetGet,
        apiCommandFormSheetSet,
        apiCommandFormSheetSync,
        formDataIdDefault,
        formEntryKeyMaxLength,
        formEntryListLimitDefault,
        formEntryListLimitMax,
        formEntryWithdrawDelay,
        formReportListLimitDefault,
        formReportListLimitMax,
        formReportMessageMaxLength,
        formReportReasonOffensive,
        formReportReasonOther,
        formReportReasonScam,
        formReportReasonSpam,
        formReportReasons;
export 'src/form_fs_models.dart'
    show
        CvFormEntry,
        CvFormQuestionSummary,
        CvFormQuestionSummaryExt,
        CvFormReport,
        CvFormSummary,
        FormEntryMixin,
        FormEntryMixinExt,
        FormRef,
        FormSummaryMixin,
        formSummaryApply;
export 'src/form_sheet.dart'
    show
        formIsValidSpreadsheetId,
        formSheetTabDefault,
        formSheetTabMaxLength,
        formSpreadsheetIdFromText,
        formSpreadsheetUri;
export 'src/form_sheet_models.dart'
    show
        CvFormSheet,
        CvFormSheetColumn,
        FormSheetMixin,
        FormSheetMixinExt,
        initFormSheetBuilders;
