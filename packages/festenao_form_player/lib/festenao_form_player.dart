/// The public page of a festenao form, written with funi widgets: the
/// same app in an html page (jaspr) and in Flutter.
///
/// - [FormPlayerApp]: `/f/<projectId>/<formId>` read through a
///   [FormPlayerApi], played, sent;
/// - [FormPlayerApiClient]: the form api of a festenao server over http,
///   configured by the page ([FormPlayerConfig], its `<meta>` tags);
///   [FormPlayerApiDemo]: the demo forms in memory, without a server;
/// - [FormPlayerLocal]: what the page keeps on the device, the forms read
///   and the answers not sent yet ([FormPlayerPendingEntry]);
/// - [FormPlayerRoute]: the urls of the page.
library;

export 'src/form_player_api.dart'
    show
        FormPlayerApi,
        FormPlayerApiClient,
        FormPlayerApiDemo,
        FormPlayerClosedException,
        FormPlayerNotFoundException,
        formPlayerDemoClosedFormId,
        formPlayerDemoFormId,
        formPlayerDemoFormIds,
        formPlayerDemoPageFormId,
        formPlayerDemoProjectId;
export 'src/form_player_app.dart'
    show FormPlayerApp, formPlayerMaxWidth, formPlayerSeedColor;
export 'src/form_player_config.dart'
    show
        FormPlayerConfig,
        formPlayerMetaApi,
        formPlayerMetaApp,
        formPlayerMetaDataId,
        formPlayerPageHtml;
export 'src/form_player_local.dart'
    show
        FormPlayerLocal,
        FormPlayerPendingEntry,
        FormPlayerPendingEntryExt,
        FormPlayerSendResult,
        FormPlayerSendStatus;
export 'src/form_player_page_strings.dart' show FormPlayerPageStrings;
export 'src/form_player_respondent.dart'
    show
        formPlayerIsRespondentId,
        formPlayerNewRespondentId,
        formPlayerRespondentIdLength;
export 'src/form_player_route.dart' show FormPlayerRoute, FormPlayerRouteParser;
