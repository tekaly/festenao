// The local form server (tool/serve.dart) reached as the page reaches a
// deployed one: its client over real http, its api url and app.
@TestOn('vm')
library;

import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_api.dart';
import 'package:festenao_form_player/festenao_form_player.dart';
import 'package:tekartik_http_io/http_client_io.dart';
import 'package:test/test.dart';

import '../tool/src/form_local_server.dart';

void main() {
  late FormLocalServer server;
  late FormPlayerApiClient api;

  setUpAll(() async {
    server = await FormLocalServer.start();
    api = FormPlayerApiClient(
      config: FormPlayerConfig(apiUri: server.apiUri, app: server.app),
      httpClientFactory: httpClientFactoryIo,
    );
  });
  tearDownAll(() => server.close());

  Future<ApiFormGetResult> get(String formId) =>
      api.getForm(projectId: server.projectId, formId: formId);

  List<CvFormAnswer> nameAndTrain({String? lastName}) => [
    if (lastName != null)
      CvFormAnswer()
        ..id.v = formLocalAddedQuestionId
        ..text.v = lastName,
    CvFormAnswer()
      ..id.v = 'name'
      ..text.v = 'Camille',
    CvFormAnswer()
      ..id.v = 'transport'
      ..choiceId.v = 'train',
  ];

  test('its forms: open, closed, soon, draft', () async {
    for (var formId in [formLocalDemoFormId, formLocalPageFormId]) {
      var result = await get(formId);
      expect(result.open.v, isTrue, reason: formId);
      expect(result.form.v!.name.v, 'Venir au festival');
    }
    expect((await get(formLocalPageFormId)).form.v!.layout.v, formLayoutPage);
    for (var formId in [formLocalClosedFormId, formLocalSoonFormId]) {
      var result = await get(formId);
      expect(result.open.v, isFalse, reason: formId);
      expect(result.form.v!.questions.v, isNull, reason: formId);
    }
    await expectLater(
      get(formLocalDraftFormId),
      throwsA(isA<FormPlayerNotFoundException>()),
    );
  });

  test('sent, changed meanwhile, sent again, closed', () async {
    var form = (await get(formLocalDemoFormId)).form.v!;
    expect(form.version.v, 1);
    Future<ApiFormAddEntryResult> send(
      List<CvFormAnswer> answers,
      int? version,
    ) => api.addEntry(
      projectId: server.projectId,
      formId: formLocalDemoFormId,
      uid: formPlayerNewRespondentId(),
      userTimestamp: DateTime.now(),
      answers: answers,
      formVersion: version,
    );
    expect((await send(nameAndTrain(), 1)).isStored, isTrue);
    expect(await server.entries(formLocalDemoFormId), hasLength(1));

    // A required question added while a respondent answers version 1.
    expect((await server.changeForm(formLocalDemoFormId))!.version.v, 2);
    var refused = await send(nameAndTrain(), 1);
    expect(refused.isStored, isFalse);
    expect(refused.errorsByQuestionId.keys, [formLocalAddedQuestionId]);
    var changed = (await get(formLocalDemoFormId)).form.v!;
    expect(changed.version.v, 2);
    expect(changed.questions.v!.first.id.v, formLocalAddedQuestionId);
    expect((await send(nameAndTrain(lastName: 'Martin'), 2)).isStored, isTrue);
    var entries = await server.entries(formLocalDemoFormId);
    expect([for (var entry in entries) entry.formVersion.v], [1, 2]);

    await server.setStatus(formLocalDemoFormId, formStatusClosed);
    expect((await get(formLocalDemoFormId)).open.v, isFalse);
  });
}
