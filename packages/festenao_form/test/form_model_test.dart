import 'package:cv/cv.dart';
import 'package:festenao_form/festenao_form.dart';
import 'package:test/test.dart';

void main() {
  setUpAll(initFormBuilders);

  test('a form round trips through its map, with the new field names', () {
    var form = CvFormDefinition()
      ..name.v = 'Trajets'
      ..status.v = formStatusOpen
      ..version.v = 3
      ..questions.v = [
        CvFormQuestion()
          ..id.v = 'transport'
          ..type.v = formQuestionTypeChoice
          ..text.v = 'Comment venez-vous ?'
          ..required.v = true
          ..choices.v = [
            CvFormQuestionChoice()
              ..id.v = 'car'
              ..text.v = 'Voiture',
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
          ..intPresets.v = [1, 2, 3]
          ..conditions.v = [
            CvFormQuestionCondition()
              ..questionId.v = 'transport'
              ..choiceIds.v = ['car'],
          ],
      ];
    var map = form.toMap();
    expect(map, {
      'name': 'Trajets',
      'status': 'open',
      'version': 3,
      'questions': [
        {
          'id': 'transport',
          'type': 'choice',
          'text': 'Comment venez-vous ?',
          'required': true,
          'choices': [
            {'id': 'car', 'text': 'Voiture'},
            {'id': 'other', 'text': 'Autre', 'otherType': 'text'},
          ],
        },
        {
          'id': 'seats',
          'type': 'int',
          'intMin': 0,
          'intMax': 8,
          'intPresets': [1, 2, 3],
          'conditions': [
            {
              'questionId': 'transport',
              'choiceIds': ['car'],
            },
          ],
        },
      ],
    });
    var read = map.cv<CvFormDefinition>();
    expect(read, form);
    expect(read.question('seats')!.conditions.v!.single.allChoiceIds, {'car'});
    expect(read.question('transport')!.choice('other')!.allowsOther, isTrue);
    expect(read.question('transport')!.choice('car')!.allowsOther, isFalse);
    expect(read.question('nope'), isNull);
  });

  test('an answer keeps the stored keys int and bool', () {
    var answer = CvFormAnswer()
      ..id.v = 'q'
      ..intValue.v = 4
      ..boolValue.v = false
      ..date.v = '2026-07-14'
      ..choiceIds.v = ['a'];
    expect(answer.toMap(), {
      'id': 'q',
      'int': 4,
      'bool': false,
      'date': '2026-07-14',
      'choiceIds': ['a'],
    });
    expect(answer.toMap().cv<CvFormAnswer>(), answer);
  });

  test('defaults: a draft, one question per screen, optional questions', () {
    var form = CvFormDefinition();
    expect(form.effectiveStatus, formStatusDraft);
    expect(form.effectiveLayout, formLayoutScreens);
    expect(form.effectiveLanguage, 'fr');
    expect(form.questionList, isEmpty);
    var question = CvFormQuestion()..type.v = formQuestionTypeInformation;
    expect(question.isRequired, isFalse);
    expect(question.hasAnswer, isFalse);
    expect(question.isChoice, isFalse);
    expect(
      (CvFormQuestion()..type.v = formQuestionTypeChoiceMulti).isChoice,
      isTrue,
    );
  });

  test('open: its status, then its schedule', () {
    var now = DateTime.utc(2026, 6, 1, 12);
    var form = CvFormDefinition();
    expect(form.isOpenAt(now), isFalse);
    form.status.v = formStatusOpen;
    expect(form.isOpenAt(now), isTrue);
    form.openAt.v = '2026-06-01T13:00:00.000Z';
    expect(form.isOpenAt(now), isFalse);
    form.openAt.v = '2026-06-01T11:00:00.000Z';
    form.closeAt.v = '2026-06-01T12:00:00.000Z';
    expect(form.isOpenAt(now), isFalse);
    form.closeAt.v = '2026-06-01T12:00:01.000Z';
    expect(form.isOpenAt(now), isTrue);
    form.status.v = formStatusClosed;
    expect(form.isOpenAt(now), isFalse);
  });

  test('the definition of a record: only what a player reads', () {
    var record = _Record()
      ..name.v = 'Inscription'
      ..secret.v = 'sheet id'
      ..questions.v = [
        CvFormQuestion()
          ..id.v = 'a'
          ..type.v = formQuestionTypeText,
      ];
    var definition = record.toFormDefinition();
    expect(definition.toMap(), {
      'name': 'Inscription',
      'questions': [
        {'id': 'a', 'type': 'text'},
      ],
    });
    // A copy: changing it leaves the record alone.
    definition.questions.v!.single.text.v = 'changed';
    expect(record.questions.v!.single.text.v, isNull);
  });
}

/// A stored form: the definition and a field no player reads.
class _Record extends CvModelBase with CvFormDefinitionMixin {
  final secret = CvField<String>('secret');

  @override
  CvFields get fields => [...formDefinitionFields, secret];
}
