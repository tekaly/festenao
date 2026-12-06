import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_flutter/festenao_form_flutter.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
