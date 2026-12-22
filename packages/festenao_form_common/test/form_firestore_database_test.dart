import 'package:festenao_common/data/festenao_projects_sdb.dart';
import 'package:festenao_common/firebase/firebase_memory.dart';
import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:festenao_form_common/test/form_server_test_runner.dart';
import 'package:fs_shim/fs_memory.dart';
import 'package:test/test.dart';

Future<void> main() async {
  var firebaseContext = await festenaoInitFirebaseMemory();
  var firestore = firebaseContext.firestore;
  var database = FormFirestoreDatabase(firestore: firestore, app: 'test');
  var now = DateTime.utc(2026, 7, 14, 12);

  FsFormEntry newEntry(
    FormRef ref, {
    required String uid,
    int seats = 3,
    bool test = false,
    DateTime? created,
  }) => FsFormEntry()
    ..projectId.v = ref.projectId
    ..dataId.v = ref.dataId
    ..formId.v = ref.formId
    ..formVersion.v = 1
    ..uid.v = uid
    ..userTimestamp.v = '2026-07-14T10:00:00.000Z'
    ..answers.v = newFormTestCarAnswers(seats: seats)
    ..test.setValue(test ? true : null)
    ..created.v = Timestamp.fromDateTime(created ?? now);

  test('paths: the definitions in the project, the results outside', () {
    var ref = const FormRef(projectId: 'p1', formId: 'f1');
    expect(ref.dataId, 'form');
    expect(
      festenaoProjectFormRootDocument(app: 'test', projectId: 'p1').path,
      'app/test/project/p1/data/form',
    );
    expect(database.summaryRef(ref).path, 'app/test/form_result/p1/form/f1');
    expect(
      database.entryRef(ref, 'e1').path,
      'app/test/form_result/p1/form/f1/entry/e1',
    );
    expect(
      database
          .summaryRef(
            const FormRef(projectId: 'p1', dataId: 'orga', formId: 'f1'),
          )
          .path,
      'app/test/form_result/p1/orga/f1',
    );
  });

  test('the id of an entry: who and when', () {
    var id = formEntryId(uid: 'u1', userTimestamp: '2026-07-14T10:00:00.000Z');
    expect(id.length, 20);
    expect(RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id), isTrue);
    expect(
      formEntryId(uid: 'u1', userTimestamp: '2026-07-14T10:00:00.000Z'),
      id,
    );
    expect(
      formEntryId(uid: 'u2', userTimestamp: '2026-07-14T10:00:00.000Z'),
      isNot(id),
    );
    expect(
      formEntryId(uid: 'u1', userTimestamp: '2026-07-14T10:00:01.000Z'),
      isNot(id),
    );
  });

  test('read a form: what its editors stored, deleted is none', () async {
    var forms = await FormTestCatalog.open(
      firestore: firestore,
      app: 'test',
      projectId: 'read',
    );
    try {
      var formId = (await forms.catalog.addForm(newFormTestForm())).id;
      var ref = FormRef(projectId: 'read', formId: formId);
      // Not synced yet.
      expect(await database.readForm(ref), isNull);
      await forms.synchronize();
      var form = (await database.readForm(ref))!;
      expect(
        form.toMap(),
        (await forms.catalog.getForm(formId))!.toFormDefinition().toMap(),
      );
      // The record is where the tree of the project keeps it.
      var snapshot = await firestore
          .doc('app/test/project/read/data/form/data/form|$formId')
          .get();
      expect(snapshot.exists, isTrue);
      // Another project, another data id: none.
      expect(
        await database.readForm(FormRef(projectId: 'other', formId: formId)),
        isNull,
      );
      expect(
        await database.readForm(
          FormRef(projectId: 'read', dataId: 'orga', formId: formId),
        ),
        isNull,
      );
      await forms.catalog.deleteForm(formId);
      await forms.synchronize();
      expect(await database.readForm(ref), isNull);
    } finally {
      await forms.close();
    }
  });

  test('the forms an app opens are the ones the server reads', () async {
    // As an app does: the synced database of the project, its forms data
    // id and schema.
    var synced = await openProjectFestenaoSyncedSdb(
      fs: newFileSystemMemory(),
      app: 'test',
      sdbFactory: newSdbFactoryMemory(),
      project: SdbUserProject()..uid.v = 'app_path',
      dataId: formDataIdDefault,
      firestore: firestore,
      firebaseStorage: firebaseContext.storage,
      openOptions: formOpenDatabaseOptions,
    );
    try {
      var catalog = FormCatalogSdb(db: await synced.db.syncedSdb.database);
      var formId = (await catalog.addForm(newFormTestForm())).id;
      await synced.synchronize();
      var form = await database.readForm(
        FormRef(projectId: 'app_path', formId: formId),
      );
      expect(form!.name.v, 'Trajets');
      expect(form.version.v, 1);
      expect(form.questionList.length, 6);
    } finally {
      synced.dispose();
    }
  });

  test('add, withdraw within a day, rebuild', () async {
    var ref = const FormRef(projectId: 'p1', formId: 'f1');
    var first = await database.addEntry(
      ref,
      newEntry(ref, uid: 'u1', seats: 2),
    );
    expect(
      first.id,
      formEntryId(uid: 'u1', userTimestamp: '2026-07-14T10:00:00.000Z'),
    );
    // Sent again: the stored one, counted once.
    var again = await database.addEntry(
      ref,
      newEntry(
        ref,
        uid: 'u1',
        seats: 2,
        created: now.add(const Duration(hours: 1)),
      ),
    );
    expect(again.id, first.id);
    expect(again.answers.v![2].intValue.v, 2);
    expect(again.created.v, first.created.v);
    await database.addEntry(
      ref,
      newEntry(
        ref,
        uid: 'u2',
        seats: 6,
        created: now.add(const Duration(hours: 2)),
      ),
    );
    await database.addEntry(ref, newEntry(ref, uid: 'u3', test: true));

    var summary = (await database.getSummary(ref))!;
    expect(summary.entryCount.v, 2);
    expect(
      summary.lastEntry.v!.toDateTime(isUtc: true),
      now.add(const Duration(hours: 2)),
    );
    expect(summary.questions.v!['seats']!.toMap(), {
      'answeredCount': 2,
      'intSum': 8,
      'intMin': 2,
      'intMax': 6,
    });
    expect(summary.questions.v!['seats']!.intAverage, 4);
    expect((await database.getEntries(ref)).length, 3);
    expect((await database.getEntries(ref, limit: 1)).single.uid.v, 'u2');

    // The respondent: their own entry, for a day.
    expect(
      await database.deleteEntry(ref, first.id, uid: 'u2', now: now),
      FormEntryDeleteResult.notFound,
    );
    expect(
      await database.deleteEntry(
        ref,
        first.id,
        uid: 'u1',
        now: now.add(const Duration(hours: 24, seconds: 1)),
      ),
      FormEntryDeleteResult.tooLate,
    );
    expect((await database.getSummary(ref))!.entryCount.v, 2);
    expect(
      await database.deleteEntry(
        ref,
        first.id,
        uid: 'u1',
        now: now.add(const Duration(hours: 24)),
      ),
      FormEntryDeleteResult.deleted,
    );
    expect(
      await database.deleteEntry(ref, first.id, uid: 'u1', now: now),
      FormEntryDeleteResult.notFound,
    );
    summary = (await database.getSummary(ref))!;
    expect(summary.entryCount.v, 1);
    expect(summary.questions.v!['seats']!.toMap(), {
      'answeredCount': 1,
      'intSum': 6,
      'intMax': 6,
    });

    // Counted again from the entries: the bound is back.
    var rebuilt = await database.rebuildSummary(ref);
    expect(rebuilt.entryCount.v, 1);
    expect(rebuilt.questions.v!['seats']!.toMap(), {
      'answeredCount': 1,
      'intSum': 6,
      'intMin': 6,
      'intMax': 6,
    });
    expect((await database.getSummary(ref))!.toMap(), rebuilt.toMap());

    // An organizer: any entry, any time.
    var test = (await database.getEntries(
      ref,
    )).firstWhere((entry) => entry.isTest);
    expect(
      await database.deleteEntry(
        ref,
        test.id,
        now: now.add(const Duration(days: 30)),
      ),
      FormEntryDeleteResult.deleted,
    );
    expect((await database.getSummary(ref))!.entryCount.v, 1);
  });

  test('sent again with other answers: replaced for a day', () async {
    var ref = const FormRef(projectId: 'p1', formId: 'corrected');
    Future<FormEntryPutResult> put(
      String uid,
      int seats, {
      Duration after = Duration.zero,
    }) async => (await database.putEntry(
      ref,
      newEntry(ref, uid: uid, seats: seats, created: now.add(after)),
    )).result;
    Future<Map<String, Object?>> seats() async =>
        (await database.getSummary(ref))!.questions.v!['seats']!.toMap();

    expect(await put('u1', 3), FormEntryPutResult.added);
    expect(await put('u1', 3), FormEntryPutResult.unchanged);
    var hour = const Duration(hours: 1);
    expect(await put('u1', 1, after: hour), FormEntryPutResult.changed);
    var entry = (await database.getEntries(ref)).single;
    expect(entry.answers.v![2].intValue.v, 1);
    // Its first time: its place in the list, its day to withdraw it.
    expect(entry.created.v!.toDateTime(isUtc: true), now);
    expect((await database.getSummary(ref))!.entryCount.v, 1);
    expect(await seats(), {
      'answeredCount': 1,
      'intSum': 1,
      'intMin': 1,
      'intMax': 1,
    });

    // Someone else at the same time: their own entry.
    expect(await put('u2', 5), FormEntryPutResult.added);
    expect(await put('u2', 6), FormEntryPutResult.changed);
    var summary = (await database.getSummary(ref))!;
    expect(summary.entryCount.v, 2);
    expect(summary.questions.v!['name']!.toMap(), {'answeredCount': 2});
    // The highest number was the one corrected: a new one replaces it.
    expect(await seats(), {
      'answeredCount': 2,
      'intSum': 7,
      'intMin': 1,
      'intMax': 6,
    });
    expect((await database.rebuildSummary(ref)).toMap(), summary.toMap());

    // A day later: the entry stored no longer changes, the same answers
    // are still the same entry.
    var day = formEntryWithdrawDelay;
    var later = day + const Duration(seconds: 1);
    expect(await put('u1', 2, after: day), FormEntryPutResult.changed);
    expect(await put('u1', 4, after: later), FormEntryPutResult.tooLate);
    expect(await put('u1', 2, after: later), FormEntryPutResult.unchanged);
    expect((await seats())['intSum'], 8);

    // Withdrawn, then sent again (a retry of the device): a new entry,
    // counted once.
    var id = formEntryId(uid: 'u1', userTimestamp: '2026-07-14T10:00:00.000Z');
    expect(
      await database.deleteEntry(ref, id, uid: 'u1', now: now.add(hour)),
      FormEntryDeleteResult.deleted,
    );
    expect(await put('u1', 4, after: later), FormEntryPutResult.added);
    expect((await database.getSummary(ref))!.entryCount.v, 2);
    expect((await database.getEntries(ref)).length, 2);
    expect((await seats())['intSum'], 10);
  });

  test('sent again: a question removed since is not a change', () async {
    var ref = const FormRef(projectId: 'p1', formId: 'removed');
    var form = newFormTestForm().toFormDefinition();
    FsFormEntry entry(CvFormDefinition form, {int seats = 3}) =>
        newEntry(ref, uid: 'u1')
          ..answers.v = formValidateAnswers(
            form,
            newFormTestCarAnswers(seats: seats),
          ).answers;
    await database.putEntry(ref, entry(form), form: form);
    form.questions.v!.removeWhere((question) => question.id.v == 'ok');
    expect(
      (await database.putEntry(ref, entry(form), form: form)).result,
      FormEntryPutResult.unchanged,
    );
    expect(
      (await database.getEntries(ref)).single.answers.v!.map((a) => a.id.v),
      contains('ok'),
    );
    expect(
      (await database.putEntry(ref, entry(form, seats: 4), form: form)).result,
      FormEntryPutResult.changed,
    );
    var summary = (await database.getSummary(ref))!;
    expect(summary.questions.v!.keys, isNot(contains('ok')));
    expect(summary.questions.v!['seats']!.intSum.v, 4);
  });

  test('sent again: a test entry stays out of the summary', () async {
    var ref = const FormRef(projectId: 'p1', formId: 'preview');
    Future<FormEntryPutResult> put(int seats, {bool test = true}) async =>
        (await database.putEntry(
          ref,
          newEntry(ref, uid: 'u1', seats: seats, test: test),
        )).result;
    expect(await put(1), FormEntryPutResult.added);
    expect(await put(2), FormEntryPutResult.changed);
    expect(await database.getSummary(ref), isNull);
    // Sent for real with the same time: counted, once.
    expect(await put(2, test: false), FormEntryPutResult.changed);
    expect(await put(4, test: false), FormEntryPutResult.changed);
    var summary = (await database.getSummary(ref))!;
    expect(summary.entryCount.v, 1);
    expect(summary.questions.v!['seats']!.intSum.v, 4);
    expect(summary.lastEntry.v!.toDateTime(isUtc: true), now);
  });

  test('a project: there, missing, deleted', () async {
    var doc = firestore.doc('app/test/project/there');
    expect(await database.hasProject('there'), isFalse);
    await doc.set({'name': 'There'});
    expect(await database.hasProject('there'), isTrue);
    await doc.update({'deleted': true});
    expect(await database.hasProject('there'), isFalse);
    await doc.update({'deleted': false});
    expect(await database.hasProject('there'), isTrue);
  });

  test('summary: an entry corrected, the other bounds kept', () {
    CvFormSummary summaryOf(List<int> seats) {
      var summary = CvFormSummary();
      for (var value in seats) {
        formSummaryApply(summary, newFormTestCarAnswers(seats: value));
      }
      return summary;
    }

    Map<String, Object?> replaced(
      List<int> seats,
      List<CvFormAnswer> before,
      List<CvFormAnswer> after, {
      String questionId = 'seats',
    }) {
      var summary = summaryOf(seats);
      formSummaryReplace(summary, before: before, after: after);
      expect(summary.entryCount.v, seats.length);
      return summary.questions.v![questionId]!.toMap();
    }

    // Another answer corrected: the number, a bound, stays known.
    expect(
      replaced(
        [2, 6],
        newFormTestCarAnswers(seats: 2),
        newFormTestCarAnswers(name: 'Bob', seats: 2),
      ),
      {'answeredCount': 2, 'intSum': 8, 'intMin': 2, 'intMax': 6},
    );
    // The only number.
    expect(
      replaced([3], newFormTestCarAnswers(), newFormTestCarAnswers(seats: 1)),
      {'answeredCount': 1, 'intSum': 1, 'intMin': 1, 'intMax': 1},
    );
    // The lowest one, now the highest: the lowest is unknown until a
    // rebuild, as after a delete.
    expect(
      replaced(
        [2, 6],
        newFormTestCarAnswers(seats: 2),
        newFormTestCarAnswers(seats: 8),
      ),
      {'answeredCount': 2, 'intSum': 14, 'intMax': 8},
    );
    // Another choice.
    var bike = CvFormAnswer()
      ..id.v = 'transport'
      ..choiceId.v = 'bike';
    expect(
      replaced(
        [2, 6],
        newFormTestCarAnswers(seats: 2),
        [bike],
        questionId: 'transport',
      ),
      {
        'answeredCount': 2,
        'choiceCounts': {'car': 1, 'bike': 1},
      },
    );
  });

  test('summary: counts both ways', () {
    var summary = CvFormSummary();
    formSummaryApply(summary, newFormTestCarAnswers(seats: 4));
    formSummaryApply(summary, [
      CvFormAnswer()
        ..id.v = 'transport'
        ..choiceId.v = 'other'
        ..text.v = 'Train',
      CvFormAnswer()
        ..id.v = 'ok'
        ..boolValue.v = false,
      // Empty: not an answer.
      CvFormAnswer()..id.v = 'name',
    ]);
    expect(summary.toMap(), {
      'entryCount': 2,
      'questions': {
        'name': {'answeredCount': 1},
        'transport': {
          'answeredCount': 2,
          'choiceCounts': {'car': 1, 'other': 1},
        },
        'seats': {'answeredCount': 1, 'intSum': 4, 'intMin': 4, 'intMax': 4},
        'ok': {'answeredCount': 2, 'boolTrue': 1, 'boolFalse': 1},
        'days': {
          'answeredCount': 1,
          'choiceCounts': {'sat': 1, 'sun': 1},
        },
      },
    });
    formSummaryApply(summary, newFormTestCarAnswers(seats: 4), sign: -1);
    expect(summary.toMap(), {
      'entryCount': 1,
      'questions': {
        'transport': {
          'answeredCount': 1,
          'choiceCounts': {'other': 1},
        },
        'ok': {'answeredCount': 1, 'boolTrue': 0, 'boolFalse': 1},
      },
    });
    // Never below zero.
    formSummaryApply(summary, newFormTestCarAnswers(), sign: -1);
    formSummaryApply(summary, newFormTestCarAnswers(), sign: -1);
    expect(summary.entryCount.v, 0);
  });
}
