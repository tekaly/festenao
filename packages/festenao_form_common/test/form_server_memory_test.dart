import 'package:festenao_common/festenao_firestore.dart';
import 'package:festenao_common/festenao_sdb.dart';
import 'package:festenao_common/festenao_server.dart';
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

  /// The clock of the server, never the same time twice: a coarse one
  /// (Windows) gives it to two reports in a row, whose order is then open.
  var lastNow = DateTime.timestamp();
  DateTime serverNow() {
    var now = DateTime.timestamp();
    var next = lastNow.add(const Duration(milliseconds: 1));
    return lastNow = now.isBefore(next) ? next : now;
  }

  setUpAll(() async {
    testContext = await initFestenaoTestServerContextAllMemory();
    var serverApp = testContext.serverApp!;
    handler = FormServerHandler.forProjectsServerApp(
      serverApp,
      sheetService: sheets,
      now: serverNow,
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
      apiCommandFormReportList,
      apiCommandFormReportSet,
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

  test('the lists of the forms read, in read only too', () {
    var reads = [
      for (var def in handler.commandDefs)
        if (festenaoAppStatusIsReadCommand(def.name)) def.name,
    ];
    expect(reads, [
      apiCommandFormGet,
      apiCommandFormReportList,
      apiCommandFormEntryList,
      apiCommandFormSheetGet,
    ]);
    // No command of the server that writes passes for a reading one (its
    // cron is always served).
    for (var def in testContext.serverApp!.commandDefs) {
      if (def.name != commandCron && festenaoAppStatusIsReadCommand(def.name)) {
        expect(def.readOnly, isTrue, reason: def.name);
      }
    }
  });

  test('the forms of a missing or deleted project: not found', () async {
    var app = testContext.serverApp!.app;
    var firestore = testContext.ffContext.firestore;
    var projectId = (await testContext.projectApiClient.createEntity(
      entity: FsProject()..name.v = 'Deleted',
    )).id;
    var forms = await FormTestCatalog.open(
      firestore: firestore,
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
      var stamp = DateTime.timestamp().microsecondsSinceEpoch;
      Future<Object?> send(String uid, {bool test = false}) => client.addEntry(
        formId: formId,
        uid: '${uid}_$stamp',
        userTimestamp: DateTime.utc(2026, 7, 14, 10),
        answers: newFormTestCarAnswers(),
        test: test,
      );
      Future<void> expectClosed() async {
        for (var call in <Future<Object?> Function()>[
          () => client.getForm(formId),
          () => send('u2'),
          () => client.report(
            formId: formId,
            uid: 'reporter_$stamp',
            reason: formReportReasonSpam,
          ),
        ]) {
          await expectFormApiErrorCode(call, 'not-found');
        }
      }

      await send('u1');
      expect((await client.getForm(formId)).open.v, isTrue);

      // Marked deleted, its data still there.
      var project = firestore.doc('app/$app/project/$projectId');
      await testContext.projectApiClient.deleteEntity(entityId: projectId);
      expect((await project.get()).data['deleted'], isTrue);
      await expectClosed();
      var database = handler.database(app);
      var ref = client.formRef(formId);
      expect((await database.getEntries(ref)).length, 1);

      // Restored: open again.
      await project.update({'deleted': false});
      expect((await client.getForm(formId)).open.v, isTrue);

      // Gone.
      await project.delete();
      await expectClosed();
      expect((await database.getEntries(ref)).length, 1);
    } finally {
      await forms.close();
    }
  });

  test('a correction sent after a day: already exists', () async {
    var app = testContext.serverApp!.app;
    var firestore = testContext.ffContext.firestore;
    var now = DateTime.utc(2026, 7, 14, 12);
    var late = FormServerHandler(
      options: FormServerHandlerOptions(
        apps: [app],
        firestore: firestore,
        requireProjectWriter: handler.options.requireProjectWriter,
        now: () => now,
      ),
    );
    var projectId = (await testContext.projectApiClient.createEntity(
      entity: FsProject()..name.v = 'Late',
    )).id;
    var forms = await FormTestCatalog.open(
      firestore: firestore,
      app: app,
      projectId: projectId,
    );
    try {
      var formId = (await forms.catalog.addForm(newFormTestForm())).id;
      await forms.synchronize();
      Future<ApiFormAddEntryResult> send(int seats) => late.onAddEntryCommand(
        ApiRequest(command: apiCommandFormAddEntry)
          ..app.v = app
          ..setQuery(
            ApiFormAddEntryQuery()
              ..projectId.v = projectId
              ..formId.v = formId
              ..uid.v = 'late'
              ..userTimestamp.v = '2026-07-14T10:00:00.000Z'
              ..answers.v = newFormTestCarAnswers(seats: seats),
          ),
      );
      var entryId = (await send(3)).entryId.v;
      now = now.add(formEntryWithdrawDelay + const Duration(minutes: 1));
      expect((await send(3)).entryId.v, entryId);
      await expectFormApiErrorCode(() => send(1), 'already-exists');
    } finally {
      await forms.close();
    }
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

  test('the reports: an admin of the app only, the last first, paged, '
      'handled', () async {
    var serverApp = testContext.serverApp!;
    var app = serverApp.app;
    // The app admins are those of the user plan handler.
    serverApp.userPlanHandler ??= FestenaoUserPlanHandler(
      apps: [app],
      firestore: testContext.ffContext.firestore,
      database: testContext.fsDatabase,
    );
    var projectId = (await testContext.projectApiClient.createEntity(
      entity: FsProject()..name.v = 'Reported',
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
      var reportIds = <String>[];
      for (var reason in [formReportReasonSpam, formReportReasonScam]) {
        reportIds.add(
          (await client.report(
            formId: formId,
            uid: 'r_${reason}_${DateTime.timestamp().microsecondsSinceEpoch}',
            reason: reason,
          )).reportId.v!,
        );
      }
      var reports = FormReportApiClient(apiService: testContext.apiService);
      await expectFormApiErrorCode(
        () => reports.getReports(),
        'permission-denied',
      );
      await expectFormApiErrorCode(
        () => reports.setReportHandled(reportIds.first, handled: true),
        'permission-denied',
      );

      var userId = testContext.clientContext.firebaseAuth!.currentUser!.uid;
      Future<void> setAppAdmin(bool admin) => testContext.fsDatabase
          .copyWithAppId(app)
          .appDb
          .setEntityUserAccess(
            entityId: app,
            userId: userId,
            userAccess: TkCmsFsUserAccess()
              ..admin.v = admin
              ..fixAccess(),
          );
      await setAppAdmin(true);
      try {
        List<CvFormReport> ours(List<CvFormReport> list) =>
            list.where((report) => report.projectId.v == projectId).toList();
        // The last first.
        var all = ours(await reports.getReports());
        expect(all.map((report) => report.id.v), reportIds.reversed);
        expect(all.first.formName.v, 'Trajets');
        expect(all.first.formId.v, formId);
        expect(all.first.reason.v, formReportReasonScam);
        expect(all.first.handled.v, isNull);
        // A page, then the next one.
        var first = await reports.getReports(limit: 1);
        expect(first, hasLength(1));
        var next = await reports.getReports(
          limit: 1,
          before: first.single.created.v,
        );
        expect(next.single.id.v, isNot(first.single.id.v));
        await expectFormApiErrorCode(
          () => reports.getReports(limit: formReportListLimitMax + 1),
          'invalid-argument',
        );

        // Handled, then to handle again.
        var handled = await reports.setReportHandled(
          reportIds.first,
          handled: true,
        );
        expect(handled.handled.v, isTrue);
        expect(handled.handledAt.v, isNotNull);
        var stored = await handler
            .database(app)
            .reportCollection
            .doc(reportIds.first)
            .get(testContext.ffContext.firestore);
        expect(stored.handledBy.v, userId);
        expect(
          (await reports.setReportHandled(
            reportIds.first,
            handled: false,
          )).handled.v,
          isNull,
        );
        await expectFormApiErrorCode(
          () => reports.setReportHandled('missing', handled: true),
          'not-found',
        );
      } finally {
        await setAppAdmin(false);
      }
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
