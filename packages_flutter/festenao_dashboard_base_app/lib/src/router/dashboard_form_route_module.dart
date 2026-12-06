import 'package:festenao_dashboard_base_app/src/router/dashboard_route_paths.dart';
import 'package:festenao_dashboard_base_app/src/router/dashboard_route_scope.dart';
import 'package:festenao_dashboard_base_app/src/screen/form/dashboard_form_screens.dart';
import 'package:festenao_navigator_flutter/festenao_navigator_flutter.dart';

/// The forms of a project (tkform): their list and a form read, edited,
/// previewed and its answers, mounted under [dashboardProjectPath].
///
/// The screens read the project id from the scope their route builds and
/// the form id from the location; the editor is pushed on top, without a
/// location of its own.
class DashboardFormRouteModule implements NestedFeatureRouteModule {
  @override
  String get moduleId => 'dashboard_form';

  @override
  String get parentRouteName => dashboardProjectPath.name!;

  @override
  List<RouteBase> get routes => [
    formsHomePath.goRoute(
      builder: (context, state) =>
          dashboardProjectScope(state, child: const DashboardFormsScreen()),
      routes: [
        formPath.goRoute(
          builder: (context, state) => dashboardProjectScope(
            state,
            child: DashboardFormScreen(
              formId: state.pathParameter(DashboardRouteParams.formId),
            ),
          ),
        ),
      ],
    ),
  ];
}
