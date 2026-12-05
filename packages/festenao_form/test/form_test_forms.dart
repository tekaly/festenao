import 'package:festenao_form/festenao_form.dart';

/// A question of [type] and [id], configured by [build].
CvFormQuestion testQuestion(
  String id,
  String type, {
  bool required = false,
  List<String>? choices,
  String? otherChoice,
  List<CvFormQuestionCondition>? conditions,
}) => CvFormQuestion()
  ..id.v = id
  ..type.v = type
  ..required.setValue(required ? true : null)
  ..choices.setValue(
    choices == null
        ? null
        : [
            for (var choice in choices)
              CvFormQuestionChoice()
                ..id.v = choice
                ..text.v = choice.toUpperCase()
                ..otherType.setValue(
                  choice == otherChoice ? formOtherTypeText : null,
                ),
          ],
  )
  ..conditions.setValue(conditions);

/// The condition "[questionId] has one of [choiceIds]" (or is [boolValue]).
CvFormQuestionCondition testCondition(
  String questionId, {
  List<String>? choiceIds,
  bool? boolValue,
}) => CvFormQuestionCondition()
  ..questionId.v = questionId
  ..choiceIds.setValue(choiceIds)
  ..boolValue.setValue(boolValue);

/// A form of [questions].
CvFormDefinition testForm(List<CvFormQuestion> questions) =>
    CvFormDefinition()..questions.v = questions;

/// A text answer.
CvFormAnswer textAnswer(String id, String text) => CvFormAnswer()
  ..id.v = id
  ..text.v = text;

/// A single choice answer, with the free text of an "other" choice.
CvFormAnswer choiceAnswer(String id, String choiceId, {String? other}) =>
    CvFormAnswer()
      ..id.v = id
      ..choiceId.v = choiceId
      ..text.setValue(other);

/// A multiple choice answer.
CvFormAnswer choicesAnswer(String id, List<String> choiceIds) => CvFormAnswer()
  ..id.v = id
  ..choiceIds.v = choiceIds;

/// A yes or no answer.
CvFormAnswer boolAnswer(String id, bool value) => CvFormAnswer()
  ..id.v = id
  ..boolValue.v = value;

/// An integer answer.
CvFormAnswer intAnswer(String id, int value) => CvFormAnswer()
  ..id.v = id
  ..intValue.v = value;

/// A car pooling form: a choice, a question shown for the drivers, one
/// shown for those with seats, an information, a remark.
CvFormDefinition carPoolForm() => testForm([
  testQuestion(
    'transport',
    formQuestionTypeChoice,
    required: true,
    choices: ['car', 'train', 'other'],
    otherChoice: 'other',
  ),
  testQuestion(
    'pool',
    formQuestionTypeBool,
    required: true,
    conditions: [
      testCondition('transport', choiceIds: ['car']),
    ],
  ),
  testQuestion(
      'seats',
      formQuestionTypeInt,
      required: true,
      conditions: [testCondition('pool', boolValue: true)],
    )
    ..intMin.v = 1
    ..intMax.v = 8,
  testQuestion('thanks', formQuestionTypeInformation),
  testQuestion('note', formQuestionTypeText),
]);
