import 'dart:async';

import 'package:festenao_common/festenao_sdb.dart';
import 'package:festenao_common/firebase/firestore_database.dart';
import 'package:festenao_common/test/festenao_test_server_test_runner.dart';
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:festenao_form_common/test/form_server_test_runner.dart';
import 'package:test/test.dart';

/// Sheets whose appended rows are written, their answer never coming when
/// [slow].
class _SlowSheets extends FormSheetServiceMemory {
  var slow = false;

  @override
  Future<void> appendRows(
    String spreadsheetId,
    String tab,
    List<List<Object?>> rows,
  ) async {
    await super.appendRows(spreadsheetId, tab, rows);
    if (slow) {
      await Completer<void>().future;
    }
  }
}

void main() {
  test('auto: a timeout is kept, the next entry writes the tab', () async {
    var testContext = await initFestenaoTestServerContextAllMemory();
    addTearDown(testContext.close);
    var serverApp = testContext.serverApp!;
    var sheets = _SlowSheets();
    const spreadsheetId = 'spreadsheet_slow';
    sheets.addSpreadsheet(spreadsheetId);
    serverApp.moduleApiHandlers.add(
      FormServerHandler.forProjectsServerApp(
        serverApp,
        sheetService: sheets,
        sheetAutoTimeout: const Duration(milliseconds: 500),
      ),
    );
    var projectId = (await testContext.projectApiClient.createEntity(
      entity: FsProject()..name.v = 'Forms',
    )).id;
    var forms = await FormTestCatalog.open(
      firestore: testContext.ffContext.firestore,
      app: serverApp.app,
      projectId: projectId,
    );
    addTearDown(forms.close);
    var formId = (await forms.catalog.addForm(newFormTestForm())).id;
    await forms.synchronize();
    var apiClient = FormApiClient(
      apiService: testContext.apiService,
      projectId: projectId,
    );
    await apiClient.setSheet(formId, spreadsheetId: spreadsheetId, auto: true);

    var index = 0;
    Future<void> addEntry(String name) => apiClient.addEntry(
      formId: formId,
      uid: 'uid_${++index}',
      userTimestamp: DateTime.utc(2026, 7, 14, 10),
      answers: newFormTestCarAnswers(name: name),
    );

    sheets.slow = true;
    await addEntry('Ada');
    sheets.slow = false;
    var sheet = (await apiClient.getSheet(formId)).sheet.v!;
    expect(sheet.error.v, isNotNull);
    expect(sheet.rowCount.v, 0);

    sheets.writes.clear();
    await addEntry('Bob');
    expect(sheets.writes, ['write $spreadsheetId Réponses']);
    sheet = (await apiClient.getSheet(formId)).sheet.v!;
    expect(sheet.error.v, isNull);
    expect(sheet.rowCount.v, 2);
    expect(
      sheets.spreadsheets[spreadsheetId]!.tabs['Réponses']!
          .skip(1)
          .map((row) => row[1]),
      ['Ada', 'Bob'],
    );
  });
}
