/// Forms (tkform) as the data of a festenao project.
///
/// - [SdbForm] and [FormCatalogSdb]: the stored form (its definition, a
///   `CvFormDefinitionMixin`) and the forms of a project database, synced
///   as the rest of its data ([formStoreSchema], [formOpenDatabaseOptions]);
/// - [FormFirestoreDatabase]: on the server, the definition of a form read
///   in the synced tree of its project, and its results ([FsFormEntry],
///   [FsFormSummary]) in a collection no rule opens;
/// - [FormServerHandler] and [FormApiClient]: the api, [apiCommandFormGet],
///   [apiCommandFormAddEntry], [apiCommandFormDeleteEntry] for anyone and
///   [apiCommandFormEntryList] for the writers of the project;
/// - the Google sheet of a form ([FormSheetService], [FsFormSheet]): a
///   spreadsheet its organizer shared with the server, written by
///   [apiCommandFormSheetSet] and [apiCommandFormSheetSync], and at each
///   new entry when asked.
///
/// The definition itself, its validation and the player controller are in
/// `package:festenao_form/festenao_form.dart`.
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
        formEntryCollectionId,
        formExportCollectionId,
        formSheetAutoTimeout,
        formSheetDocumentId,
        formSpreadsheetLinkCollectionId,
        formEntryKeyMaxLength,
        formEntryListLimitDefault,
        formEntryListLimitMax,
        formEntryRateMax,
        formEntryRateWindow,
        formEntryWithdrawDelay,
        formReportCollectionId,
        formReportListLimitDefault,
        formReportListLimitMax,
        formReportMessageMaxLength,
        formReportRateMax,
        formReportRateWindow,
        formReportReasonOffensive,
        formReportReasonOther,
        formReportReasonScam,
        formReportReasonSpam,
        formReportReasons,
        formResultCollectionId,
        formStoreName;
export 'src/form_firestore_database.dart'
    show
        FormEntryDeleteResult,
        FormEntryPutResult,
        FormFirestoreDatabase,
        festenaoProjectFormRootDocument,
        formEntryId;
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
        FsFormEntry,
        FsFormReport,
        FsFormSummary,
        formEntryToApi,
        formReportToApi,
        formSummaryApply,
        formSummaryRebuild,
        formSummaryReplace,
        formSummaryToApi,
        initFormFsBuilders;
export 'src/form_sdb.dart'
    show
        FormCatalogSdb,
        SdbForm,
        formOpenDatabaseOptions,
        formStore,
        formStoreSchema,
        initFormSdbBuilders,
        sdbFormModel;
export 'src/form_server_handler.dart'
    show
        FormIsAppAdmin,
        FormRateLimiter,
        FormRequireProjectWriter,
        FormServerHandler,
        FormServerHandlerOptions;
export 'src/form_sheet.dart'
    show
        FormSheetException,
        FormSheetMemorySpreadsheet,
        FormSheetService,
        FormSheetServiceMemory,
        FormSpreadsheetInfo,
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
        FsFormSheet,
        FsFormSpreadsheetLink,
        formSheetColumnsFromExport,
        formSheetToApi,
        initFormSheetBuilders;
