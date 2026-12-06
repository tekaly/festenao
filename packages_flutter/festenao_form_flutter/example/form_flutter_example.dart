// The example of skills/festenao-form-flutter/SKILL.md.
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:festenao_form_flutter/festenao_form_flutter.dart';
import 'package:material_ui/material_ui.dart';

/// The forms of a project, opened on a form read first.
Widget formsHome(FormCatalogSdb catalog, FormApiClient? apiClient) =>
    FormsScreen(
      catalog: catalog,
      onOpen: (context, formId) => Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (context) => FormScreen(
            catalog: catalog,
            formId: formId,
            apiClient: apiClient,
          ),
        ),
      ),
    );
