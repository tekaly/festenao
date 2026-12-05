import 'form_model.dart';

/// Reads a question written with the field names of the first survey
/// model (`CvSurveyQuestion`: `answerType`, `answerEmptyAllowed`,
/// `answerChoices`, `answerIntMin`, `answerIntMax`, `answerIntPresets`,
/// `conditions.list` of `questionId` and `answerChoiceId`, choices with
/// `otherAnswerType`) from its stored [map]. Ids, texts and sheet values
/// are kept as they are; a question was required unless
/// `answerEmptyAllowed`.
CvFormQuestion formQuestionFromSurveyMap(Map<Object?, Object?> map) {
  initFormBuilders();
  List<Object?> list(Object? value) => value is List ? value : const [];
  var question = CvFormQuestion()
    ..id.setValue(map['id'] as String?)
    ..type.setValue(map['answerType'] as String?)
    ..text.setValue(map['text'] as String?)
    ..hint.setValue(map['hint'] as String?)
    ..sheetColumn.setValue(map['sheetColumn'] as String?)
    ..intMin.setValue(map['answerIntMin'] as int?)
    ..intMax.setValue(map['answerIntMax'] as int?);
  if (map['answerEmptyAllowed'] != true) {
    question.required.v = true;
  }
  var presets = list(map['answerIntPresets']).whereType<int>().toList();
  if (presets.isNotEmpty) {
    question.intPresets.v = presets;
  }
  var choices = [
    for (var choice in list(map['answerChoices']).whereType<Map>())
      CvFormQuestionChoice()
        ..id.setValue(choice['id'] as String?)
        ..text.setValue(choice['text'] as String?)
        ..sheetValue.setValue(choice['sheetValue'] as String?)
        ..otherType.setValue(choice['otherAnswerType'] as String?),
  ];
  if (choices.isNotEmpty) {
    question.choices.v = choices;
  }
  var conditions = map['conditions'];
  var conditionList = [
    for (var condition in list(
      conditions is Map ? conditions['list'] : null,
    ).whereType<Map>())
      CvFormQuestionCondition()
        ..questionId.setValue(condition['questionId'] as String?)
        ..choiceId.setValue(condition['answerChoiceId'] as String?),
  ];
  if (conditionList.isNotEmpty) {
    question.conditions.v = conditionList;
  }
  return question;
}

/// Reads a form written as the first survey model stored it
/// (`CvSurveyInfoDetails`: `name`, `description`, `welcome`, `questions`
/// holding a `questions` list) from its stored [map], its questions through
/// [formQuestionFromSurveyMap]. The status, the version and what is not a
/// definition (a spreadsheet id) are left to the caller.
CvFormDefinition formDefinitionFromSurveyMap(Map<Object?, Object?> map) {
  var questions = map['questions'];
  var list = questions is Map ? questions['questions'] : null;
  return CvFormDefinition()
    ..name.setValue(map['name'] as String?)
    ..welcome.setValue(map['welcome'] as String?)
    ..description.setValue(map['description'] as String?)
    ..questions.v = [
      if (list is List)
        for (var question in list.whereType<Map>())
          formQuestionFromSurveyMap(question),
    ];
}
