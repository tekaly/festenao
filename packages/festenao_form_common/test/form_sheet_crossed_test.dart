import 'dart:async';

import 'package:festenao_common/festenao_sdb.dart';
import 'package:festenao_common/firebase/firestore_database.dart';
import 'package:festenao_common/test/festenao_test_server_test_runner.dart';
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:festenao_form_common/test/form_server_test_runner.dart';
import 'package:test/test.dart';

/// Sheets where something happens around a call, once.
class _CrossedSheets extends FormSheetServiceMemory {
  /// Called before, or after, the next write of a whole tab.
  Future<void> Function()? beforeWrite;
  Future<void> Function()? afterWrite;

  /// Called before, or after, the next row added.
  Future<void> Function()? beforeAppend;
  Future<void> Function()? afterAppend;

  @override
  Future<void> writeTab(
    String spreadsheetId,
    String tab,
    List<List<Object?>> values,
  ) async {
    var before = beforeWrite, after = afterWrite;
    beforeWrite = afterWrite = null;
    await before?.call();
    await super.writeTab(spreadsheetId, tab, values);
    await after?.call();
  }

  @override
  Future<void> appendRows(
    String spreadsheetId,
    String tab,
    List<List<Object?>> rows,
  ) async {
    var before = beforeAppend, after = afterAppend;
    beforeAppend = afterAppend = null;
    await before?.call();
    await super.appendRows(spreadsheetId, tab, rows);
    await after?.call();
  }
}

/// The whole tab of a sheet written while entries come: each one is there
/// once at the end.
void main() {
  const spreadsheetId = 'spreadsheet_crossed';
  late FestenaoTestServerContext testContext;
  late _CrossedSheets sheets;
  late FormApiClient apiClient;
  late String formId;
  var index = 0;

  Future<void> addEntry(String name) => apiClient.addEntry(
    formId: formId,
    uid: 'uid_${++index}',
    userTimestamp: DateTime.utc(2026, 7, 14, 10),
    answers: newFormTestCarAnswers(name: name),
  );

  List<Object?> names() => [
    for (var row in sheets.spreadsheets[spreadsheetId]!.tabs['Réponses']!.skip(
      1,
    ))
      row[1],
  ];

  Future<void> expectNames(List<String> expected) async {
    expect(names(), unorderedEquals(expected));
    var sheet = (await apiClient.getSheet(formId)).sheet.v!;
    expect(sheet.rowCount.v, expected.length);
    expect(sheet.error.v, isNull);
  }

  setUp(() async {
    testContext = await initFestenaoTestServerContextAllMemory();
    addTearDown(testContext.close);
    var serverApp = testContext.serverApp!;
    sheets = _CrossedSheets()..addSpreadsheet(spreadsheetId);
    serverApp.moduleApiHandlers.add(
      FormServerHandler.forProjectsServerApp(serverApp, sheetService: sheets),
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
    formId = (await forms.catalog.addForm(newFormTestForm())).id;
    await forms.synchronize();
    apiClient = FormApiClient(
      apiService: testContext.apiService,
      projectId: projectId,
    );
    await apiClient.setSheet(formId, spreadsheetId: spreadsheetId, auto: true);
    await addEntry('Ada');
    await expectNames(['Ada']);
  });

  test('an entry added before the tab is replaced: not lost', () async {
    sheets.beforeWrite = () => addEntry('Bob');
    await apiClient.syncSheet(formId);
    await expectNames(['Ada', 'Bob']);
  });

  test('an entry added after the tab is replaced: once', () async {
    sheets.afterWrite = () => addEntry('Bob');
    await apiClient.syncSheet(formId);
    await expectNames(['Ada', 'Bob']);
  });

  test('the whole tab written before a row is added: once', () async {
    sheets.beforeAppend = () => apiClient.syncSheet(formId);
    await addEntry('Bob');
    await expectNames(['Ada', 'Bob']);
  });

  test('the whole tab written after a row is added: once', () async {
    sheets.afterAppend = () => apiClient.syncSheet(formId);
    await addEntry('Bob');
    await expectNames(['Ada', 'Bob']);
  });

  test('entries at once: a row each, the tab not written again', () async {
    sheets.writes.clear();
    var all = [for (var i = 0; i < 6; i++) 'Guest $i'];
    await Future.wait(all.map(addEntry));
    await expectNames(['Ada', ...all]);
    expect(sheets.writes.where((write) => write.startsWith('write')), isEmpty);
  });

  test('entries at once during a write: each one once', () async {
    var all = [for (var i = 0; i < 6; i++) 'Guest $i'];
    var adding = <Future<void>>[];
    sheets.beforeWrite = () async => adding.addAll(all.take(3).map(addEntry));
    sheets.afterWrite = () async => adding.addAll(all.skip(3).map(addEntry));
    await apiClient.syncSheet(formId);
    await Future.wait(adding);
    await expectNames(['Ada', ...all]);
  });
}
