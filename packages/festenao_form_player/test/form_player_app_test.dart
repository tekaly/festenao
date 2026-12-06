// jaspr_test's component tester: the VM only.
@TestOn('vm')
library;

import 'dart:async';

import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_common.dart'
    show ApiFormAddEntryResult, ApiFormGetResult, formAnswerErrorToApi;
import 'package:festenao_form_player/festenao_form_player.dart';
import 'package:funi_ui/funi_ui_material.dart' show Locale, ValueKey;
import 'package:funi_ui_jaspr/funi_ui_jaspr.dart';
import 'package:jaspr_test/jaspr_test.dart';

const _projectId = 'p1';
const _respondentId = 'r1234567890123456789';

/// The visits of the page so far: each one a new app.
var _visits = 0;

/// A form of one optional question.
CvFormDefinition _remarkForm({int version = 1}) => CvFormDefinition()
  ..name.v = 'Sondage'
  ..welcome.v = 'Une question, pas plus.'
  ..status.v = formStatusOpen
  ..version.v = version
  ..questions.v = [
    CvFormQuestion()
      ..id.v = 'remark'
      ..type.v = formQuestionTypeText
      ..text.v = 'Une remarque ?',
  ];

/// The same form, a required question added first (version 2).
CvFormDefinition _remarkFormWithName() =>
    _remarkForm(version: 2)
      ..questions.v = [
        CvFormQuestion()
          ..id.v = 'name'
          ..type.v = formQuestionTypeText
          ..text.v = 'Votre nom'
          ..required.v = true,
        ..._remarkForm().questionList,
      ];

/// A server of a test: its forms by id, its failures on demand.
class _FakeApi implements FormPlayerApi {
  final forms = <String, CvFormDefinition>{};
  final entries = <ApiFormAddEntryResult>[];
  final sent = <({String uid, int? formVersion, int answers})>[];

  /// The time of each entry sent, in order.
  final sentAt = <DateTime>[];

  /// The form of each entry sent, in order.
  final sentForms = <String>[];

  /// The next reads that fail.
  var failGets = 0;

  /// The next sends that fail (the network).
  var failSends = 0;

  /// The reads wait for it, when set.
  Completer<void>? holdGets;

  /// The next sends refused (the form changed): the form becomes this one.
  CvFormDefinition? changeTo;

  @override
  Future<ApiFormGetResult> getForm({
    required String projectId,
    required String formId,
  }) async {
    await holdGets?.future;
    if (failGets > 0) {
      failGets--;
      throw StateError('offline');
    }
    var form = projectId == _projectId ? forms[formId] : null;
    if (form == null) {
      throw FormPlayerNotFoundException(projectId: projectId, formId: formId);
    }
    var openAt = DateTime.tryParse(form.openAt.v ?? '');
    var open =
        form.effectiveStatus == formStatusOpen &&
        (openAt == null || !openAt.isAfter(DateTime.now()));
    var copy = CvFormDefinition()..fromMap(form.toMap());
    if (!open) {
      copy.questions.clear();
    }
    return ApiFormGetResult()
      ..open.v = open
      ..form.v = copy;
  }

  @override
  Future<ApiFormAddEntryResult> addEntry({
    required String projectId,
    required String formId,
    required String uid,
    required DateTime userTimestamp,
    required List<CvFormAnswer> answers,
    int? formVersion,
  }) async {
    sent.add((uid: uid, formVersion: formVersion, answers: answers.length));
    sentAt.add(userTimestamp);
    sentForms.add(formId);
    if (failSends > 0) {
      failSends--;
      throw StateError('offline');
    }
    var changed = changeTo;
    if (changed != null) {
      changeTo = null;
      forms[formId] = changed;
    }
    // As the server: the answers checked against the form as it is.
    var form = projectId == _projectId ? forms[formId] : null;
    if (form == null) {
      throw FormPlayerNotFoundException(projectId: projectId, formId: formId);
    }
    if (form.effectiveStatus != formStatusOpen) {
      throw FormPlayerClosedException(projectId: projectId, formId: formId);
    }
    var checked = formValidateAnswers(form, answers);
    if (checked.errors.isNotEmpty) {
      return ApiFormAddEntryResult()
        ..formVersion.v = form.version.v
        ..errors.v = checked.errors.values.map(formAnswerErrorToApi).toList();
    }
    return ApiFormAddEntryResult()
      ..entryId.v = 'e${sent.length}'
      ..formVersion.v = form.version.v;
  }
}

/// The button showing [text].
Finder _button(String text) =>
    find.ancestor(of: find.text(text), matching: find.tag('button')).first;

/// The page at [path] in its folder (`/f/`), `/<project>/<form>`, in French,
/// keeping its forms and answers in [local] (a new visit of the page each
/// time).
Future<void> _pumpPage(
  ComponentTester tester,
  FormPlayerApi api,
  String path, {
  FormPlayerLocal? local,
}) async {
  tester.pumpComponent(
    funiUiJaspr.component(
      FormPlayerApp(
        // A new app: a new visit.
        key: ValueKey(++_visits),
        api: api,
        respondentId: _respondentId,
        locale: const Locale('fr'),
        local: local,
      ),
      location: Uri.parse(path),
      urlStrategy: FuniUrlStrategy.path,
      // The folder of the page on its hosts.
      basePath: '/f/',
    ),
  );
  await tester.pump();
}

/// Lets the reads and sends of the fake server answer.
Future<void> _settle(ComponentTester tester) async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
    await tester.pump();
  }
}

void main() {
  setUpAll(initFormBuilders);

  testComponents('read, answered, sent', (tester) async {
    var api = _FakeApi()
      ..forms['remark'] = _remarkForm()
      ..holdGets = Completer<void>();
    await _pumpPage(tester, api, '/$_projectId/remark');
    expect(find.text('Chargement…'), findsOneComponent);
    api.holdGets!.complete();
    await _settle(tester);
    // Its name: the heading, and the <title> of the page.
    expect(find.text('Sondage'), findsNComponents(2));
    expect(find.text('Une question, pas plus.'), findsOneComponent);
    await tester.click(_button('Commencer'));
    await tester.pump();
    expect(find.text('Une remarque ?'), findsOneComponent);
    await tester.click(_button('Suivant'));
    await tester.pump();
    expect(find.text('Vos réponses sont prêtes.'), findsOneComponent);
    await tester.click(_button('Envoyer'));
    await _settle(tester);
    expect(find.textContaining('Merci'), findsOneComponent);
    expect(api.sent.single, (uid: _respondentId, formVersion: 1, answers: 0));
  });

  testComponents('the form changed meanwhile: read again, answers kept', (
    tester,
  ) async {
    var api = _FakeApi()
      ..forms['remark'] = _remarkForm()
      ..changeTo = _remarkFormWithName();
    await _pumpPage(tester, api, '/$_projectId/remark');
    await _settle(tester);
    await tester.click(_button('Commencer'));
    await tester.pump();
    await tester.click(_button('Suivant'));
    await tester.pump();
    await tester.click(_button('Envoyer'));
    await _settle(tester);
    // Refused: the new version, on its questions, the new one first.
    expect(find.textContaining('Le formulaire a changé'), findsOneComponent);
    expect(find.text('Votre nom *'), findsOneComponent);
    expect(find.text('1 / 2'), findsOneComponent);
    expect(find.text('Commencer'), findsNothing);
    expect(api.sent.single.formVersion, 1);
  });

  testComponents('not found, an error then a retry', (tester) async {
    var api = _FakeApi()
      ..forms['remark'] = _remarkForm()
      ..failGets = 1;
    await _pumpPage(tester, api, '/$_projectId/remark');
    await _settle(tester);
    expect(find.textContaining("n'a pas pu être chargé"), findsOneComponent);
    await tester.click(_button('Réessayer'));
    await _settle(tester);
    expect(find.text('Sondage'), findsNComponents(2));
  });

  testComponents('a missing form', (tester) async {
    await _pumpPage(tester, _FakeApi(), '/$_projectId/missing');
    await _settle(tester);
    expect(
      find.text("Ce formulaire n'existe pas ou n'est plus en ligne."),
      findsOneComponent,
    );
  });

  testComponents('closed, not yet open', (tester) async {
    var api = _FakeApi()
      ..forms['closed'] = (_remarkForm()..status.v = formStatusClosed)
      ..forms['later'] = (_remarkForm()
        ..openAt.v = DateTime.now()
            .add(const Duration(days: 3))
            .toUtc()
            .toIso8601String());
    await _pumpPage(tester, api, '/$_projectId/closed');
    await _settle(tester);
    expect(find.text('Sondage'), findsNComponents(2));
    expect(
      find.text("Ce formulaire n'accepte plus de réponses."),
      findsOneComponent,
    );
    expect(find.text('Commencer'), findsNothing);

    await _pumpPage(tester, api, '/$_projectId/later');
    await _settle(tester);
    expect(
      find.text("Ce formulaire n'est pas encore ouvert."),
      findsOneComponent,
    );
  });

  testComponents('no form: the demo forms listed without a server', (
    tester,
  ) async {
    await _pumpPage(tester, _FakeApi(), '/');
    expect(
      find.text('Cette adresse ne mène à aucun formulaire.'),
      findsOneComponent,
    );
    expect(find.text('Formulaires de démonstration'), findsNothing);

    await _pumpPage(tester, FormPlayerApiDemo(delay: Duration.zero), '/x');
    expect(find.text('Formulaires de démonstration'), findsOneComponent);
    expect(find.text('demo/demo'), findsOneComponent);
    expect(find.text('demo/closed'), findsOneComponent);
  });

  testComponents('the demo form, its first question', (tester) async {
    await _pumpPage(
      tester,
      FormPlayerApiDemo(delay: Duration.zero),
      '/demo/demo',
    );
    await _settle(tester);
    expect(find.text('Venir au festival'), findsNComponents(2));
    await tester.click(_button('Commencer'));
    await tester.pump();
    expect(find.text('Votre prénom *'), findsOneComponent);
  });
  group('kept on the device', () {
    late FormPlayerLocal local;

    setUp(() {
      local = FormPlayerLocal.memory();
    });

    /// Answers the remark form and sends it.
    Future<void> answerAndSend(ComponentTester tester) async {
      await tester.click(_button('Commencer'));
      await tester.pump();
      await tester.click(_button('Suivant'));
      await tester.pump();
      await tester.click(_button('Envoyer'));
      await _settle(tester);
    }

    testComponents('not sent: kept, sent again at the next visit', (
      tester,
    ) async {
      var api = _FakeApi()
        ..forms['remark'] = _remarkForm()
        ..failSends = 1;
      await _pumpPage(tester, api, '/$_projectId/remark', local: local);
      await _settle(tester);
      await answerAndSend(tester);
      expect(find.textContaining("L'envoi n'a pas abouti"), findsOneComponent);
      expect(
        find.textContaining('Vos réponses ne sont pas encore envoyées'),
        findsOneComponent,
      );
      var kept = (await local.readPending()).single;
      expect(kept.uid.v, _respondentId);

      // The next visit: sent at the opening, the same entry.
      await _pumpPage(tester, api, '/$_projectId/remark', local: local);
      await _settle(tester);
      expect(find.textContaining('viennent de partir'), findsOneComponent);
      expect(find.textContaining('Merci'), findsOneComponent);
      expect(find.text('Commencer'), findsNothing);
      expect(api.sentAt, hasLength(2));
      expect(api.sentAt.last, api.sentAt.first);
      expect(await local.readPending(), isEmpty);

      // And the one after: the form again.
      await _pumpPage(tester, api, '/$_projectId/remark', local: local);
      await _settle(tester);
      expect(find.text('Commencer'), findsOneComponent);
    });

    testComponents('not sent, sent again from the page: one entry', (
      tester,
    ) async {
      var api = _FakeApi()
        ..forms['remark'] = _remarkForm()
        ..failSends = 1;
      await _pumpPage(tester, api, '/$_projectId/remark', local: local);
      await _settle(tester);
      await answerAndSend(tester);
      await tester.click(_button('Envoyer'));
      await _settle(tester);
      expect(find.textContaining('Merci'), findsOneComponent);
      expect(find.textContaining('pas encore envoyées'), findsNothing);
      expect(api.sentAt, hasLength(2));
      expect(api.sentAt.last, api.sentAt.first);
      expect(await local.readPending(), isEmpty);
    });

    testComponents('offline: the form kept shown, its answers kept', (
      tester,
    ) async {
      var api = _FakeApi()..forms['remark'] = _remarkForm();
      await _pumpPage(tester, api, '/$_projectId/remark', local: local);
      await _settle(tester);

      // The next visit without network.
      api
        ..failGets = 1
        ..failSends = 1;
      await _pumpPage(tester, api, '/$_projectId/remark', local: local);
      await _settle(tester);
      expect(find.textContaining('Pas de connexion'), findsOneComponent);
      expect(find.text('Une question, pas plus.'), findsOneComponent);
      await answerAndSend(tester);
      expect(find.textContaining('pas encore envoyées'), findsOneComponent);
      expect(await local.readPending(), hasLength(1));

      // Offline again: the answers shown, ready to send.
      api.failGets = 1;
      await _pumpPage(tester, api, '/$_projectId/remark', local: local);
      await _settle(tester);
      expect(find.textContaining('pas encore envoyées'), findsOneComponent);
      expect(find.text('Vos réponses sont prêtes.'), findsOneComponent);
      expect(api.sentAt, hasLength(1));
      await tester.click(_button('Envoyer'));
      await _settle(tester);
      expect(find.textContaining('Merci'), findsOneComponent);
      expect(api.sentAt.last, api.sentAt.first);
      expect(await local.readPending(), isEmpty);
    });

    testComponents('the answers kept of another form: sent at the start', (
      tester,
    ) async {
      var api = _FakeApi()
        ..forms['remark'] = _remarkForm()
        ..forms['other'] = _remarkForm();
      await local.addPending(
        FormPlayerPendingEntry()
          ..projectId.v = _projectId
          ..formId.v = 'other'
          ..uid.v = _respondentId
          ..userTimestamp.v = '2026-12-06T10:00:00.000Z'
          ..formVersion.v = 1
          ..answers.v = [],
      );
      await _pumpPage(tester, api, '/$_projectId/remark', local: local);
      await _settle(tester);
      expect(find.text('Commencer'), findsOneComponent);
      expect(api.sentForms, ['other']);
      expect(await local.readPending(), isEmpty);
    });

    testComponents('refused at the next visit: shown to be checked', (
      tester,
    ) async {
      // Kept for version 1; a required question since.
      var api = _FakeApi()..forms['remark'] = _remarkFormWithName();
      await local.addPending(
        FormPlayerPendingEntry()
          ..projectId.v = _projectId
          ..formId.v = 'remark'
          ..uid.v = _respondentId
          ..userTimestamp.v = '2026-12-06T10:00:00.000Z'
          ..formVersion.v = 1
          ..answers.v = [
            CvFormAnswer()
              ..id.v = 'remark'
              ..text.v = 'Bien',
          ],
      );
      await _pumpPage(tester, api, '/$_projectId/remark', local: local);
      await _settle(tester);
      expect(find.textContaining('Le formulaire a changé'), findsOneComponent);
      expect(find.text('Votre nom *'), findsOneComponent);
      expect(find.text('Commencer'), findsNothing);
      expect((await local.readPending()).single.refused.v, isTrue);
    });

    testComponents('closed since: the answers kept dropped', (tester) async {
      var api = _FakeApi()
        ..forms['remark'] = (_remarkForm()..status.v = formStatusClosed);
      await local.addPending(
        FormPlayerPendingEntry()
          ..projectId.v = _projectId
          ..formId.v = 'remark'
          ..uid.v = _respondentId
          ..userTimestamp.v = '2026-12-06T10:00:00.000Z'
          ..formVersion.v = 1
          ..answers.v = [],
      );
      await _pumpPage(tester, api, '/$_projectId/remark', local: local);
      await _settle(tester);
      expect(
        find.text("Ce formulaire n'accepte plus de réponses."),
        findsOneComponent,
      );
      expect(api.sentAt, isEmpty);
      expect(await local.readPending(), isEmpty);
    });
  });
}
