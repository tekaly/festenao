// jaspr_test's component tester: the VM only.
@TestOn('vm')
library;

import 'dart:async';

import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_common.dart'
    show ApiFormAddEntryResult, ApiFormGetResult, CvFormAnswerError;
import 'package:festenao_form_player/festenao_form_player.dart';
import 'package:funi_ui/funi_ui_material.dart' show Locale;
import 'package:funi_ui_jaspr/funi_ui_jaspr.dart';
import 'package:jaspr_test/jaspr_test.dart';

const _projectId = 'p1';
const _respondentId = 'r1234567890123456789';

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

  /// The next reads that fail.
  var failGets = 0;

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
    var changed = changeTo;
    if (changed != null) {
      changeTo = null;
      forms[formId] = changed;
      return ApiFormAddEntryResult()
        ..formVersion.v = changed.version.v
        ..errors.v = [
          CvFormAnswerError()
            ..questionId.v = 'name'
            ..code.v = formAnswerErrorRequired,
        ];
    }
    return ApiFormAddEntryResult()
      ..entryId.v = 'e${sent.length}'
      ..formVersion.v = formVersion;
  }
}

/// The button showing [text].
Finder _button(String text) =>
    find.ancestor(of: find.text(text), matching: find.tag('button')).first;

/// The page at [path] in its folder (`/f/`), `/<project>/<form>`, in French.
Future<void> _pumpPage(
  ComponentTester tester,
  FormPlayerApi api,
  String path,
) async {
  tester.pumpComponent(
    funiUiJaspr.component(
      FormPlayerApp(
        api: api,
        respondentId: _respondentId,
        locale: const Locale('fr'),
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
}
