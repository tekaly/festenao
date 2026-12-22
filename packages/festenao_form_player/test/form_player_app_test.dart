// jaspr_test's component tester: the VM only.
@TestOn('vm')
library;

import 'dart:async';

import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_common.dart'
    show
        ApiFormAddEntryResult,
        ApiFormGetResult,
        formAnswerErrorToApi,
        formReportReasonSpam;
import 'package:festenao_form_player/festenao_form_player.dart';
import 'package:funi_ui/funi_ui_material.dart' show Locale, ValueKey;
import 'package:funi_ui_jaspr/funi_ui_jaspr.dart';
import 'package:jaspr/jaspr.dart' show DomComponent;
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

/// A form of one choice.
CvFormDefinition _rideForm() => CvFormDefinition()
  ..name.v = 'Trajets'
  ..status.v = formStatusOpen
  ..version.v = 1
  ..questions.v = [
    CvFormQuestion()
      ..id.v = 'transport'
      ..type.v = formQuestionTypeChoice
      ..text.v = 'Comment venez-vous ?'
      ..choices.v = [
        for (var id in ['Voiture', 'Train'])
          CvFormQuestionChoice()
            ..id.v = id
            ..text.v = id,
      ],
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

  /// The next sends stored whose answer is lost (the network).
  var loseSends = 0;

  /// The time of the entries that no longer change, when set.
  DateTime? tooLate;

  /// The choice of each entry stored, by its time.
  final stored = <DateTime, String?>{};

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
    if (userTimestamp == tooLate) {
      throw FormPlayerTooLateException(projectId: projectId, formId: formId);
    }
    stored[userTimestamp] = checked.answers.firstOrNull?.choiceId.v;
    if (loseSends > 0) {
      loseSends--;
      throw StateError('timeout');
    }
    return ApiFormAddEntryResult()
      ..entryId.v = 'e${sent.length}'
      ..formVersion.v = form.version.v;
  }
}

/// A server that also takes the reports of its forms.
class _ReportingApi extends _FakeApi implements FormPlayerReportApi {
  final reports = <({String formId, String uid, String reason})>[];

  /// The next reports that fail.
  var failReports = 0;

  @override
  Future<void> report({
    required String projectId,
    required String formId,
    required String uid,
    required String reason,
    String? message,
  }) async {
    if (failReports > 0) {
      failReports--;
      throw StateError('offline');
    }
    if (projectId != _projectId || !forms.containsKey(formId)) {
      throw FormPlayerNotFoundException(projectId: projectId, formId: formId);
    }
    reports.add((formId: formId, uid: uid, reason: reason));
  }
}

/// The radio list tile showing [text].
Finder _radio(String text) => find
    .ancestor(
      of: find.text(text),
      matching: find.byComponentPredicate(
        (component) =>
            component is DomComponent &&
            component.attributes?['role'] == 'radio',
      ),
    )
    .first;

/// The href of the link showing [text].
String? _href(String text) =>
    (find
                .ancestor(of: find.text(text), matching: find.tag('a'))
                .evaluate()
                .single
                .component
            as DomComponent)
        .attributes?['href'];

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
  String? siteName,
  String? adminUriTemplate,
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
        siteName: siteName,
        adminUriTemplate: adminUriTemplate,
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
  group('about', () {
    const aboutLink = 'À propos de ce formulaire';
    const back = 'Retour au formulaire';
    const adminLink = 'Organisateur ? Gérer ce formulaire';

    testComponents('the answers kept, back on the questions, the thank you', (
      tester,
    ) async {
      var api = _FakeApi()..forms['remark'] = _remarkForm();
      await _pumpPage(tester, api, '/$_projectId/remark', siteName: 'FormSpot');
      await _settle(tester);
      await tester.click(_button('Commencer'));
      await tester.pump();
      expect(find.text('Une remarque ?'), findsOneComponent);

      await tester.click(_button(aboutLink));
      await tester.pump();
      expect(find.text('Une remarque ?'), findsNothing);
      expect(find.textContaining('avec FormSpot'), findsOneComponent);
      expect(
        find.text('Ce que cette page garde sur votre appareil'),
        findsOneComponent,
      );
      // No report (the api takes none), no organizer link (none given).
      expect(find.text('Signaler ce formulaire'), findsNothing);
      expect(find.text(adminLink), findsNothing);

      await tester.click(_button(back));
      await tester.pump();
      // On the questions, not the start screen.
      expect(find.text('Une remarque ?'), findsOneComponent);
      expect(find.text('Commencer'), findsNothing);
      await tester.click(_button('Suivant'));
      await tester.pump();
      await tester.click(_button('Envoyer'));
      await _settle(tester);
      expect(find.textContaining('Merci'), findsOneComponent);

      await tester.click(_button(aboutLink));
      await tester.pump();
      await tester.click(_button(back));
      await tester.pump();
      // Still the thank you, sent once.
      expect(find.textContaining('Merci'), findsOneComponent);
      expect(find.text('Envoyer'), findsNothing);
      expect(api.sent, hasLength(1));
    });

    testComponents('report: a reason, sent, a failure retried', (tester) async {
      var api = _ReportingApi()
        ..forms['remark'] = _remarkForm()
        ..failReports = 1;
      await _pumpPage(tester, api, '/$_projectId/remark');
      await _settle(tester);
      await tester.click(_button(aboutLink));
      await tester.pump();
      expect(find.text('Signaler ce formulaire'), findsOneComponent);
      // The form unnamed by an app: no "with".
      expect(find.textContaining('avec'), findsNothing);
      await tester.click(_radio('Publicité ou spam'));
      await tester.pump();
      await tester.click(_button('Envoyer le signalement'));
      await _settle(tester);
      expect(
        find.text("Le signalement n'a pas pu être envoyé. Réessayez."),
        findsOneComponent,
      );
      expect(api.reports, isEmpty);
      await tester.click(_button('Envoyer le signalement'));
      await _settle(tester);
      expect(
        find.text('Merci : votre signalement est envoyé.'),
        findsOneComponent,
      );
      expect(api.reports.single, (
        formId: 'remark',
        uid: _respondentId,
        reason: formReportReasonSpam,
      ));
    });

    testComponents('a missing form: no report, the organizer link', (
      tester,
    ) async {
      await _pumpPage(
        tester,
        _ReportingApi(),
        '/$_projectId/draft',
        adminUriTemplate: 'https://forms.example.com/p/{project}/form/{form}',
      );
      await _settle(tester);
      await tester.click(_button(aboutLink));
      await tester.pump();
      expect(find.text('Signaler ce formulaire'), findsNothing);
      expect(
        _href(adminLink),
        'https://forms.example.com/p/$_projectId/form/draft',
      );
    });

    testComponents('no about while loading, nor on an error', (tester) async {
      var api = _FakeApi()
        ..forms['remark'] = _remarkForm()
        ..failGets = 1
        ..holdGets = Completer<void>();
      await _pumpPage(tester, api, '/$_projectId/remark');
      expect(find.text(aboutLink), findsNothing);
      api.holdGets!.complete();
      await _settle(tester);
      expect(find.textContaining("n'a pas pu être chargé"), findsOneComponent);
      expect(find.text(aboutLink), findsNothing);
    });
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

    testComponents('stored, its answer lost, corrected: one entry', (
      tester,
    ) async {
      var api = _FakeApi()
        ..forms['ride'] = _rideForm()
        ..loseSends = 1;
      await _pumpPage(tester, api, '/$_projectId/ride', local: local);
      await _settle(tester);
      Future<void> answer(String choice) async {
        await tester.click(_radio(choice));
        await tester.pump();
        await tester.click(_button('Suivant'));
        await tester.pump();
        await tester.click(_button('Envoyer'));
        await _settle(tester);
      }

      await tester.click(_button('Commencer'));
      await tester.pump();
      await answer('Voiture');
      expect(find.textContaining('pas encore envoyées'), findsOneComponent);
      expect(api.stored.values, ['Voiture']);

      // Back to the question, corrected, sent again: the same entry.
      await tester.click(_button('Retour'));
      await tester.pump();
      await answer('Train');
      expect(find.textContaining('Merci'), findsOneComponent);
      expect(api.stored.values, ['Train']);
      expect(await local.readPending(), isEmpty);
    });

    testComponents('corrected too late: a new entry, its time kept', (
      tester,
    ) async {
      var old = DateTime.utc(2026, 12, 6, 10);
      var api = _FakeApi()
        ..forms['remark'] = _remarkForm()
        ..tooLate = old
        ..loseSends = 1;
      await local.addPending(
        FormPlayerPendingEntry()
          ..projectId.v = _projectId
          ..formId.v = 'remark'
          ..uid.v = _respondentId
          ..userTimestamp.v = old.toIso8601String()
          ..formVersion.v = 1
          ..answers.v = [],
      );
      // Sent at the opening, as a new entry; its answer lost.
      await _pumpPage(tester, api, '/$_projectId/remark', local: local);
      await _settle(tester);
      expect(find.textContaining('pas encore envoyées'), findsOneComponent);
      expect(api.sentAt, hasLength(2));
      expect(api.sentAt.first, old);

      // Sent again from the page: that new entry.
      await tester.click(_button('Envoyer'));
      await _settle(tester);
      expect(find.textContaining('Merci'), findsOneComponent);
      expect(api.sentAt, hasLength(3));
      expect(api.sentAt.last, api.sentAt[1]);
      expect(api.stored, hasLength(1));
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
