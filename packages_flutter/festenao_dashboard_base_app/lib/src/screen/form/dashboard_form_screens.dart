import 'package:festenao_dashboard_base_app/src/provider/form_providers.dart';
import 'package:festenao_dashboard_base_app/src/provider/route_scope_providers.dart';
import 'package:festenao_dashboard_base_app/src/router/dashboard_route_paths.dart';
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:festenao_form_flutter/festenao_form_flutter.dart';
import 'package:festenao_navigator_flutter/festenao_navigator_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Builds [builder] once the forms of the current project are open, a
/// progress (or the error) before.
class _FormCatalogScope extends ConsumerWidget {
  final Widget Function(BuildContext context, FormCatalogSdb catalog) builder;
  final RoutePathDef upPath;

  const _FormCatalogScope({required this.builder, required this.upPath});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var projectId = ref.watch<String>(currentProjectIdProvider);
    var catalog = ref.watch(formCatalogProvider(projectId));
    return catalog.when(
      data: (catalog) => builder(context, catalog),
      error: (error, _) => Scaffold(
        appBar: AppBar(leading: RouteUpBackButton(upPath: upPath)),
        body: Center(child: Text('$error')),
      ),
      loading: () => Scaffold(
        appBar: AppBar(leading: RouteUpBackButton(upPath: upPath)),
        body: const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

/// The forms of the current project ([currentProjectIdProvider]): a row
/// opens the form ([formPath]).
class DashboardFormsScreen extends StatelessWidget {
  /// The forms of the project of the location.
  const DashboardFormsScreen({super.key});

  @override
  Widget build(BuildContext context) => _FormCatalogScope(
    upPath: dashboardProjectPath,
    builder: (context, catalog) => FormsScreen(
      catalog: catalog,
      leading: RouteUpBackButton(upPath: dashboardProjectPath),
      onOpen: (context, formId) => context.pushPath(
        formPath,
        parameters: {DashboardRouteParams.formId: formId},
      ),
    ),
  );
}

/// One form of the current project, read first; its answers when the app
/// has an api service ([formApiClientProvider]).
class DashboardFormScreen extends ConsumerWidget {
  /// The form.
  final String formId;

  /// The form [formId] of the project of the location.
  const DashboardFormScreen({super.key, required this.formId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var projectId = ref.watch<String>(currentProjectIdProvider);
    var apiClient = ref.watch(formApiClientProvider(projectId));
    return _FormCatalogScope(
      upPath: formsHomePath,
      builder: (context, catalog) => FormScreen(
        catalog: catalog,
        formId: formId,
        apiClient: apiClient,
        leading: RouteUpBackButton(upPath: formsHomePath),
        onDeleted: () => context.goPath(formsHomePath),
      ),
    );
  }
}
