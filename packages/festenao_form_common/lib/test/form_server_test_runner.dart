import 'package:dev_test/test.dart';
import 'package:festenao_common/festenao_api.dart';
import 'package:festenao_common/festenao_firestore.dart';
import 'package:festenao_common/festenao_sdb.dart';
import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:tekaly_sdb_synced/synced_sdb.dart';
import 'package:tekaly_sdb_synced/synced_sdb_firestore.dart'
    show SyncedSourceFirestore;

/// The forms of a project as the device of an editor holds them: a memory
/// database with the forms schema ([formOpenDatabaseOptions]), synchronized
/// by hand with the tree of the project in a firestore.
class FormTestCatalog {
  final SyncedSdb _syncedSdb;
  final SyncedSdbSynchronizer _synchronizer;

  /// The forms.
  final FormCatalogSdb catalog;

  FormTestCatalog._(this._syncedSdb, this._synchronizer, this.catalog);

  /// Opens the forms of [projectId] in [app], synced down first.
  /// [firestore] must be allowed to write the data of the project (the
  /// server's, or a signed-in writer's).
  static Future<FormTestCatalog> open({
    required Firestore firestore,
    required String app,
    required String projectId,
    String? dataId,
  }) async {
    var syncedSdb = SyncedSdb.newInMemory(
      options: SyncedSdbOptions(openDatabaseOptions: formOpenDatabaseOptions),
    );
    var synchronizer = SyncedSdbSynchronizer(
      db: syncedSdb,
      source: SyncedSourceFirestore(
        firestore: firestore,
        rootPath: festenaoProjectFormRootDocument(
          app: app,
          projectId: projectId,
          dataId: dataId,
        ).path,
      ),
    );
    var catalog = FormCatalogSdb(db: await syncedSdb.database);
    await synchronizer.sync();
    return FormTestCatalog._(syncedSdb, synchronizer, catalog);
  }

  /// Sends the local changes, reads the remote ones.
  Future<void> synchronize() async {
    await _synchronizer.sync();
  }

  /// Closes it.
  Future<void> close() async {
    await _synchronizer.close();
    await _syncedSdb.close();
  }
}

/// A form with one question of each kind: `name` (a required text),
/// `transport` (a choice with an "other"), `seats` (a number from 0 to 8,
/// for the car only), `ok` (a yes or no), `days` (several choices) and an
/// information.
SdbForm newFormTestForm({String status = formStatusOpen}) => SdbForm()
  ..name.v = 'Trajets'
  ..thankYou.v = 'Merci'
  ..status.v = status
  ..questions.v = [
    CvFormQuestion()
      ..id.v = 'intro'
      ..type.v = formQuestionTypeInformation
      ..text.v = 'Quelques questions',
    CvFormQuestion()
      ..id.v = 'name'
      ..type.v = formQuestionTypeText
      ..required.v = true,
    CvFormQuestion()
      ..id.v = 'transport'
      ..type.v = formQuestionTypeChoice
      ..choices.v = [
        CvFormQuestionChoice()
          ..id.v = 'car'
          ..text.v = 'Voiture',
        CvFormQuestionChoice()
          ..id.v = 'bike'
          ..text.v = 'Vélo',
        CvFormQuestionChoice()
          ..id.v = 'other'
          ..text.v = 'Autre'
          ..otherType.v = formOtherTypeText,
      ],
    CvFormQuestion()
      ..id.v = 'seats'
      ..type.v = formQuestionTypeInt
      ..intMin.v = 0
      ..intMax.v = 8
      ..conditions.v = [
        CvFormQuestionCondition()
          ..questionId.v = 'transport'
          ..choiceId.v = 'car',
      ],
    CvFormQuestion()
      ..id.v = 'ok'
      ..type.v = formQuestionTypeBool,
    CvFormQuestion()
      ..id.v = 'days'
      ..type.v = formQuestionTypeChoiceMulti
      ..choices.v = [
        CvFormQuestionChoice()..id.v = 'sat',
        CvFormQuestionChoice()..id.v = 'sun',
      ],
  ];

/// The answers of someone coming by car with [seats] free seats.
List<CvFormAnswer> newFormTestCarAnswers({
  String name = 'Ada',
  int seats = 3,
}) => [
  CvFormAnswer()
    ..id.v = 'name'
    ..text.v = name,
  CvFormAnswer()
    ..id.v = 'transport'
    ..choiceId.v = 'car',
  CvFormAnswer()
    ..id.v = 'seats'
    ..intValue.v = seats,
  CvFormAnswer()
    ..id.v = 'ok'
    ..boolValue.v = true,
  CvFormAnswer()
    ..id.v = 'days'
    ..choiceIds.v = ['sat', 'sun'],
];

/// What the form api tests need: an api service reaching a server with a
/// `FormServerHandler`, its user signed in, and a firestore that may write
/// the data of the projects this user creates.
class FormTestContext {
  /// The api service, its user signed in.
  final TkCmsApiServiceBaseV2 apiService;

  /// The app of the server.
  final String app;

  /// A firestore allowed to write the data of [createProject]'s projects.
  final Firestore firestore;

  /// Creates a project the user of [apiService] writes; its id.
  final Future<String> Function() createProject;

  /// Signs in a second user without any access, then (with false) the
  /// first one again; null when the deployment has none.
  final Future<void> Function(bool stranger)? signInStranger;

  /// The sheets the handler of the server writes, needed by the sheet tests
  /// (`testFormServerGroup(sheet: true)`).
  final FormSheetServiceMemory? sheetService;

  /// Creates the context.
  FormTestContext({
    required this.apiService,
    required this.app,
    required this.firestore,
    required this.createProject,
    this.signInStranger,
    this.sheetService,
  });
}

/// Expects [call] to fail with the api error [code].
Future<void> expectFormApiErrorCode(
  Future<Object?> Function() call,
  String code,
) async {
  try {
    await call();
    fail('should fail with $code');
  } on ApiException catch (e) {
    expect(e.error?.code.v, code, reason: '$e');
  }
}

/// The form api tests: a form written as an editor does, read, answered,
/// listed and withdrawn through the api.
///
/// With [stranger], the tests of a second user without any access too: the
/// context then has a [FormTestContext.signInStranger]. With [sheet], the
/// tests of the sheet export: the context then has a
/// [FormTestContext.sheetService], the one of the handler.
void testFormServerGroup(
  Future<FormTestContext> Function() initContext, {
  bool stranger = false,
  bool sheet = false,
}) {
  group('form api', () {
    late FormTestContext context;
    late String projectId;
    late FormTestCatalog forms;
    late FormApiClient apiClient;
    var uidIndex = 0;
    var stamp = DateTime.timestamp().microsecondsSinceEpoch;

    /// A respondent id never used.
    String newUid() => 'uid_${stamp}_${++uidIndex}';

    setUpAll(() async {
      context = await initContext();
      projectId = await context.createProject();
      forms = await FormTestCatalog.open(
        firestore: context.firestore,
        app: context.app,
        projectId: projectId,
      );
      apiClient = FormApiClient(
        apiService: context.apiService,
        projectId: projectId,
      );
    });
    tearDownAll(() async {
      await forms.close();
    });

    /// Stores a form as an editor does; its id.
    Future<String> addForm(SdbForm form) async {
      var id = (await forms.catalog.addForm(form)).id;
      await forms.synchronize();
      return id;
    }

    var userTimestamp = DateTime.utc(2026, 7, 14, 10);

    test('get: open, closed, scheduled, draft, missing', () async {
      var formId = await addForm(newFormTestForm());
      var result = await apiClient.getForm(formId);
      expect(result.open.v, isTrue);
      var form = result.form.v!;
      expect(form.name.v, 'Trajets');
      expect(form.version.v, 1);
      expect(
        [for (var question in form.questionList) question.id.v],
        ['intro', 'name', 'transport', 'seats', 'ok', 'days'],
      );
      // Only a definition leaves: not the times of the record.
      expect(result.form.v!.toMap().keys, isNot(contains('created')));

      // Closed: its texts, no question.
      await forms.catalog.updateForm(
        formId,
        (form) => form.status.v = formStatusClosed,
      );
      await forms.synchronize();
      result = await apiClient.getForm(formId);
      expect(result.open.v, isFalse);
      expect(result.form.v!.toMap(), {
        'name': 'Trajets',
        'thankYou': 'Merci',
        'status': 'closed',
        'version': 2,
      });

      // Open, but not yet.
      await forms.catalog.updateForm(
        formId,
        (form) => form
          ..status.v = formStatusOpen
          ..openAt.v = '2999-01-01T00:00:00.000Z',
      );
      await forms.synchronize();
      result = await apiClient.getForm(formId);
      expect(result.open.v, isFalse);
      expect(result.form.v!.openAt.v, '2999-01-01T00:00:00.000Z');
      expect(result.form.v!.questions.v, isNull);
      await expectFormApiErrorCode(
        () => apiClient.addEntry(
          formId: formId,
          uid: newUid(),
          userTimestamp: userTimestamp,
          answers: newFormTestCarAnswers(),
        ),
        'failed-precondition',
      );

      // A draft is its editors' only.
      var draftId = await addForm(newFormTestForm(status: formStatusDraft));
      await expectFormApiErrorCode(
        () => apiClient.getForm(draftId),
        'not-found',
      );
      await expectFormApiErrorCode(
        () => apiClient.addEntry(
          formId: draftId,
          uid: newUid(),
          userTimestamp: userTimestamp,
          answers: newFormTestCarAnswers(),
        ),
        'not-found',
      );
      await expectFormApiErrorCode(
        () => apiClient.getForm('nope'),
        'not-found',
      );

      // Deleted: gone for the server too.
      await forms.catalog.deleteForm(formId);
      await forms.synchronize();
      await expectFormApiErrorCode(
        () => apiClient.getForm(formId),
        'not-found',
      );
    });

    test('an id is never a path', () async {
      await expectFormApiErrorCode(
        () => apiClient.getForm('a/b'),
        'invalid-argument',
      );
      await expectFormApiErrorCode(
        () => FormApiClient(
          apiService: context.apiService,
          projectId: '$projectId/data/x',
        ).getForm('a'),
        'invalid-argument',
      );
      await expectFormApiErrorCode(
        () => FormApiClient(
          apiService: context.apiService,
          projectId: projectId,
          dataId: '../content',
        ).getForm('a'),
        'invalid-argument',
      );
    });

    test('a form with issues is not served', () async {
      var formId = await addForm(
        newFormTestForm()
          ..questions.v!.add(
            CvFormQuestion()
              ..id.v = 'name'
              ..type.v = formQuestionTypeText,
          ),
      );
      await expectFormApiErrorCode(
        () => apiClient.getForm(formId),
        'failed-precondition',
      );
    });

    test('add_entry: stored once, counted, listed', () async {
      var formId = await addForm(newFormTestForm());
      var uid = newUid();
      var result = await apiClient.addEntry(
        formId: formId,
        uid: uid,
        userTimestamp: userTimestamp,
        formVersion: 1,
        answers: [
          ...newFormTestCarAnswers(),
          // Not a question of the form: dropped.
          CvFormAnswer()
            ..id.v = 'nope'
            ..text.v = 'x',
        ],
      );
      expect(result.isStored, isTrue);
      expect(result.formVersion.v, 1);
      expect(result.errors.v, isNull);
      var entryId = result.entryId.v!;

      // The same entry sent again is the same entry, its answers the last
      // ones sent.
      for (var name in ['Ada', 'changed']) {
        var again = await apiClient.addEntry(
          formId: formId,
          uid: uid,
          userTimestamp: userTimestamp,
          answers: newFormTestCarAnswers(name: name),
        );
        expect(again.entryId.v, entryId);
      }

      // Someone else, by bike: no seats asked, an answer to it is dropped.
      var other = await apiClient.addEntry(
        formId: formId,
        uid: newUid(),
        userTimestamp: userTimestamp,
        answers: [
          CvFormAnswer()
            ..id.v = 'name'
            ..text.v = ' Bob ',
          CvFormAnswer()
            ..id.v = 'transport'
            ..choiceId.v = 'bike',
          CvFormAnswer()
            ..id.v = 'seats'
            ..intValue.v = 7,
          CvFormAnswer()
            ..id.v = 'ok'
            ..boolValue.v = false,
        ],
      );
      expect(other.entryId.v, isNot(entryId));

      var list = await apiClient.getEntries(formId);
      var entries = list.entries.v!;
      expect(entries.length, 2);
      var first = entries.firstWhere((entry) => entry.id.v == entryId);
      expect(first.toMap()..remove('created'), {
        'id': entryId,
        'projectId': projectId,
        'dataId': 'form',
        'formId': formId,
        'formVersion': 1,
        'userTimestamp': '2026-07-14T10:00:00.000Z',
        'userId': isNotNull,
        'answers': [
          {'id': 'name', 'text': 'changed'},
          {'id': 'transport', 'choiceId': 'car'},
          {'id': 'seats', 'int': 3},
          {'id': 'ok', 'bool': true},
          {
            'id': 'days',
            'choiceIds': ['sat', 'sun'],
          },
        ],
      });
      expect(DateTime.tryParse(first.created.v!), isNotNull);
      var second = entries.firstWhere((entry) => entry.id.v != entryId);
      expect(second.answers.v!.map((answer) => answer.toMap()), [
        {'id': 'name', 'text': 'Bob'},
        {'id': 'transport', 'choiceId': 'bike'},
        {'id': 'ok', 'bool': false},
      ]);

      var summary = list.summary.v!;
      expect(summary.toMap()..remove('lastEntry'), {
        'projectId': projectId,
        'dataId': 'form',
        'formId': formId,
        'entryCount': 2,
        'questions': {
          'name': {'answeredCount': 2},
          'transport': {
            'answeredCount': 2,
            'choiceCounts': {'car': 1, 'bike': 1},
          },
          'seats': {'answeredCount': 1, 'intSum': 3, 'intMin': 3, 'intMax': 3},
          'ok': {'answeredCount': 2, 'boolTrue': 1, 'boolFalse': 1},
          'days': {
            'answeredCount': 1,
            'choiceCounts': {'sat': 1, 'sun': 1},
          },
        },
      });
      expect(DateTime.tryParse(summary.lastEntry.v!), isNotNull);

      // A limit.
      var page = (await apiClient.getEntries(formId, limit: 1)).entries.v!;
      expect(page.length, 1);
      // The next page.
      var next = (await apiClient.getEntries(
        formId,
        limit: 1,
        before: page.single.created.v,
      )).entries.v!;
      expect(next.single.id.v, isNot(page.single.id.v));
      expect(
        (await apiClient.getEntries(
          formId,
          before: next.single.created.v,
        )).entries.v,
        isEmpty,
      );
      expect(
        (await apiClient.getAllEntries(formId)).map((entry) => entry.id.v),
        [page.single.id.v, next.single.id.v],
      );
      await expectFormApiErrorCode(
        () => apiClient.getEntries(formId, limit: 0),
        'invalid-argument',
      );
      await expectFormApiErrorCode(
        () => apiClient.getEntries(formId, before: 'yesterday'),
        'invalid-argument',
      );
    });

    test('add_entry: corrected and sent again, one entry', () async {
      var formId = await addForm(newFormTestForm());
      var uid = newUid();
      Future<String?> send(int seats) async => (await apiClient.addEntry(
        formId: formId,
        uid: uid,
        userTimestamp: userTimestamp,
        answers: newFormTestCarAnswers(seats: seats),
      )).entryId.v;
      Future<List<Object?>> seats() async {
        var list = await apiClient.getEntries(formId);
        var summary = list.summary.v!;
        return [
          for (var entry in list.entries.v!)
            entry.answers.v!.firstWhere((a) => a.id.v == 'seats').intValue.v,
          summary.entryCount.v,
          summary.questions.v!['seats']!.intSum.v,
        ];
      }

      var entryId = await send(3);
      var created = (await apiClient.getEntries(
        formId,
      )).entries.v!.single.created.v;
      expect(await send(1), entryId);
      expect(await seats(), [1, 1, 1]);
      expect(
        (await apiClient.getEntries(formId)).entries.v!.single.created.v,
        created,
      );

      // Someone else at the same time has an entry of their own.
      await apiClient.addEntry(
        formId: formId,
        uid: newUid(),
        userTimestamp: userTimestamp,
        answers: newFormTestCarAnswers(seats: 5),
      );
      expect((await seats()).skip(2), [2, 6]);

      // The form closed meanwhile: refused, the entry left as it is.
      await forms.catalog.updateForm(
        formId,
        (form) => form.status.v = formStatusClosed,
      );
      await forms.synchronize();
      await expectFormApiErrorCode(() => send(2), 'failed-precondition');
      expect((await seats()).skip(2), [2, 6]);
      await forms.catalog.updateForm(
        formId,
        (form) => form.status.v = formStatusOpen,
      );
      await forms.synchronize();

      // Withdrawn, then sent again: a new entry, counted once.
      await apiClient.withdrawEntry(
        formId: formId,
        entryId: entryId!,
        uid: uid,
      );
      expect(await send(2), entryId);
      expect((await seats()).skip(2), [2, 7]);
    });

    test('add_entry: refused answers come back, nothing stored', () async {
      var formId = await addForm(newFormTestForm());
      var result = await apiClient.addEntry(
        formId: formId,
        uid: newUid(),
        userTimestamp: userTimestamp,
        formVersion: 1,
        answers: [
          CvFormAnswer()
            ..id.v = 'transport'
            ..choiceId.v = 'car',
          CvFormAnswer()
            ..id.v = 'seats'
            ..intValue.v = 12,
        ],
      );
      expect(result.isStored, isFalse);
      expect(result.formVersion.v, 1);
      var errors = result.errorsByQuestionId;
      expect(errors.keys, unorderedEquals(['name', 'seats']));
      expect(errors['name']!.code, formAnswerErrorRequired);
      expect(errors['seats']!.code, formAnswerErrorTooHigh);
      expect(errors['seats']!.limit, 8);
      var list = await apiClient.getEntries(formId);
      expect(list.entries.v, isEmpty);
      expect(list.summary.v, isNull);
    });

    test('add_entry: a respondent id and a time', () async {
      var formId = await addForm(newFormTestForm());
      Future<Object?> add({String? uid, String? userTimestamp}) =>
          context.apiService.getApiResult<ApiFormAddEntryResult>(
            ApiRequest(command: apiCommandFormAddEntry)..setQuery(
              ApiFormAddEntryQuery()
                ..setFormRef(apiClient.formRef(formId))
                ..uid.setValue(uid)
                ..userTimestamp.setValue(userTimestamp)
                ..answers.v = newFormTestCarAnswers(),
            ),
          );
      var time = userTimestamp.toIso8601String();
      await expectFormApiErrorCode(
        () => add(userTimestamp: time),
        'invalid-argument',
      );
      await expectFormApiErrorCode(
        () => add(uid: newUid()),
        'invalid-argument',
      );
      await expectFormApiErrorCode(
        () => add(uid: newUid(), userTimestamp: 'yesterday'),
        'invalid-argument',
      );
      await expectFormApiErrorCode(
        () => add(uid: 'u' * 101, userTimestamp: time),
        'invalid-argument',
      );
    });

    test('delete_entry: the respondent, then an editor', () async {
      var formId = await addForm(newFormTestForm());
      var uid = newUid();
      var entryId = (await apiClient.addEntry(
        formId: formId,
        uid: uid,
        userTimestamp: userTimestamp,
        answers: newFormTestCarAnswers(seats: 2),
      )).entryId.v!;
      var otherId = (await apiClient.addEntry(
        formId: formId,
        uid: newUid(),
        userTimestamp: userTimestamp,
        answers: newFormTestCarAnswers(seats: 5),
      )).entryId.v!;

      // Not with another respondent id.
      await expectFormApiErrorCode(
        () => apiClient.withdrawEntry(
          formId: formId,
          entryId: entryId,
          uid: newUid(),
        ),
        'not-found',
      );
      var deleted = await apiClient.withdrawEntry(
        formId: formId,
        entryId: entryId,
        uid: uid,
      );
      expect(deleted.entryId.v, entryId);
      await expectFormApiErrorCode(
        () =>
            apiClient.withdrawEntry(formId: formId, entryId: entryId, uid: uid),
        'not-found',
      );
      var list = await apiClient.getEntries(formId);
      expect(list.entries.v!.map((entry) => entry.id.v), [otherId]);
      var summary = list.summary.v!;
      expect(summary.entryCount.v, 1);
      expect(summary.questions.v!['transport']!.choiceCount('car'), 1);
      // The lowest number left with its entry: unknown until a rebuild.
      expect(summary.questions.v!['seats']!.toMap(), {
        'answeredCount': 1,
        'intSum': 5,
        'intMax': 5,
      });

      // An editor deletes any entry.
      await apiClient.deleteEntry(formId: formId, entryId: otherId);
      list = await apiClient.getEntries(formId);
      expect(list.entries.v, isEmpty);
      expect(list.summary.v!.entryCount.v, 0);
      expect(list.summary.v!.questions.v, isEmpty);
    });

    test('a test entry: an editor, any status, not counted', () async {
      var formId = await addForm(newFormTestForm(status: formStatusDraft));
      var result = await apiClient.addEntry(
        formId: formId,
        uid: newUid(),
        userTimestamp: userTimestamp,
        answers: newFormTestCarAnswers(),
        test: true,
      );
      expect(result.isStored, isTrue);
      var list = await apiClient.getEntries(formId);
      expect(list.entries.v!.single.isTest, isTrue);
      expect(list.summary.v, isNull);
      // Deleted without touching a summary.
      await apiClient.deleteEntry(formId: formId, entryId: result.entryId.v!);
      expect((await apiClient.getEntries(formId)).entries.v, isEmpty);
    });

    test('report: open or closed, a reason, not a draft', () async {
      var formId = await addForm(newFormTestForm());
      var uid = newUid();
      var result = await apiClient.report(
        formId: formId,
        uid: uid,
        reason: formReportReasonScam,
        message: 'Asks for my bank password',
      );
      expect(result.reportId.v, isNotEmpty);
      // Closed: still reported, without a message.
      await forms.catalog.updateForm(
        formId,
        (form) => form.status.v = formStatusClosed,
      );
      await forms.synchronize();
      result = await apiClient.report(
        formId: formId,
        uid: uid,
        reason: formReportReasonOther,
      );
      expect(result.reportId.v, isNotEmpty);

      await expectFormApiErrorCode(
        () => apiClient.report(formId: formId, uid: uid, reason: 'nope'),
        'invalid-argument',
      );
      await expectFormApiErrorCode(
        () => apiClient.report(
          formId: formId,
          uid: uid,
          reason: formReportReasonSpam,
          message: 'x' * (formReportMessageMaxLength + 1),
        ),
        'invalid-argument',
      );
      var draftId = await addForm(newFormTestForm(status: formStatusDraft));
      await expectFormApiErrorCode(
        () => apiClient.report(
          formId: draftId,
          uid: newUid(),
          reason: formReportReasonSpam,
        ),
        'not-found',
      );
      await expectFormApiErrorCode(
        () => apiClient.report(
          formId: 'missing_$stamp',
          uid: newUid(),
          reason: formReportReasonSpam,
        ),
        'not-found',
      );
    });

    if (sheet) {
      group('sheet', () {
        late FormSheetServiceMemory sheets;
        var spreadsheetIndex = 0;

        setUpAll(() {
          sheets = context.sheetService!;
        });

        /// A spreadsheet shared with the server (unless [shared] is
        /// false), never used.
        String newSpreadsheet({bool shared = true}) {
          var id = 'spreadsheet_${stamp}_${++spreadsheetIndex}';
          sheets.addSpreadsheet(id, shared: shared);
          return id;
        }

        List<List<Object?>> tabOf(String spreadsheetId, String tab) =>
            sheets.spreadsheets[spreadsheetId]!.tabs[tab]!;

        /// The rows of a tab without the time of each entry.
        List<List<Object?>> rowsOf(String spreadsheetId, String tab) => [
          for (var row in tabOf(spreadsheetId, tab).skip(1)) row.sublist(1),
        ];

        Future<String> addEntry(
          String formId, {
          String name = 'Ada',
          bool test = false,
        }) async => (await apiClient.addEntry(
          formId: formId,
          uid: newUid(),
          userTimestamp: userTimestamp,
          answers: newFormTestCarAnswers(name: name),
          test: test,
        )).entryId.v!;

        const header = ['Date', 'name', 'transport', 'seats', 'ok', 'days'];

        test('get: nothing linked, the address to share with', () async {
          var formId = await addForm(newFormTestForm());
          var result = await apiClient.getSheet(formId);
          expect(result.available.v, isTrue);
          expect(result.shareWith.v, sheets.shareWithAddress);
          expect(result.sheet.v, isNull);
        });

        test('set: the answers written, the tests left out', () async {
          var formId = await addForm(newFormTestForm());
          await addEntry(formId);
          await addEntry(formId, name: 'Preview', test: true);
          await addEntry(formId, name: 'Bob');
          var spreadsheetId = newSpreadsheet();
          var result = await apiClient.setSheet(
            formId,
            spreadsheetId: spreadsheetId,
          );
          var sheet = result.sheet.v!;
          expect(sheet.spreadsheetId.v, spreadsheetId);
          expect(sheet.tab.v, 'Réponses');
          expect(sheet.isAuto, isFalse);
          expect(sheet.rowCount.v, 2);
          expect(sheet.columnList.map((column) => column.title.v), header);
          expect(sheet.timeZone.v, 'Europe/Paris');
          expect(sheet.synced.v, isNotNull);
          expect(sheet.error.v, isNull);
          var tab = tabOf(spreadsheetId, 'Réponses');
          expect(tab.first, header);
          expect(DateTime.tryParse(tab[1].first as String), isNotNull);
          // The oldest first.
          expect(rowsOf(spreadsheetId, 'Réponses'), [
            ['Ada', 'Voiture', 3, 'Oui', 'sat, sun'],
            ['Bob', 'Voiture', 3, 'Oui', 'sat, sun'],
          ]);
          // The tab of the spreadsheet left as it was.
          expect(tabOf(spreadsheetId, 'Feuille 1'), isEmpty);
          expect(
            (await apiClient.getSheet(formId)).sheet.v!.spreadsheetId.v,
            spreadsheetId,
          );
        });

        test('set: not shared, unknown, invalid', () async {
          var formId = await addForm(newFormTestForm());
          await expectFormApiErrorCode(
            () => apiClient.setSheet(
              formId,
              spreadsheetId: newSpreadsheet(shared: false),
            ),
            'permission-denied',
          );
          await expectFormApiErrorCode(
            () => apiClient.setSheet(
              formId,
              spreadsheetId: 'spreadsheet_unknown_$stamp',
            ),
            'not-found',
          );
          await expectFormApiErrorCode(
            () => apiClient.setSheet(formId, spreadsheetId: 'a/b'),
            'invalid-argument',
          );
          await expectFormApiErrorCode(
            () => apiClient.setSheet(
              formId,
              spreadsheetId: newSpreadsheet(),
              tab: 'x' * (formSheetTabMaxLength + 1),
            ),
            'invalid-argument',
          );
          expect((await apiClient.getSheet(formId)).sheet.v, isNull);
          await expectFormApiErrorCode(
            () => apiClient.syncSheet(formId),
            'failed-precondition',
          );
        });

        test('auto: a row per new entry, once', () async {
          var formId = await addForm(newFormTestForm());
          var spreadsheetId = newSpreadsheet();
          await apiClient.setSheet(
            formId,
            spreadsheetId: spreadsheetId,
            tab: 'Trajets',
            auto: true,
          );
          expect(tabOf(spreadsheetId, 'Trajets'), [header]);
          sheets.writes.clear();
          var uid = newUid();
          for (var i = 0; i < 2; i++) {
            // Sent twice: one entry, one row.
            await apiClient.addEntry(
              formId: formId,
              uid: uid,
              userTimestamp: userTimestamp,
              answers: newFormTestCarAnswers(),
            );
          }
          await addEntry(formId, name: 'Preview', test: true);
          expect(sheets.writes, ['append $spreadsheetId Trajets']);
          expect(rowsOf(spreadsheetId, 'Trajets'), [
            ['Ada', 'Voiture', 3, 'Oui', 'sat, sun'],
          ]);
          var sheet = (await apiClient.getSheet(formId)).sheet.v!;
          expect(sheet.rowCount.v, 1);
          expect(sheet.tab.v, 'Trajets');
        });

        test('auto: the form changed, the tab written again', () async {
          var formId = await addForm(newFormTestForm());
          var spreadsheetId = newSpreadsheet();
          await addEntry(formId);
          await apiClient.setSheet(
            formId,
            spreadsheetId: spreadsheetId,
            auto: true,
          );
          await forms.catalog.updateForm(formId, (form) {
            form.questions.v = [
              ...form.questionList,
              CvFormQuestion()
                ..id.v = 'phone'
                ..type.v = formQuestionTypeText
                ..text.v = 'Téléphone',
            ];
          });
          await forms.synchronize();
          sheets.writes.clear();
          await apiClient.addEntry(
            formId: formId,
            uid: newUid(),
            userTimestamp: userTimestamp,
            answers: [
              ...newFormTestCarAnswers(name: 'Bob'),
              CvFormAnswer()
                ..id.v = 'phone'
                ..text.v = '0102030405',
            ],
          );
          expect(sheets.writes, ['write $spreadsheetId Réponses']);
          expect(tabOf(spreadsheetId, 'Réponses').first, [
            ...header,
            'Téléphone',
          ]);
          expect(rowsOf(spreadsheetId, 'Réponses'), [
            ['Ada', 'Voiture', 3, 'Oui', 'sat, sun', null],
            ['Bob', 'Voiture', 3, 'Oui', 'sat, sun', '0102030405'],
          ]);
        });

        test('auto: an entry corrected or deleted, the tab written '
            'again', () async {
          var formId = await addForm(newFormTestForm());
          var spreadsheetId = newSpreadsheet();
          await apiClient.setSheet(
            formId,
            spreadsheetId: spreadsheetId,
            auto: true,
          );
          var uid = newUid();
          Future<String> send(String name) async => (await apiClient.addEntry(
            formId: formId,
            uid: uid,
            userTimestamp: userTimestamp,
            answers: newFormTestCarAnswers(name: name),
          )).entryId.v!;
          List<Object?> names() => [
            for (var row in rowsOf(spreadsheetId, 'Réponses')) row.first,
          ];

          var entryId = await send('Ada');
          var bobId = await addEntry(formId, name: 'Bob');
          await addEntry(formId, name: 'Cleo');
          sheets.writes.clear();
          expect(await send('Ada L.'), entryId);
          expect(sheets.writes, ['write $spreadsheetId Réponses']);
          expect(names(), ['Ada L.', 'Bob', 'Cleo']);

          // Withdrawn by its respondent, deleted by an editor.
          await apiClient.withdrawEntry(
            formId: formId,
            entryId: entryId,
            uid: uid,
          );
          expect(names(), ['Bob', 'Cleo']);
          await apiClient.deleteEntry(formId: formId, entryId: bobId);
          expect(names(), ['Cleo']);
          var sheet = (await apiClient.getSheet(formId)).sheet.v!;
          expect(sheet.rowCount.v, 1);
          expect(sheet.error.v, isNull);

          // Google out of reach: deleted anyway, the sheet says it is late.
          var danId = await addEntry(formId, name: 'Dan');
          sheets.unavailable = true;
          try {
            await apiClient.deleteEntry(formId: formId, entryId: danId);
          } finally {
            sheets.unavailable = false;
          }
          expect((await apiClient.getEntries(formId)).entries.v!.length, 1);
          sheet = (await apiClient.getSheet(formId)).sheet.v!;
          expect(sheet.error.v, isNotNull);
          expect(names(), ['Cleo', 'Dan']);
        });

        test('not auto: a delete leaves the tab until the next sync', () async {
          var formId = await addForm(newFormTestForm());
          var entryId = await addEntry(formId);
          var spreadsheetId = newSpreadsheet();
          await apiClient.setSheet(formId, spreadsheetId: spreadsheetId);
          sheets.writes.clear();
          await apiClient.deleteEntry(formId: formId, entryId: entryId);
          expect(sheets.writes, isEmpty);
          expect(rowsOf(spreadsheetId, 'Réponses'), hasLength(1));
          await apiClient.syncSheet(formId);
          expect(rowsOf(spreadsheetId, 'Réponses'), isEmpty);
        });

        test('auto: Google out of reach, the entry kept', () async {
          var formId = await addForm(newFormTestForm());
          var spreadsheetId = newSpreadsheet();
          await apiClient.setSheet(
            formId,
            spreadsheetId: spreadsheetId,
            auto: true,
          );
          sheets.unavailable = true;
          try {
            await addEntry(formId);
          } finally {
            sheets.unavailable = false;
          }
          var result = await apiClient.getSheet(formId);
          expect(result.sheet.v!.error.v, isNotNull);
          expect(result.sheet.v!.errorTime.v, isNotNull);
          expect(rowsOf(spreadsheetId, 'Réponses'), isEmpty);
          // The next entry writes both.
          sheets.writes.clear();
          await addEntry(formId, name: 'Bob');
          expect(sheets.writes, ['write $spreadsheetId Réponses']);
          expect(rowsOf(spreadsheetId, 'Réponses').map((row) => row.first), [
            'Ada',
            'Bob',
          ]);
          var sheet = (await apiClient.getSheet(formId)).sheet.v!;
          expect(sheet.error.v, isNull);
          expect(sheet.rowCount.v, 2);

          // A sync failing says so.
          sheets.unavailable = true;
          try {
            await expectFormApiErrorCode(
              () => apiClient.syncSheet(formId),
              'unavailable',
            );
          } finally {
            sheets.unavailable = false;
          }
          expect(
            (await apiClient.getSheet(formId)).sheet.v!.error.v,
            isNotNull,
          );
        });

        test('sync: a deleted entry gone from the tab', () async {
          var formId = await addForm(newFormTestForm());
          var spreadsheetId = newSpreadsheet();
          var entryId = await addEntry(formId);
          await addEntry(formId, name: 'Bob');
          await apiClient.setSheet(formId, spreadsheetId: spreadsheetId);
          await apiClient.deleteEntry(formId: formId, entryId: entryId);
          var result = await apiClient.syncSheet(formId);
          expect(result.sheet.v!.rowCount.v, 1);
          expect(rowsOf(spreadsheetId, 'Réponses').map((row) => row.first), [
            'Bob',
          ]);
        });

        test('a spreadsheet for one form at a time', () async {
          var formId = await addForm(newFormTestForm());
          var otherFormId = await addForm(newFormTestForm());
          var spreadsheetId = newSpreadsheet();
          var otherSpreadsheetId = newSpreadsheet();
          await apiClient.setSheet(formId, spreadsheetId: spreadsheetId);
          await expectFormApiErrorCode(
            () => apiClient.setSheet(otherFormId, spreadsheetId: spreadsheetId),
            'failed-precondition',
          );
          // Linked again by its own form: fine.
          await apiClient.setSheet(formId, spreadsheetId: spreadsheetId);
          // Another spreadsheet releases the first one.
          await apiClient.setSheet(formId, spreadsheetId: otherSpreadsheetId);
          await apiClient.setSheet(otherFormId, spreadsheetId: spreadsheetId);
          // Unlinked, its spreadsheet is free.
          var unlinked = await apiClient.setSheet(
            otherFormId,
            spreadsheetId: null,
          );
          expect(unlinked.sheet.v, isNull);
          expect((await apiClient.getSheet(otherFormId)).sheet.v, isNull);
          await apiClient.setSheet(formId, spreadsheetId: spreadsheetId);
        });
      });
    }

    if (stranger) {
      group('stranger', () {
        late String formId;
        late String entryId;
        setUpAll(() async {
          formId = await addForm(newFormTestForm());
          entryId = (await apiClient.addEntry(
            formId: formId,
            uid: newUid(),
            userTimestamp: userTimestamp,
            answers: newFormTestCarAnswers(),
          )).entryId.v!;
          await context.signInStranger!(true);
        });
        tearDownAll(() async {
          await context.signInStranger!(false);
        });

        test('answers, but reads no entry and deletes none', () async {
          expect((await apiClient.getForm(formId)).open.v, isTrue);
          var result = await apiClient.addEntry(
            formId: formId,
            uid: newUid(),
            userTimestamp: userTimestamp,
            answers: newFormTestCarAnswers(),
          );
          expect(result.isStored, isTrue);
          await expectFormApiErrorCode(
            () => apiClient.getEntries(formId),
            'permission-denied',
          );
          await expectFormApiErrorCode(
            () => apiClient.deleteEntry(formId: formId, entryId: entryId),
            'permission-denied',
          );
          await expectFormApiErrorCode(
            () => apiClient.addEntry(
              formId: formId,
              uid: newUid(),
              userTimestamp: userTimestamp,
              answers: newFormTestCarAnswers(),
              test: true,
            ),
            'permission-denied',
          );
          // Nor the sheet of the form.
          await expectFormApiErrorCode(
            () => apiClient.getSheet(formId),
            'permission-denied',
          );
          await expectFormApiErrorCode(
            () => apiClient.setSheet(formId, spreadsheetId: null),
            'permission-denied',
          );
          await expectFormApiErrorCode(
            () => apiClient.syncSheet(formId),
            'permission-denied',
          );
        });
      });
    }
  });
}
