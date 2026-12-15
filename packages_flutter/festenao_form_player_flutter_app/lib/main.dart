/// The page of the forms run by Flutter, to develop and debug it: its
/// server given by `--dart-define`s, the demo forms without them.
///
/// ```sh
/// flutter run -d linux \
///     --dart-define=FESTENAO_FORM_API=<url of the command function> \
///     --dart-define=FESTENAO_FORM_APP=<app> \
///     [--dart-define=FESTENAO_FORM_DATA_ID=<id>] [--route /<project>/<form>]
/// ```
///
/// The about screen of a form: `FESTENAO_FORM_SITE_NAME` (the name of the
/// app hosting the forms), `FESTENAO_FORM_ADMIN` (the url where the
/// organizer manages a form, `{project}` and `{form}` standing for its ids).
///
/// A form is at `<project>/<form>` in the folder of the page: `--route` on
/// a desktop, the path below the `--base-href` on the web (`/f/` on the
/// hosts of the page).
library;

import 'package:festenao_form_player/festenao_form_player.dart';
import 'package:funi_ui_flutter/funi_ui_flutter.dart';
import 'package:tekartik_app_http/app_http.dart';

/// The url of the api of the server, its app, the data id of its forms;
/// the name of the app and the organizer's link of the about screen.
const _defines = {
  formPlayerMetaApi: String.fromEnvironment('FESTENAO_FORM_API'),
  formPlayerMetaApp: String.fromEnvironment('FESTENAO_FORM_APP'),
  formPlayerMetaDataId: String.fromEnvironment('FESTENAO_FORM_DATA_ID'),
  formPlayerMetaSiteName: String.fromEnvironment('FESTENAO_FORM_SITE_NAME'),
  formPlayerMetaAdmin: String.fromEnvironment('FESTENAO_FORM_ADMIN'),
};

void main() {
  var config = FormPlayerConfig.fromMeta((name) => _defines[name]);
  var api = config == null
      ? FormPlayerApiDemo()
      : FormPlayerApiClient(
          config: config,
          httpClientFactory: httpClientFactoryUniversal,
        );
  // A respondent per run: the page shipped keeps its own in the browser.
  funiUiFlutter.runApp(
    FormPlayerApp(
      api: api,
      respondentId: formPlayerNewRespondentId(),
      siteName: config?.siteName,
      adminUriTemplate: config?.adminUriTemplate,
    ),
    urlStrategy: FuniUrlStrategy.path,
  );
}
