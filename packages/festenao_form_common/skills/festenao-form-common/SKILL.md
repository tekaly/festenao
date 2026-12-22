---
name: festenao-form-common
description: >-
  Use when an app or a server built on festenao stores forms or surveys
  (tkform) as project data, or collects their answers, with
  festenao_form_common: SdbForm and FormCatalogSdb (the stored form, its
  version, the forms of a synced project database, formStoreSchema,
  formOpenDatabaseOptions), FormServerHandler and its commands form/get,
  form/add_entry, form/delete_entry, form/entry_list, FormApiClient,
  FormFirestoreDatabase (the entries FsFormEntry and the summary
  FsFormSummary in the server-only app/<app>/form_result collection),
  FormRef, formEntryId, the Google sheet export of the answers
  (form/sheet_get, form/sheet_set, form/sheet_sync, FormSheetService,
  FormSheetServiceGoogle on the runtime service account,
  FormSheetServiceMemory), the reports of a form (form/report,
  FsFormReport in app/<app>/form_report; form/report_list and
  form/report_set for the admins of the app, FormReportApiClient,
  FormServerHandlerOptions.isAppAdmin), and the test runner
  testFormServerGroup.
---

# Forms as project data (festenao_form_common)

A form is a record of a project database: its organizers edit it offline,
it syncs like the rest of the project data, and a server gives it to
whoever answers and keeps what they send. The definition, its validation
and the controller of a player are in `festenao_form` (skill
`festenao-form`); this package binds them to a festenao project.

## Guidelines

* Dependency (git, not on pub.dev), then
  `import 'package:festenao_form_common/festenao_form_common.dart';`:
  ```yaml
  dependencies:
    festenao_form_common:
      git:
        url: https://github.com/tekaly/festenao
        path: packages/festenao_form_common
  ```
* **Where things are.** The definitions are in the synced tree of the
  project, `app/<app>/project/<projectId>/data/<dataId>` (`dataId` is
  `formDataIdDefault`, `form`, unless an app keeps its forms with its own
  data), store `form`: the project rules apply, its members read them, its
  writers change them. The results are **not** there: the rules open the
  whole tree of a project to every member and, when it is public, to
  anyone, and an entry holds what someone answered. They are in
  `app/<app>/form_result/<projectId>/<dataId>/<formId>` (the summary) and
  its `entry` sub collection, which no rule opens: the server reads and
  writes them, the writers of the project get them through the api. Never
  move them under the project, never read them from a client.
* An app without a server (the no-api rules, where a client creates its
  own entities) has no place for results: these rules would let a client
  claim `form_result`. Forms need the api.
* **The stored form.** `SdbForm` is a `CvFormDefinitionMixin` record with
  `created` and `updated`; its id is the form id everywhere. Add
  `formStoreSchema` to the schema of a project database that holds forms
  next to its own stores, or open a database of forms only with
  `formOpenDatabaseOptions` (`openProjectFestenaoSyncedSdb(dataId:
  formDataIdDefault, openOptions: formOpenDatabaseOptions, ...)`).
  `FormCatalogSdb(db:)`: `onForms`/`getForms` (the last changed first),
  `onForm`/`getForm`, `addForm` (version 1), `updateForm(id, (form) {...})`
  (bumps `version` and `updated` only when the definition changed),
  `deleteForm` (its results stay on the server). `.id` of a record needs
  `package:festenao_common/festenao_sdb.dart`.
* A form is `draft` until its status says `open`; open it only when
  `formDefinitionIssues(form)` is empty, the server does not serve a form
  with issues (`failed-precondition`).
* **Server.** Add the handler to the modules of a projects server app, at
  start: `serverApp.moduleApiHandlers.add(
  FormServerHandler.forProjectsServerApp(serverApp))` (festenao_dartff's
  `FfApp` has it). It serves the app of the server only (a request naming
  another app, or none, is refused), checks every id of a query
  (`tkCmsIsValidStrictDocumentId`) and reads the form in the synced tree
  with one document read, never the whole tree.
* **Commands.**
  - `form/get` (anyone): the definition, `open` true with its questions
    when it takes entries now (status `open`, within `openAt`/`closeAt`),
    `open` false without its questions otherwise. A draft, a missing form or
    a form of a missing or deleted project is `not-found` (here, in
    `form/add_entry` and in `form/report`): a test server writes the document
    of its project too.
  - `form/add_entry` (anyone): `uid` (a random id the device keeps),
    `userTimestamp`, `answers`. Checked with `formValidateAnswers` against
    the stored form, whatever version was played: answers refused come back
    in `errors` with nothing stored (`isStored` false,
    `errorsByQuestionId`), read the form again and ask what is missing. The
    id of an entry is `formEntryId(uid, userTimestamp)`: the same entry sent
    again is the same entry, retry at will. With other answers (corrected
    after a send whose answer was lost) it replaces them, the summary and an
    `auto` sheet follow, its `created` stays; past `formEntryWithdrawDelay`
    it is `already-exists`: send a new entry. A closed form is
    `failed-precondition`. With `test: true` (a signed-in writer of the
    project), an entry of a preview: any status, out of the summary.
  - `form/delete_entry`: with the `uid` it was sent with, the respondent
    withdraws it within `formEntryWithdrawDelay` (a day); without, a writer
    of the project deletes any entry.
  - `form/entry_list` (writers of the project): the entries, the last
    first (`limit`, 200 by default, 1000 at most), and the summary;
    `before` (the `created` of the last entry read) gives the next
    page. `FormApiClient.getAllEntries` reads them all.
  - `form/sheet_get`, `form/sheet_set`, `form/sheet_sync` (writers of
    the project): the Google sheet of a form, below.
  - `form/report` (anyone): someone tells the app a form is a scam, is
    offensive... (`reason`, one of `formReportReasons`, an optional
    `message` of `formReportMessageMaxLength` characters, the `uid` of
    the device); stored as an `FsFormReport` (the form, its name then,
    the reason, the time) in `app/<app>/form_report`, server only, for
    the admins of the app. Open or closed forms; a draft or a missing
    form is `not-found`; `formReportRateMax` reports per respondent id
    in `formReportRateWindow` (`resource-exhausted`).
  - `form/report_list` and `form/report_set` (admins of the app only,
    `FormServerHandlerOptions.isAppAdmin`; nobody when null, `forProjectsServerApp`
    asks the user plan handler of its server app): the reports of the app,
    the last first (`limit`, `formReportListLimitDefault` 100,
    `formReportListLimitMax` 500; `before` as for the entries), as
    `CvFormReport`; a report marked handled or to handle again (`handled`,
    `handledAt`, `handledBy` stored). `FormReportApiClient(apiService:)`
    (`getReports`, `setReportHandled`) is the client, for the app of the
    api service. Read them through the api, never with Firestore rules:
    the answers and the reports stay server only.
* **Summary.** `FsFormSummary`: `entryCount` and, per question id,
  `answeredCount`, `choiceCounts`, `intSum` (`intAverage`), `intMin`,
  `intMax`, `boolTrue`, `boolFalse`, updated in the transaction of each
  entry. Deleting the entry that held the lowest or highest number leaves
  that bound null until `FormFirestoreDatabase.rebuildSummary(ref)`.
* The limit of entries per respondent id (`FormRateLimiter`, 20 in 10
  minutes) is in the memory of one server instance: it slows a script, it
  is not a protection.
* **Google sheet.** The organizer creates a spreadsheet in their Drive
  and shares it, as an editor, with the address of the server
  (`shareWith`); the server never creates one (a service account may
  have no Drive storage). `form/sheet_set` (`spreadsheetId` from
  `formSpreadsheetIdFromText(link)`, `tab`, default
  `formSheetTabDefault(language)`, `auto`) checks it can read it,
  links it, then writes the tab whole: created when missing (header
  frozen), its content replaced otherwise, `RAW` values, the test
  entries left out, times in the time zone of the spreadsheet. A null
  `spreadsheetId` unlinks (the spreadsheet keeps what it holds). One
  spreadsheet serves one form (`app/<app>/form_sheet/<spreadsheetId>`,
  `failed-precondition` otherwise). With `auto`, each new non-test
  entry appends a row (the whole tab when the questions changed or the
  last write failed), and an entry corrected or deleted writes the tab
  again, within `formSheetAutoTimeout`: a failure (a timeout too) is kept
  in `error`, never fails the entry. Without `auto`, a deleted entry keeps its row
  until `form/sheet_sync`, which writes it whole again. Delete a form
  after unlinking its sheet, or its spreadsheet stays taken. The state
  (`FsFormSheet`: columns, `rowCount`, `synced`,
  `error`) is at `.../<formId>/export/sheet`, server only. Errors:
  `permission-denied` (not shared: its message names the address),
  `not-found`, `unavailable`. The sheet is a copy: the answers are read
  from Firestore, never back from it.
* **Sheet service.** `FormServerHandlerOptions(sheetService:)`; none
  gives `available: false` and the client hides the sheet. Deployed:
  `FormSheetServiceGoogle.metadataServer()`
  (`package:festenao_form_common/festenao_form_gsheet.dart`, dart:io):
  the runtime service account of the functions, its token from the
  metadata server with the Sheets scope, no key; the Sheets API must be
  enabled on the project (`sheets.googleapis.com`). Tests and demos:
  `FormSheetServiceMemory` (`addSpreadsheet`, `unavailable`, `writes`).
* **Client.** `FormApiClient(apiService:, projectId:)` on any
  `TkCmsApiServiceBaseV2`: `getForm`, `addEntry`, `withdrawEntry`,
  `deleteEntry`, `getEntries`, `getAllEntries`, `getSheet`,
  `setSheet`, `syncSheet`.
* **Tests.** `testFormServerGroup(() async => FormTestContext(...))`
  (`package:festenao_form_common/test/form_server_test_runner.dart`) runs
  the api tests against any server that has the handler (the memory server
  here, the emulator in festenao_dartff; `sheet: true` with a
  `FormSheetServiceMemory` in the context adds the sheet tests);
  `FormTestCatalog` writes forms as
  the device of an editor does, `newFormTestForm()` and
  `newFormTestCarAnswers()` are the fixtures.

## Example

```dart
import 'package:festenao_common/festenao_sdb.dart';
import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_common.dart';

/// An organizer creates and opens a form (db: the forms database of the
/// project).
Future<String> createForm(SdbDatabase db) async {
  var catalog = FormCatalogSdb(db: db);
  var form = await catalog.addForm(
    SdbForm()
      ..name.v = 'Trajets'
      ..questions.v = [
        CvFormQuestion()
          ..id.v = 'name'
          ..type.v = formQuestionTypeText
          ..required.v = true,
      ],
  );
  if (formDefinitionIssues(form).isEmpty) {
    await catalog.updateForm(form.id, (form) => form.status.v = formStatusOpen);
  }
  return form.id;
}

/// Someone answers it.
Future<void> answer(FormApiClient api, String formId, String deviceId) async {
  var result = await api.getForm(formId);
  if (result.open.v != true) {
    return; // Closed: result.form holds its texts.
  }
  var player = FormPlayerController(form: result.form.v!);
  player.setAnswer(
    'name',
    CvFormAnswer()
      ..id.v = 'name'
      ..text.v = 'Ada',
  );
  var sent = await api.addEntry(
    formId: formId,
    uid: deviceId,
    userTimestamp: DateTime.now(),
    formVersion: result.form.v!.version.v,
    answers: player.entryAnswers,
  );
  if (!sent.isStored) {
    // The form changed meanwhile: sent.errorsByQuestionId says where.
  }
}
```
