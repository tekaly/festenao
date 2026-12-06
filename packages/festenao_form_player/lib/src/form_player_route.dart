import 'package:funi_ui/funi_ui_material.dart';

/// Where the page is: the form [formId] of the project [projectId]
/// (`<projectId>/<formId>` in the folder of the page, its `<base href>`:
/// `/f/<projectId>/<formId>` on its hosts), or no form (any other path).
class FormPlayerRoute {
  /// The project of the form, null when no form.
  final String? projectId;

  /// The form, null when no form.
  final String? formId;

  /// No form: the url leads nowhere.
  const FormPlayerRoute.none() : projectId = null, formId = null;

  /// The form [formId] of the project [projectId].
  const FormPlayerRoute.form(String this.projectId, String this.formId);

  /// The route of the path of [uri] in the folder of the page:
  /// `/<projectId>/<formId>` (a trailing slash allowed), else none. The ids
  /// are decoded (`%2F` is a `/` of an id).
  factory FormPlayerRoute.fromUri(Uri uri) {
    var segments = uri.pathSegments.where((segment) => segment.isNotEmpty);
    return switch (segments.toList()) {
      [var projectId, var formId] => FormPlayerRoute.form(projectId, formId),
      _ => const FormPlayerRoute.none(),
    };
  }

  /// Whether a form is named.
  bool get isForm => formId != null;

  /// The path of the route in the folder of the page:
  /// `/<projectId>/<formId>` (each id encoded), or `/`.
  Uri get uri =>
      isForm ? Uri(pathSegments: ['', projectId!, formId!]) : Uri(path: '/');

  @override
  bool operator ==(Object other) =>
      other is FormPlayerRoute &&
      other.projectId == projectId &&
      other.formId == formId;

  @override
  int get hashCode => Object.hash(projectId, formId);

  @override
  String toString() => 'FormPlayerRoute($uri)';
}

/// Reads the route in the url of the page. The page never changes its url:
/// it is read only ([restoreRouteInformation] leaves it as it is, its query
/// included).
class FormPlayerRouteParser extends RouteInformationParser<FormPlayerRoute> {
  /// The parser of the page.
  const FormPlayerRouteParser();

  @override
  Future<FormPlayerRoute> parseRouteInformation(
    RouteInformation routeInformation,
  ) => SynchronousFuture(FormPlayerRoute.fromUri(routeInformation.uri));
}
