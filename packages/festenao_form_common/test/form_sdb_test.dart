import 'package:festenao_common/festenao_sdb.dart';
import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:festenao_form_common/test/form_server_test_runner.dart';
import 'package:test/test.dart';
import 'package:tkcms_common/tkcms_firestore.dart'
    show tkCmsIsValidStrictDocumentId;

void main() {
  late SdbDatabase db;
  late FormCatalogSdb catalog;
  setUp(() async {
    db = await newSdbFactoryMemory().openDatabase(
      'forms.db',
      options: formOpenDatabaseOptions,
    );
    catalog = FormCatalogSdb(db: db);
  });
  tearDown(() async {
    await db.close();
  });

  test('add: version 1, an id the api takes, its times', () async {
    var form = await catalog.addForm(
      newFormTestForm(status: formStatusDraft)..version.v = 12,
    );
    expect(tkCmsIsValidStrictDocumentId(form.id), isTrue, reason: form.id);
    expect(form.version.v, 1);
    expect(form.created.v, isNotNull);
    expect(form.updated.v, form.created.v);
    var read = (await catalog.getForm(form.id))!;
    expect(read.name.v, 'Trajets');
    expect(read.effectiveStatus, formStatusDraft);
    expect(read.questionList.length, 6);
    expect(formDefinitionIssues(read), isEmpty);
    // What a player reads: the definition, not the times.
    expect(read.toFormDefinition().toMap().keys, [
      'name',
      'thankYou',
      'status',
      'questions',
      'version',
    ]);
  });

  test('update: the version moves with the definition only', () async {
    var id = (await catalog.addForm(newFormTestForm())).id;
    var same = (await catalog.updateForm(
      id,
      (form) => form.name.v = 'Trajets',
    ))!;
    expect(same.version.v, 1);
    expect(same.updated.v, same.created.v);

    var changed = (await catalog.updateForm(id, (form) {
      form.name.v = 'Venir';
      // The version is the catalog's.
      form.version.v = 40;
    }))!;
    expect(changed.version.v, 2);
    expect(changed.name.v, 'Venir');
    expect((await catalog.getForm(id))!.version.v, 2);

    var questions = (await catalog.updateForm(
      id,
      (form) => form.questions.v = [
        ...form.questionList,
        CvFormQuestion()
          ..id.v = 'note'
          ..type.v = formQuestionTypeText,
      ],
    ))!;
    expect(questions.version.v, 3);
    expect(questions.question('note'), isNotNull);

    expect(await catalog.updateForm('nope', (form) {}), isNull);
  });

  test('set the definition: what an editor saves', () async {
    var form = await catalog.addForm(
      SdbForm()
        ..name.v = 'Trajets'
        ..welcome.v = 'Bienvenue'
        ..questions.v = [
          CvFormQuestion()
            ..id.v = 'a'
            ..type.v = formQuestionTypeText,
        ],
    );
    var created = form.created.v;
    // The same definition: nothing written.
    var same = await catalog.setFormDefinition(form.id, form);
    expect(same!.version.v, 1);
    // A field removed, a question added, a version the editor made up.
    var edited = CvFormDefinition()
      ..name.v = 'Trajets 2'
      ..version.v = 42
      ..status.v = formStatusOpen
      ..questions.v = [
        CvFormQuestion()
          ..id.v = 'a'
          ..type.v = formQuestionTypeText,
        CvFormQuestion()
          ..id.v = 'b'
          ..type.v = formQuestionTypeBool,
      ];
    var saved = await catalog.setFormDefinition(form.id, edited);
    expect(saved!.version.v, 2);
    var read = (await catalog.getForm(form.id))!;
    expect(read.toFormDefinition().toMap(), {
      'name': 'Trajets 2',
      'status': 'open',
      'questions': [
        {'id': 'a', 'type': 'text'},
        {'id': 'b', 'type': 'bool'},
      ],
      'version': 2,
    });
    expect(read.welcome.v, isNull);
    expect(read.created.v, created);
    expect(await catalog.setFormDefinition('none', edited), isNull);
  });

  test('list and delete', () async {
    var first = (await catalog.addForm(SdbForm()..name.v = 'B')).id;
    var second = (await catalog.addForm(SdbForm()..name.v = 'A')).id;
    expect((await catalog.getForms()).map((form) => form.id).toSet(), {
      first,
      second,
    });
    expect((await catalog.onForms().first).length, 2);
    expect((await catalog.onForm(first).first)!.name.v, 'B');
    await catalog.deleteForm(first);
    expect((await catalog.getForms()).map((form) => form.id), [second]);
    expect(await catalog.getForm(first), isNull);
  });
}
