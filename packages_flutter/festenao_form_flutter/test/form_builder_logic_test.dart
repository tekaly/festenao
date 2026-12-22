import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_api.dart';
import 'package:festenao_form_flutter/festenao_form_flutter.dart';
import 'package:flutter_test/flutter_test.dart';

import 'src/form_builder_fixtures.dart';

void main() {
  setUpAll(initFormBuilders);

  test('a new id: read from the text, valid, unique', () {
    String id(String? text, [Set<String> taken = const {}]) =>
        formBuilderNewId(text, taken: taken, fallback: 'q');
    expect(id('Votre moyen de transport ?'), 'votre_moyen_de_transport');
    expect(id('Été à Noël, 2 œufs'), 'ete_a_noel_2_oeufs');
    expect(id('  --Car--  '), 'car');
    expect(id('Car', {'car'}), 'car_2');
    expect(id('Car', {'car', 'car_2'}), 'car_3');
    expect(id(''), 'q1');
    expect(id(null, {'q1'}), 'q2');
    expect(id('???'), 'q1');
    var long = id('Combien de places libres avez-vous dans la voiture ?');
    expect(long.length, lessThanOrEqualTo(formBuilderIdTextLength));
    expect(long, 'combien_de_places_libres');
    expect(id('abcdefghijklmnopqrstuvw xyz'), 'abcdefghijklmnopqrstuvw');
    for (var text in ['Été', '', '日本語', 'a' * 100, '1er jour']) {
      expect(formIsValidId(id(text)), isTrue, reason: text);
    }
  });

  test('choices get an id once, from their text', () {
    var question = CvFormQuestion()
      ..type.v = formQuestionTypeChoice
      ..choices.v = [
        CvFormQuestionChoice()
          ..id.v = 'car'
          ..text.v = 'Voiture (renamed)',
        CvFormQuestionChoice()..text.v = 'Vélo',
        CvFormQuestionChoice()..text.v = 'Car',
        CvFormQuestionChoice(),
      ];
    formBuilderFillChoiceIds(question);
    expect(
      [for (var choice in question.choices.v!) choice.id.v],
      ['car', 'velo', 'car_2', 'c1'],
    );
  });

  test('a question keeps what its type uses', () {
    var question = CvFormQuestion()
      ..id.v = 'q'
      ..type.v = formQuestionTypeText
      ..text.v = 'Name'
      ..hint.v = '  '
      ..required.v = false
      ..textFormat.v = formTextFormatEmail
      ..intMin.v = 1
      ..intPresets.v = []
      ..dateMin.v = '2026-01-01'
      ..choices.v = [CvFormQuestionChoice()..id.v = 'a'];
    formBuilderCleanQuestion(question);
    expect(question.toMap(), {
      'id': 'q',
      'type': 'text',
      'text': 'Name',
      'textFormat': 'email',
    });
    question
      ..type.v = formQuestionTypeInformation
      ..required.v = true;
    formBuilderCleanQuestion(question);
    expect(question.toMap(), {
      'id': 'q',
      'type': 'information',
      'text': 'Name',
    });
  });

  test('duplicate: the same question, an id of its own', () {
    var question = CvFormQuestion()
      ..id.v = 'seats'
      ..type.v = formQuestionTypeInt
      ..intPresets.v = [1, 2];
    var copy = formBuilderDuplicateQuestion(question, taken: {'seats'});
    expect(copy.id.v, 'seats_2');
    expect(copy.intPresets.v, [1, 2]);
    copy.intPresets.v!.add(3);
    expect(question.intPresets.v, [1, 2]);
  });

  test('a condition looks at an earlier question that has an answer', () {
    var questions = [
      CvFormQuestion()
        ..id.v = 'intro'
        ..type.v = formQuestionTypeInformation,
      CvFormQuestion()
        ..id.v = 'transport'
        ..type.v = formQuestionTypeChoice,
      CvFormQuestion()..type.v = formQuestionTypeText,
      CvFormQuestion()
        ..id.v = 'seats'
        ..type.v = formQuestionTypeInt,
    ];
    List<String?> sources(int index) => [
      for (var question in formBuilderConditionSources(questions, index))
        question.id.v,
    ];
    expect(sources(0), isEmpty);
    expect(sources(3), ['transport']);
    expect(sources(4), ['transport', 'seats']);
    expect(sources(99), ['transport', 'seats']);
  });

  test('numbers and words typed in a field', () {
    expect(formBuilderParseInts(''), isNull);
    expect(formBuilderParseInts(' 1, 2;3  4 '), [1, 2, 3, 4]);
    expect(() => formBuilderParseInts('1, two'), throwsFormatException);
    expect(formBuilderParseWords('email, phone  name'), [
      'email',
      'phone',
      'name',
    ]);
    expect(formBuilderParseWords(' , '), isNull);
    expect(formBuilderIsoDay(DateTime(2026, 7, 4)), '2026-07-04');
  });
  test('csv: a cell never read as a formula', () {
    expect(formCsvCell('=1+1'), "'=1+1");
    expect(formCsvCell('+33 6'), "'+33 6");
    expect(formCsvCell('-x'), "'-x");
    expect(formCsvCell('@a'), "'@a");
    expect(formCsvCell('Ada'), 'Ada');
    expect(formCsvCell(''), '');
    expect(formCsvCell(-3), -3);
    expect(formCsvCell(null), '');
  });

  test('csv: no formula after a separator inside a cell', () {
    // An app separating the columns with `;` (or a tab) splits there.
    expect(formCsvCell('x;=1+1'), "x;'=1+1");
    expect(formCsvCell('x\t=1+1'), "x\t'=1+1");
    expect(formCsvCell('x\n=1+1'), "x\n'=1+1");
    expect(formCsvCell('x\r\n@a'), "x\r\n'@a");
    expect(formCsvCell('a;+1;-2;@b'), "a;'+1;'-2;'@b");
    // Quoted on the way.
    expect(formCsvCell('x;"=1+1"'), "x;\"'=1+1\"");
    // From the first character on.
    expect(formCsvCell('=1;=2'), "'=1;'=2");
    expect(formCsvCell('\t=1'), "'\t'=1");
    // Left as they are: not where a cell starts.
    expect(formCsvCell('1+1=2; ok'), '1+1=2; ok');
    expect(formCsvCell('a@b.fr;c@d.fr'), 'a@b.fr;c@d.fr');
    expect(formCsvCell('Lyon - Paris\nTrain'), 'Lyon - Paris\nTrain');

    // In the file, from the answer of a public form.
    var csv = formResultsCsv(formBuilderTestRidesForm(), [
      CvFormEntry()
        ..id.v = 'e1'
        ..created.v = '2026-12-06T10:00:00.000Z'
        ..answers.v = [
          CvFormAnswer()
            ..id.v = 'transport'
            ..choiceId.v = 'x;=1+1',
        ],
    ]);
    expect(csv, isNot(contains(';=')));
    expect(csv, contains("x;'=1+1"));
  });

  test('csv: the answers, the tests left out, the oldest first', () {
    var form = CvFormDefinition()
      ..language.v = 'en'
      ..questions.v = [
        CvFormQuestion()
          ..id.v = 'name'
          ..type.v = formQuestionTypeText
          ..text.v = 'Name, first',
        CvFormQuestion()
          ..id.v = 'ok'
          ..type.v = formQuestionTypeBool
          ..text.v = 'Coming',
      ];
    CvFormEntry entry(String created, String name, {bool? test}) =>
        CvFormEntry()
          ..created.v = created
          ..test.setValue(test)
          ..answers.v = [
            CvFormAnswer()
              ..id.v = 'name'
              ..text.v = name,
            CvFormAnswer()
              ..id.v = 'ok'
              ..boolValue.v = true,
          ];
    var csv = formResultsCsv(form, [
      entry('2026-12-06T10:02:00.000Z', 'Preview', test: true),
      entry('2026-12-06T10:01:00.000Z', '=Bob'),
      entry('2026-12-06T10:00:00.000Z', 'Ada'),
    ]);
    String time(String iso) =>
        formExportTimeText(DateTime.parse(iso).toLocal());
    expect(csv.split('\r\n'), [
      'Date,"Name, first",Coming',
      '${time('2026-12-06T10:00:00.000Z')},Ada,Yes',
      '${time('2026-12-06T10:01:00.000Z')},\'=Bob,Yes',
    ]);
    var bytes = formCsvBytes('é');
    expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
    expect(bytes.length, 5);
  });

  test('csv: its file name', () {
    var now = DateTime(2027, 7, 4);
    expect(
      formResultsCsvFilename('Trajets & covoiturage', 'f1', now),
      'trajets_covoiturage_2027-07-04.csv',
    );
    expect(formResultsCsvFilename(null, 'f1', now), 'f1_2027-07-04.csv');
    expect(formResultsCsvFilename(' ?! ', 'f1', now), 'f1_2027-07-04.csv');
  });
}
