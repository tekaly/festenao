/// The page of the forms in the browser: its server read from the `<meta>`
/// tags its build wrote (none: the demo forms), the respondent id, the
/// forms read and the answers not sent yet kept in the local storage, the
/// urls of the path strategy (`<project>/<form>` below the `<base href>` of
/// the page, `/f/`).
library;

import 'package:festenao_form_player/festenao_form_player.dart';
import 'package:funi_ui_jaspr/funi_ui_jaspr.dart';
import 'package:tekartik_http_browser/http_client_browser.dart';
import 'package:tekartik_prefs_browser/prefs_light.dart';
import 'package:universal_web/web.dart' as web;

/// Where the page keeps the respondent id.
const _respondentStorageKey = 'festenao_form.respondent';

/// The prefs of the forms and the answers not sent yet: the local storage
/// entries `festenao_form/<key>`.
const _localPrefsName = 'festenao_form';

/// The content of the `<meta name="[name]">` of the page.
String? _meta(String name) =>
    web.document.querySelector('meta[name="$name"]')?.getAttribute('content');

/// The respondent id kept by the browser, a new one kept the first time.
String _respondentId() {
  try {
    var kept = web.window.localStorage.getItem(_respondentStorageKey);
    if (formPlayerIsRespondentId(kept)) {
      return kept!;
    }
    var id = formPlayerNewRespondentId();
    web.window.localStorage.setItem(_respondentStorageKey, id);
    return id;
  } catch (_) {
    // No storage (a private window may refuse it): one for this visit.
    return formPlayerNewRespondentId();
  }
}

void main() {
  var config = FormPlayerConfig.fromMeta(_meta);
  var api = config == null
      ? FormPlayerApiDemo()
      : FormPlayerApiClient(
          config: config,
          httpClientFactory: httpClientFactoryBrowser,
        );
  // Until a form gives its name: the title of the html (its build).
  var title = web.document.title;
  funiUiJaspr.runApp(
    FormPlayerApp(
      api: api,
      respondentId: _respondentId(),
      local: switch (getPrefsLightBrowserOrNull(name: _localPrefsName)) {
        var prefs? => FormPlayerLocal(prefs.kvStore),
        null => null,
      },
      title: title.isEmpty ? 'Formulaire' : title,
      siteName: config?.siteName,
      adminUriTemplate: config?.adminUriTemplate,
    ),
    urlStrategy: FuniUrlStrategy.path,
  );
}
