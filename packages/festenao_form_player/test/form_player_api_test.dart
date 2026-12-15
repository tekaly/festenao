import 'package:festenao_common/festenao_api.dart';
import 'package:festenao_common/festenao_sdb.dart';
import 'package:festenao_common/firebase/firestore_database.dart';
import 'package:festenao_common/test/festenao_test_server_test_runner.dart';
import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:festenao_form_common/test/form_server_test_runner.dart';
import 'package:festenao_form_player/festenao_form_player.dart';
import 'package:test/test.dart';

void main() {
  group('client', () {
    late FestenaoTestServerContext testContext;
    late FormPlayerApiClient api;
    late String projectId;
    late FormTestCatalog forms;

    setUpAll(() async {
      testContext = await initFestenaoTestServerContextAllMemory();
      var serverApp = testContext.serverApp!;
      serverApp.moduleApiHandlers.add(
        FormServerHandler.forProjectsServerApp(serverApp),
      );
      projectId = (await testContext.projectApiClient.createEntity(
        entity: FsProject()..name.v = 'Forms',
      )).id;
      forms = await FormTestCatalog.open(
        firestore: testContext.ffContext.firestore,
        app: serverApp.app,
        projectId: projectId,
      );
      // The page: no user, plain http, the config of its metas.
      api = FormPlayerApiClient(
        config: FormPlayerConfig(
          apiUri: testContext.apiService.httpsApiUri!,
          app: serverApp.app,
        ),
        httpClientFactory: httpClientFactoryMemory,
      );
    });
    tearDownAll(() async {
      await forms.close();
      await testContext.close();
    });

    Future<String> addForm(SdbForm form) async {
      var id = (await forms.catalog.addForm(form)).id;
      await forms.synchronize();
      return id;
    }

    test('a form read, answered twice as one entry', () async {
      var formId = await addForm(newFormTestForm());
      var result = await api.getForm(projectId: projectId, formId: formId);
      expect(result.open.v, isTrue);
      var form = result.form.v!;
      expect(form.name.v, 'Trajets');
      var userTimestamp = DateTime.utc(2026, 7, 14, 10);
      Future<ApiFormAddEntryResult> send() => api.addEntry(
        projectId: projectId,
        formId: formId,
        uid: formPlayerNewRespondentId(),
        userTimestamp: userTimestamp,
        answers: newFormTestCarAnswers(),
        formVersion: form.version.v,
      );
      var first = await send();
      expect(first.isStored, isTrue);
      // Another respondent, another entry.
      expect((await send()).entryId.v, isNot(first.entryId.v));
    });

    test('a missing form, a draft: not found', () async {
      var draftId = await addForm(newFormTestForm(status: formStatusDraft));
      for (var formId in [draftId, 'missing']) {
        await expectLater(
          api.getForm(projectId: projectId, formId: formId),
          throwsA(isA<FormPlayerNotFoundException>()),
        );
        await expectLater(
          api.report(
            projectId: projectId,
            formId: formId,
            uid: formPlayerNewRespondentId(),
            reason: formReportReasonScam,
          ),
          throwsA(isA<FormPlayerNotFoundException>()),
        );
      }
    });

    test('a form reported', () async {
      var formId = await addForm(newFormTestForm());
      await api.report(
        projectId: projectId,
        formId: formId,
        uid: formPlayerNewRespondentId(),
        reason: formReportReasonOffensive,
        message: 'Insults in the questions',
      );
    });

    test('a closed form: its texts, no questions, no answers', () async {
      var formId = await addForm(newFormTestForm(status: formStatusClosed));
      var result = await api.getForm(projectId: projectId, formId: formId);
      expect(result.open.v, isFalse);
      expect(result.form.v!.name.v, 'Trajets');
      expect(result.form.v!.questionList, isEmpty);
      Future<ApiFormAddEntryResult> send(String formId) => api.addEntry(
        projectId: projectId,
        formId: formId,
        uid: formPlayerNewRespondentId(),
        userTimestamp: DateTime.utc(2026, 7, 14, 10),
        answers: newFormTestCarAnswers(),
      );
      await expectLater(
        send(formId),
        throwsA(isA<FormPlayerClosedException>()),
      );
      await expectLater(
        send('missing'),
        throwsA(isA<FormPlayerNotFoundException>()),
      );
    });

    test('another app: refused, not a missing form', () async {
      var other = FormPlayerApiClient(
        config: FormPlayerConfig(
          apiUri: testContext.apiService.httpsApiUri!,
          app: 'another_app',
        ),
        httpClientFactory: httpClientFactoryMemory,
      );
      await expectLater(
        other.getForm(projectId: projectId, formId: 'missing'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.error?.code.v,
            'code',
            'permission-denied',
          ),
        ),
      );
    });
  });

  group('demo', () {
    test('its forms, its answers checked and kept', () async {
      var api = FormPlayerApiDemo(delay: Duration.zero);
      var open = await api.getForm(
        projectId: formPlayerDemoProjectId,
        formId: formPlayerDemoFormId,
      );
      expect(open.open.v, isTrue);
      expect(open.form.v!.questionList, isNotEmpty);
      var page = await api.getForm(
        projectId: formPlayerDemoProjectId,
        formId: formPlayerDemoPageFormId,
      );
      expect(page.form.v!.effectiveLayout, formLayoutPage);
      var closed = await api.getForm(
        projectId: formPlayerDemoProjectId,
        formId: formPlayerDemoClosedFormId,
      );
      expect(closed.open.v, isFalse);
      expect(closed.form.v!.questionList, isEmpty);
      for (var (projectId, formId) in [
        (formPlayerDemoProjectId, 'missing'),
        ('another', formPlayerDemoFormId),
      ]) {
        await expectLater(
          api.getForm(projectId: projectId, formId: formId),
          throwsA(isA<FormPlayerNotFoundException>()),
        );
      }

      Future<ApiFormAddEntryResult> send(
        List<CvFormAnswer> answers, {
        String formId = formPlayerDemoFormId,
      }) => api.addEntry(
        projectId: formPlayerDemoProjectId,
        formId: formId,
        uid: 'u',
        userTimestamp: DateTime.utc(2026),
        answers: answers,
      );
      // The name and the way are required.
      await expectLater(send([]), throwsStateError);
      await expectLater(
        send([], formId: formPlayerDemoClosedFormId),
        throwsA(isA<FormPlayerClosedException>()),
      );
      await expectLater(
        send([], formId: 'missing'),
        throwsA(isA<FormPlayerNotFoundException>()),
      );
      var result = await send([
        CvFormAnswer()
          ..id.v = 'name'
          ..text.v = 'Sacha',
        CvFormAnswer()
          ..id.v = 'transport'
          ..choiceId.v = 'train',
      ]);
      expect(result.entryId.v, 'demo_1');
      expect(api.entries.single.map((answer) => answer.id.v), [
        'name',
        'transport',
      ]);

      await api.report(
        projectId: formPlayerDemoProjectId,
        formId: formPlayerDemoClosedFormId,
        uid: 'u',
        reason: formReportReasonSpam,
      );
      expect(api.reports.single, (
        formId: formPlayerDemoClosedFormId,
        reason: formReportReasonSpam,
        message: null,
      ));
      await expectLater(
        api.report(
          projectId: formPlayerDemoProjectId,
          formId: 'missing',
          uid: 'u',
          reason: formReportReasonSpam,
        ),
        throwsA(isA<FormPlayerNotFoundException>()),
      );
    });
  });
}
