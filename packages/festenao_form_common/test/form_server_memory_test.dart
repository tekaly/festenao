import 'package:festenao_common/festenao_api.dart';
import 'package:festenao_common/festenao_sdb.dart';
import 'package:festenao_common/firebase/firestore_database.dart';
import 'package:festenao_common/test/festenao_test_server_test_runner.dart';
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:festenao_form_common/test/form_server_test_runner.dart';

import 'package:test/test.dart';

/// The form api against the in memory server, the form handler added to its
/// modules.
Future<void> main() async {
  late FestenaoTestServerContext testContext;
  late FormServerHandler handler;
  var sheets = FormSheetServiceMemory();
  setUpAll(() async {
    testContext = await initFestenaoTestServerContextAllMemory();
    var serverApp = testContext.serverApp!;
    handler = FormServerHandler.forProjectsServerApp(
      serverApp,
      sheetService: sheets,
    );
    serverApp.moduleApiHandlers.add(handler);
  });
  tearDownAll(() async {
    await testContext.close();
  });

  testFormServerGroup(
    () async {
      var auth = testContext.clientContext.firebaseAuth!;
      var credentials = testContext.clientContext.credentials!;
      return FormTestContext(
        apiService: testContext.apiService,
        app: testContext.serverApp!.app,
        firestore: testContext.ffContext.firestore,
        createProject: () async =>
            (await testContext.projectApiClient.createEntity(
              entity: FsProject()..name.v = 'Forms',
            )).id,
        signInStranger: (stranger) async {
          var who = stranger ? memoryStrangerCredentials : credentials;
          await auth.signInWithEmailAndPassword(
            email: who.email,
            password: who.password,
          );
        },
        sheetService: sheets,
      );
    },
    stranger: true,
    sheet: true,
  );

  test('the commands it declares', () {
    expect(handler.commandDefs.map((def) => def.name), [
      apiCommandFormGet,
      apiCommandFormAddEntry,
      apiCommandFormDeleteEntry,
      apiCommandFormReport,
      apiCommandFormEntryList,
      apiCommandFormSheetGet,
      apiCommandFormSheetSet,
      apiCommandFormSheetSync,
    ]);
    expect(
      testContext.serverApp!.commandDefs.map((def) => def.name),
      containsAll(<String>[apiCommandFormGet, apiCommandFormEntryList]),
    );
  });

  test('the app of the server only, never a default', () async {
    ApiRequest request(String? app) => ApiRequest(command: apiCommandFormGet)
      ..app.setValue(app)
      ..setQuery(
        ApiFormGetQuery()
          ..projectId.v = 'p'
          ..formId.v = 'f',
      );
    await expectFormApiErrorCode(
      () => handler.onCommandOrNull(request(null)),
      'invalid-argument',
    );
    await expectFormApiErrorCode(
      () => handler.onCommandOrNull(request('another_app')),
      'permission-denied',
    );
    await expectFormApiErrorCode(
      () => handler.onCommandOrNull(request(testContext.serverApp!.app)),
      'not-found',
    );
    // Not one of its commands.
    expect(
      await handler.onCommandOrNull(ApiRequest(command: 'timestamp')),
      isNull,
    );
  });

  test('a report stored for the admins, too many refused', () async {
    var app = testContext.serverApp!.app;
    var projectId = (await testContext.projectApiClient.createEntity(
      entity: FsProject()..name.v = 'Reports',
    )).id;
    var forms = await FormTestCatalog.open(
      firestore: testContext.ffContext.firestore,
      app: app,
      projectId: projectId,
    );
    try {
      var formId = (await forms.catalog.addForm(newFormTestForm())).id;
      await forms.synchronize();
      var client = FormApiClient(
        apiService: testContext.apiService,
        projectId: projectId,
      );
      var uid = 'reporter_${DateTime.timestamp().microsecondsSinceEpoch}';
      var reportId = (await client.report(
        formId: formId,
        uid: uid,
        reason: formReportReasonScam,
        message: '  Asks for a password  ',
      )).reportId.v!;
      var report = await handler
          .database(app)
          .reportCollection
          .doc(reportId)
          .get(testContext.ffContext.firestore);
      expect(report.exists, isTrue);
      expect(report.projectId.v, projectId);
      expect(report.dataId.v, formDataIdDefault);
      expect(report.formId.v, formId);
      expect(report.formName.v, 'Trajets');
      expect(report.reason.v, formReportReasonScam);
      expect(report.message.v, 'Asks for a password');
      expect(report.uid.v, uid);
      expect(report.created.v, isNotNull);
      // formReportRateMax per respondent id.
      for (var i = 1; i < formReportRateMax; i++) {
        await client.report(
          formId: formId,
          uid: uid,
          reason: formReportReasonSpam,
        );
      }
      await expectFormApiErrorCode(
        () => client.report(
          formId: formId,
          uid: uid,
          reason: formReportReasonSpam,
        ),
        'resource-exhausted',
      );
    } finally {
      await forms.close();
    }
  });

  test('too many entries of one respondent', () async {
    var now = DateTime.utc(2026, 7, 14, 12);
    var limiter = FormRateLimiter(max: 2, window: const Duration(minutes: 1));
    expect(limiter.allow('u1', now), isTrue);
    expect(limiter.allow('u1', now), isTrue);
    expect(limiter.allow('u1', now), isFalse);
    expect(limiter.allow('u2', now), isTrue);
    expect(limiter.allow('u1', now.add(const Duration(seconds: 59))), isFalse);
    expect(limiter.allow('u1', now.add(const Duration(seconds: 61))), isTrue);
  });
}
