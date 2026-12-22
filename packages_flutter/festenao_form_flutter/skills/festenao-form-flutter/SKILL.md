---
name: festenao-form-flutter
description: >-
  Use when a Flutter app shows, edits or plays the forms (tkform) of a
  festenao project with festenao_form_flutter: FormsScreen (the list),
  FormScreen (a form read first: questions, settings, answers, preview,
  open and close), FormEditScreen / showFormEditor and
  FormQuestionEditScreen (the editor: types, choices, bounds, "show if"
  conditions, ids), FormResultsView (summary and entries through
  FormApiClient, a lazy list read page by page, the csv export
  formResultsCsv, the Google sheet card FormSheetView), FormReportsView (the
  reports of the forms of an app, for its admins), FormPlayerWidget and FormQuestionsWidget (the funi player
  hosted in Flutter), showFormPreview, FormBuilderStrings (en/fr), the id
  helpers (formBuilderNewId...), and the dashboard module
  DashboardFormRouteModule. Not the model nor the server: see
  festenao-form and festenao-form-common.
---

# Forms in a Flutter app (festenao_form_flutter)

The screens of the forms of a project: read first, editing is an action.
They work on a `FormCatalogSdb` (festenao_form_common: the forms of a
synced project database) and, for the answers, a `FormApiClient`.

## Guidelines

* Dependency (git, not on pub.dev), then
  `import 'package:festenao_form_flutter/festenao_form_flutter.dart';`.
  The app is built with `package:material_ui/material_ui.dart` (its
  `MaterialApp` and `Theme`): the hosted funi player reads that theme.
* **In the festenao dashboard** nothing is to write:
  `dashboardBaseRouteModules()` includes `DashboardFormRouteModule`
  (`/project/:project_id/form`, `formsHomePath`, and `.../form/:form_id`,
  `formPath`), the project home shows *Forms* when the project has the
  `form` module (`dashboardModuleForm`, all modules when the list is
  null). `formCatalogProvider(projectId)` opens the `form` data id of the
  project through the content cache (synced, closed with the others);
  `formApiServiceProvider` (the global festenao api service by default)
  gives the answers, none without it.
* **Elsewhere:** `FormsScreen(catalog:, onOpen: (context, formId) => ...)`
  then `FormScreen(catalog:, formId:, apiClient:, leading:, onDeleted:)`.
  A row opens the read view; the pencil of a row and the *Edit* action
  open `FormEditScreen` (`showFormEditor(context, catalog:, formId:,
  initialTab:)` pushes it and returns the id once saved). A new form opens
  its editor on the settings, then its read view.
* **An app routing the editor** (its own urls, FormSpot's `/new-form`,
  `/form/<id>/edit?tab=settings`): `FormsScreen(onCreate:, onEdit:)`,
  `FormScreen(onEdit: (context, tab) => ...)` (0 the questions, 1 the
  settings) and `FormEditScreen(onSaved: (context, formId) => ...)`
  replace the push and the pop; null, the screens push as above. The
  question editor and the preview stay pushed (a part of the edit).
* The editor works on a copy: *Save* writes the whole definition at once
  (`FormCatalogSdb.setFormDefinition`, one new version when something
  changed), leaving with changes asks first. An open form is not saved
  with issues (`formDefinitionIssues`): it shows them; a draft may be.
  Once a form was opened, the id and the type of its existing questions
  are locked (its entries hold them).
* Ids: a new question or choice gets one from its text
  (`formBuilderNewId`: `Votre moyen de transport ?` gives
  `votre_moyen_de_transport`, unique, always valid), editable under
  *Advanced* until the form opens; a choice keeps its id when its text
  changes.
* Conditions ("show if") only look at earlier questions that have an
  answer (`formBuilderConditionSources`): pick the question, then its
  choices (or yes/no; none means any answer). Several conditions: any of
  them shows the question. A condition whose question or choice was deleted
  is shown as broken and *OK* refused until it is fixed or removed, never
  widened to any answer.
* Preview: `showFormPreview(context, form)` plays the form in a dialog,
  nothing sent. `FormPlayerWidget(controller:, onSend:)` is the whole
  player (start, questions, send, thank you); `FormQuestionsWidget
  (controller:)` only the questions that show, for a screen with its own
  send button (a registration): `controller.validate()` then
  `controller.entryAnswers`.
* Answers: `FormResultsView(apiClient:, formId:, form:)` is the third tab
  of `FormScreen` when it has an api client; a writer of the project reads
  them, test answers hidden behind a switch, an answer can be deleted (the
  dialog says when the linked sheet keeps its row until written again).
  The answers are a lazy list (`tekartik_app_list_view_flutter`
  `SliverLazyList` under the summary), read from `form/entry_list` 100 at a
  time as it scrolls, so a form of thousands of answers shows them all:
  `FormCursorPager` (internal) serves the offset and limit of the list from
  the `before` cursor of the api. The lazy list rebuilds its items only
  when its controller changes: a change outside it reloads the list, or
  the item listens to it itself (`FormReportsView` marks a report through
  a `ValueNotifier`).
* Reports: `FormReportsView(apiClient: FormReportApiClient(...),
  onOpenForm:)`, for an admin of the app: the reports of the forms, the
  last first, those to handle only unless "Handled too"; each shows the
  form (its link when `onOpenForm` is given), the reason, the message, the
  time, and is marked handled or to handle again in place. Lazy as the
  answers.
  Its download button exports every non-test answer as csv
  (`getAllEntries`, `formResultsCsv`, UTF-8 with a BOM, a text starting
  with `=`, `+`, `-`, `@` prefixed by `'`, after a `;`, a tab or a line
  break too, where other apps start a cell): a download on the web, a
  save dialog elsewhere (`saveFile:` replaces it in a test). Its
  `FormSheetView` card links a Google spreadsheet (the steps, the
  address to share with, the link, the tab, "add each new answer"),
  writes it again, changes or unlinks it, and shows the last write or
  its error; hidden when the server has no sheet export
  (`available` false, or a server older than the sheet commands).
  Deleting a form from `FormScreen` unlinks its spreadsheet first (best
  effort): a screen of yours calling `deleteForm` does it too.
  `openUri:` replaces the new browser tab of its Open button.
* Texts: English and French from the locale of the app
  (`FormBuilderStrings.of(context)`); the player uses the language of the
  form.
* Tests: the screens on a memory database (`sdbFactoryMemory` opened with
  `formOpenDatabaseOptions` in `tester.runAsync`, then pumps with real
  delays), see `test/form_builder_screens_test.dart`. Screenshots:
  `flutter test tool/screenshot_test.dart
  --dart-define=FORM_SCREENSHOT_DIR=<folder>`.

## Example

```dart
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
```
