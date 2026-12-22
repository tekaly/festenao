import 'package:festenao_common/festenao_firestore.dart';
import 'package:festenao_common/festenao_sdb.dart';
import 'package:festenao_common/firebase/firestore_database.dart';
import 'package:festenao_common/test/festenao_test_server_test_runner.dart';
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:festenao_form_common/test/form_server_test_runner.dart';
import 'package:tekartik_firebase_firestore/utils/copy_utils.dart';
import 'package:test/test.dart';

/// The purge of a project takes what its forms received with it, the one of
/// another project left as it is.
void main() {
  late FestenaoTestServerContext testContext;
  late FormSheetServiceMemory sheets;
  late String app;

  Firestore firestore() => testContext.ffContext.firestore;

  /// A project with a form, its sheet and two entries.
  Future<(String, FormApiClient, String)> newProject(String spreadsheet) async {
    sheets.addSpreadsheet(spreadsheet);
    var projectId = (await testContext.projectApiClient.createEntity(
      entity: FsProject()..name.v = 'Forms $spreadsheet',
    )).id;
    var forms = await FormTestCatalog.open(
      firestore: firestore(),
      app: app,
      projectId: projectId,
    );
    addTearDown(forms.close);
    var formId = (await forms.catalog.addForm(newFormTestForm())).id;
    await forms.synchronize();
    var client = FormApiClient(
      apiService: testContext.apiService,
      projectId: projectId,
    );
    await client.setSheet(formId, spreadsheetId: spreadsheet, auto: true);
    for (var name in ['Ada', 'Bob']) {
      await client.addEntry(
        formId: formId,
        uid: 'uid_$name',
        userTimestamp: DateTime.utc(2026, 7, 14, 10),
        answers: newFormTestCarAnswers(name: name),
      );
    }
    await client.report(formId: formId, uid: 'uid_Ada', reason: 'other');
    return (projectId, client, formId);
  }

  /// The documents the server keeps about [projectId], by collection.
  Future<Map<String, int>> kept(String projectId) async {
    var counts = <String, int>{};
    counts[formResultCollectionId] =
        (await firestore()
                .doc('app/$app/$formResultCollectionId/$projectId')
                .recursiveListDocuments())
            .length;
    for (var collection in [
      formSpreadsheetLinkCollectionId,
      formReportCollectionId,
    ]) {
      counts[collection] =
          (await firestore()
                  .collection('app/$app/$collection')
                  .where('projectId', isEqualTo: projectId)
                  .get())
              .docs
              .length;
    }
    return counts;
  }

  setUp(() async {
    testContext = await initFestenaoTestServerContextAllMemory();
    addTearDown(testContext.close);
    var serverApp = testContext.serverApp!;
    app = serverApp.app;
    sheets = FormSheetServiceMemory();
    serverApp.moduleApiHandlers.add(
      FormServerHandler.forProjectsServerApp(serverApp, sheetService: sheets),
    );
  });

  test('the entries, the sheet and its link go with the project', () async {
    var (projectId, _, _) = await newProject('spreadsheet_purge_1');
    var (otherId, otherClient, otherFormId) = await newProject(
      'spreadsheet_purge_2',
    );
    var before = await kept(projectId);
    expect(before[formResultCollectionId], greaterThan(2));
    expect(before[formSpreadsheetLinkCollectionId], 1);
    expect(before[formReportCollectionId], 1);
    var otherBefore = await kept(otherId);

    var projectClient = testContext.projectApiClient;
    await projectClient.deleteEntity(entityId: projectId);
    expect(await kept(projectId), before, reason: 'deleted, not purged yet');
    await projectClient.purgeEntity(entityId: projectId);
    expect(await kept(projectId), {
      formResultCollectionId: 0,
      formSpreadsheetLinkCollectionId: 0,
      // For the admins of the app.
      formReportCollectionId: 1,
    });
    // The spreadsheet is its owner's.
    expect(
      sheets.spreadsheets['spreadsheet_purge_1']!.tabs['Réponses'],
      hasLength(3),
    );

    expect(await kept(otherId), otherBefore);
    expect(await otherClient.getAllEntries(otherFormId), hasLength(2));
  });

  test('another app or another entity: nothing', () async {
    var (projectId, _, _) = await newProject('spreadsheet_purge_1');
    var before = await kept(projectId);
    var handler = testContext.serverApp!.moduleApiHandlers
        .whereType<FormServerHandler>()
        .single;
    await handler.onEntityPurge(
      app: 'other',
      entityType: 'project',
      entityId: projectId,
    );
    await handler.onEntityPurge(
      app: app,
      entityType: 'site',
      entityId: projectId,
    );
    expect(await kept(projectId), before);
  });
}
