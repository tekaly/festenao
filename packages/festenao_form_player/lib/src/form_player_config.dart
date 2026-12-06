import 'dart:convert';

/// The name of the `<meta>` of the page giving the url of the api of the
/// server (its http `command` function).
const formPlayerMetaApi = 'festenao-form-api';

/// The name of the `<meta>` of the page giving the app id the server
/// serves (the app of the projects of its forms, for its flavor).
const formPlayerMetaApp = 'festenao-form-app';

/// The name of the `<meta>` of the page giving the data id of the forms in
/// a project, when not `form` (Festen Orga keeps them in `orga`).
const formPlayerMetaDataId = 'festenao-form-data-id';

/// The server of a page: written in the page by its build (the `<meta>`
/// tags [formPlayerMetaApi], [formPlayerMetaApp], [formPlayerMetaDataId]),
/// so one build is deployed for any server. Never read from the url of the
/// page: a link could otherwise send the answers elsewhere.
class FormPlayerConfig {
  /// The url of the api of the server (its http `command` function).
  final Uri apiUri;

  /// The app id the server serves.
  final String app;

  /// The data id of the forms in a project, `form` when null.
  final String? dataId;

  /// The server at [apiUri] serving [app].
  const FormPlayerConfig({
    required this.apiUri,
    required this.app,
    this.dataId,
  });

  /// The config of a page whose `<meta>` content [meta] reads by name; null
  /// when the page has none (the demo then), or an incomplete one.
  static FormPlayerConfig? fromMeta(String? Function(String name) meta) {
    String? read(String name) {
      var value = meta(name)?.trim();
      return (value == null || value.isEmpty) ? null : value;
    }

    var api = read(formPlayerMetaApi);
    var app = read(formPlayerMetaApp);
    var apiUri = api == null ? null : Uri.tryParse(api);
    if (apiUri == null || app == null || !apiUri.hasScheme) {
      return null;
    }
    return FormPlayerConfig(
      apiUri: apiUri,
      app: app,
      dataId: read(formPlayerMetaDataId),
    );
  }

  /// The `<meta>` tags of this config, by name.
  Map<String, String> get metas => {
    formPlayerMetaApi: apiUri.toString(),
    formPlayerMetaApp: app,
    formPlayerMetaDataId: ?dataId,
  };

  @override
  String toString() => 'FormPlayerConfig($apiUri, $app, $dataId)';
}

final _baseHrefTag = RegExp(r'<base href="[^"]*">');
final _configMetaTag = RegExp(
  r'\n?[ \t]*<meta name="festenao-form-[^"]*" content="[^"]*">',
);

/// [html], the `index.html` of the page, with the `<meta>` tags of [config]
/// at the end of its head (those it had removed), and its `<base href>` set
/// to [baseHref]: the folder the page is served from, `/` or `/forms/`
/// (an [ArgumentError] when it does not start and end with a `/`). What a
/// build of the page writes for its server and its host.
String formPlayerPageHtml(
  String html, {
  FormPlayerConfig? config,
  String? baseHref,
}) {
  const escape = HtmlEscape(HtmlEscapeMode.attribute);
  if (baseHref != null) {
    if (!baseHref.startsWith('/') || !baseHref.endsWith('/')) {
      throw ArgumentError.value(baseHref, 'baseHref', 'not /<folder>/');
    }
    var tag = '<base href="${escape.convert(baseHref)}">';
    html = _baseHrefTag.hasMatch(html)
        ? html.replaceFirst(_baseHrefTag, tag)
        : html.replaceFirst('<head>', '<head>\n  $tag');
  }
  if (config != null) {
    html = html.replaceAll(_configMetaTag, '');
    var metas = [
      for (var MapEntry(:key, :value) in config.metas.entries)
        '  <meta name="$key" content="${escape.convert(value)}">',
    ].join('\n');
    html = html.replaceFirst('</head>', '$metas\n</head>');
  }
  return html;
}
