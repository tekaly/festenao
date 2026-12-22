import 'form_model.dart';

/// A needed answer is missing.
const formAnswerErrorRequired = 'required';

/// The answer holds no value of the type of its question (a text for an
/// integer question).
const formAnswerErrorType = 'type';

/// A choice id the question does not have.
const formAnswerErrorChoice = 'choice';

/// An "other" choice picked without its free value.
const formAnswerErrorOtherRequired = 'other_required';

/// An integer under [CvFormQuestion.intMin], or under the opposite of
/// [formIntMaxValue] ([FormAnswerError.limit]).
const formAnswerErrorTooLow = 'too_low';

/// An integer over [CvFormQuestion.intMax], or over [formIntMaxValue]
/// ([FormAnswerError.limit]).
const formAnswerErrorTooHigh = 'too_high';

/// A text longer than [formTextMaxLength] ([FormAnswerError.limit]).
const formAnswerErrorTooLong = 'too_long';

/// A text that is not what [CvFormQuestion.textFormat] asks (an email), or
/// a date that is not a `yyyy-MM-dd` day.
const formAnswerErrorFormat = 'format';

/// A day before [CvFormQuestion.dateMin] ([FormAnswerError.dateLimit]).
const formAnswerErrorTooEarly = 'too_early';

/// A day after [CvFormQuestion.dateMax] ([FormAnswerError.dateLimit]).
const formAnswerErrorTooLate = 'too_late';

/// Why the answer to a question is refused.
class FormAnswerError {
  /// The id of the question.
  final String questionId;

  /// One of the `formAnswerError*` codes; a code this version does not know
  /// may come from a newer server: show a generic message for it.
  final String code;

  /// The bound not respected, for [formAnswerErrorTooLow],
  /// [formAnswerErrorTooHigh] and [formAnswerErrorTooLong].
  final int? limit;

  /// The day not respected (`yyyy-MM-dd`), for [formAnswerErrorTooEarly]
  /// and [formAnswerErrorTooLate].
  final String? dateLimit;

  /// An error [code] on the question [questionId], with the bound it is
  /// about ([limit] or [dateLimit]) when it has one.
  const FormAnswerError({
    required this.questionId,
    required this.code,
    this.limit,
    this.dateLimit,
  });

  @override
  String toString() =>
      'FormAnswerError($questionId, $code'
      '${limit != null ? ', $limit' : ''}'
      '${dateLimit != null ? ', $dateLimit' : ''})';
}

/// [answers] by the id of their question; an answer without an id is left
/// out, the last one wins for a question answered twice.
Map<String, CvFormAnswer> formAnswersById(Iterable<CvFormAnswer> answers) => {
  for (var answer in answers)
    if (answer.id.v != null) answer.id.v!: answer,
};

/// Whether [answer] holds nothing: null, or none of its values set (an
/// empty text and an empty list of choices count as not set).
bool formAnswerIsEmpty(CvFormAnswer? answer) {
  if (answer == null) {
    return true;
  }
  return (answer.text.v ?? '').trim().isEmpty &&
      answer.intValue.v == null &&
      answer.boolValue.v == null &&
      (answer.date.v ?? '').isEmpty &&
      answer.choiceId.v == null &&
      (answer.choiceIds.v ?? const <String>[]).isEmpty;
}

/// Whether [condition] holds: its question is among [shownIds] (the
/// questions shown before) and the answer it has in [answers] matches.
bool _conditionHolds(
  CvFormQuestionCondition condition,
  Map<String, CvFormAnswer> answers,
  Set<String> shownIds,
) {
  var questionId = condition.questionId.v;
  if (questionId == null || !shownIds.contains(questionId)) {
    return false;
  }
  var answer = answers[questionId];
  if (formAnswerIsEmpty(answer)) {
    return false;
  }
  answer!;
  var choiceIds = condition.allChoiceIds;
  var boolValue = condition.boolValue.v;
  if (choiceIds.isEmpty && boolValue == null) {
    // Any answer shows the question.
    return true;
  }
  if (boolValue != null && answer.boolValue.v == boolValue) {
    return true;
  }
  var answered = {?answer.choiceId.v, ...?answer.choiceIds.v};
  return choiceIds.any(answered.contains);
}

/// The questions of [form] that show for [answers] (by question id), in
/// order. A question without conditions always shows; one with conditions
/// shows when any of them holds, and a condition only looks at a question
/// placed before it that shows itself: hiding a question hides the ones
/// that depend on it.
List<CvFormQuestion> formShownQuestions(
  CvFormDefinitionMixin form,
  Map<String, CvFormAnswer> answers,
) {
  var shown = <CvFormQuestion>[];
  var shownIds = <String>{};
  for (var question in form.questionList) {
    var conditions = question.conditions.v ?? const <CvFormQuestionCondition>[];
    if (conditions.isEmpty ||
        conditions.any(
          (condition) => _conditionHolds(condition, answers, shownIds),
        )) {
      shown.add(question);
      var id = question.id.v;
      if (id != null) {
        shownIds.add(id);
      }
    }
  }
  return shown;
}

final _dayRegExp = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// Whether [text] is a real day written `yyyy-MM-dd` (`2026-02-30` is not).
bool formIsDay(String text) {
  if (!_dayRegExp.hasMatch(text)) {
    return false;
  }
  var date = DateTime.tryParse('${text}T00:00:00Z');
  return date != null && date.toIso8601String().startsWith(text);
}

final _emailRegExp = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// What is kept of [answer] for [question]: only the values of its type,
/// the text trimmed, the choices in the order of the question and without
/// duplicates, the free value of an "other" choice only when one is picked.
/// Null when nothing is left (no answer, an information).
CvFormAnswer? formNormalizeAnswer(
  CvFormQuestion question,
  CvFormAnswer? answer,
) {
  if (answer == null || !question.hasAnswer) {
    return null;
  }
  var result = CvFormAnswer()..id.v = question.id.v;
  String? text() {
    var text = answer.text.v?.trim();
    return (text == null || text.isEmpty) ? null : text;
  }

  /// The free value of the "other" choices among [choiceIds].
  void other(Iterable<String> choiceIds) {
    for (var choiceId in choiceIds) {
      var otherType = question.choice(choiceId)?.otherType.v;
      if (otherType == formOtherTypeInt) {
        result.intValue.setValue(answer.intValue.v);
      } else if (otherType != null) {
        result.text.setValue(text());
      }
    }
  }

  switch (question.type.v) {
    case formQuestionTypeText:
      result.text.setValue(text());
    case formQuestionTypeInt:
      result.intValue.setValue(answer.intValue.v);
    case formQuestionTypeBool:
      result.boolValue.setValue(answer.boolValue.v);
    case formQuestionTypeDate:
      var date = answer.date.v?.trim();
      result.date.setValue((date == null || date.isEmpty) ? null : date);
    case formQuestionTypeChoice:
      var choiceId = answer.choiceId.v;
      if (choiceId != null) {
        result.choiceId.v = choiceId;
        other([choiceId]);
      }
    case formQuestionTypeChoiceMulti:
      var picked = (answer.choiceIds.v ?? const <String>[]).toSet();
      if (picked.isNotEmpty) {
        // In the order of the question, the unknown ones last (refused by
        // the validation).
        var known = [
          for (var choice
              in question.choices.v ?? const <CvFormQuestionChoice>[])
            if (picked.remove(choice.id.v)) choice.id.v!,
        ];
        result.choiceIds.v = [...known, ...picked];
        other(known);
      }
  }
  return formAnswerIsEmpty(result) ? null : result;
}

/// Why [answer] is refused for [question], null when it is accepted.
/// [answer] is read as given: normalize it first ([formNormalizeAnswer]) to
/// ignore the values of another type. No answer is accepted unless the
/// question is required.
FormAnswerError? formValidateAnswer(
  CvFormQuestion question,
  CvFormAnswer? answer,
) {
  var questionId = question.id.v ?? '';
  FormAnswerError error(String code, {int? limit, String? dateLimit}) =>
      FormAnswerError(
        questionId: questionId,
        code: code,
        limit: limit,
        dateLimit: dateLimit,
      );
  if (!question.hasAnswer) {
    return null;
  }
  if (formAnswerIsEmpty(answer)) {
    return question.isRequired ? error(formAnswerErrorRequired) : null;
  }
  answer!;

  /// An integer out of [min] and [max], or that no sum could hold
  /// ([formIntMaxValue]).
  FormAnswerError? intError(int value, {int? min, int? max}) {
    if (min == null || min < -formIntMaxValue) {
      min = -formIntMaxValue;
    }
    if (value < min) {
      return error(formAnswerErrorTooLow, limit: min);
    }
    if (max == null || max > formIntMaxValue) {
      max = formIntMaxValue;
    }
    if (value > max) {
      return error(formAnswerErrorTooHigh, limit: max);
    }
    return null;
  }

  /// The free value of an "other" choice among [choiceIds], when missing or
  /// out of bounds.
  FormAnswerError? otherError(Iterable<String> choiceIds) {
    for (var choiceId in choiceIds) {
      var otherType = question.choice(choiceId)?.otherType.v;
      if (otherType == formOtherTypeInt) {
        var value = answer.intValue.v;
        if (value == null) {
          return error(formAnswerErrorOtherRequired);
        }
        if (intError(value) case var outOfBounds?) {
          return outOfBounds;
        }
      } else if (otherType != null) {
        var text = answer.text.v?.trim() ?? '';
        if (text.isEmpty) {
          return error(formAnswerErrorOtherRequired);
        }
        if (text.length > formTextMaxLength) {
          return error(formAnswerErrorTooLong, limit: formTextMaxLength);
        }
      }
    }
    return null;
  }

  switch (question.type.v) {
    case formQuestionTypeText:
      var text = answer.text.v?.trim() ?? '';
      if (text.isEmpty) {
        return error(formAnswerErrorType);
      }
      if (text.length > formTextMaxLength) {
        return error(formAnswerErrorTooLong, limit: formTextMaxLength);
      }
      if (question.textFormat.v == formTextFormatEmail &&
          !_emailRegExp.hasMatch(text)) {
        return error(formAnswerErrorFormat);
      }
    case formQuestionTypeInt:
      var value = answer.intValue.v;
      if (value == null) {
        return error(formAnswerErrorType);
      }
      return intError(value, min: question.intMin.v, max: question.intMax.v);
    case formQuestionTypeBool:
      if (answer.boolValue.v == null) {
        return error(formAnswerErrorType);
      }
    case formQuestionTypeDate:
      var date = answer.date.v;
      if (date == null) {
        return error(formAnswerErrorType);
      }
      if (!formIsDay(date)) {
        return error(formAnswerErrorFormat);
      }
      var min = question.dateMin.v;
      if (min != null && date.compareTo(min) < 0) {
        return error(formAnswerErrorTooEarly, dateLimit: min);
      }
      var max = question.dateMax.v;
      if (max != null && date.compareTo(max) > 0) {
        return error(formAnswerErrorTooLate, dateLimit: max);
      }
    case formQuestionTypeChoice:
      var choiceId = answer.choiceId.v;
      if (choiceId == null) {
        return error(formAnswerErrorType);
      }
      if (question.choice(choiceId) == null) {
        return error(formAnswerErrorChoice);
      }
      return otherError([choiceId]);
    case formQuestionTypeChoiceMulti:
      var choiceIds = answer.choiceIds.v ?? const <String>[];
      if (choiceIds.isEmpty) {
        return error(formAnswerErrorType);
      }
      if (choiceIds.any((choiceId) => question.choice(choiceId) == null)) {
        return error(formAnswerErrorChoice);
      }
      return otherError(choiceIds);
    default:
      // A type this version does not know: nothing to check it against.
      return error(formAnswerErrorType);
  }
  return null;
}

/// Why [given], an answer as typed or received, is refused for
/// [question]: normalized ([formNormalizeAnswer]) then validated
/// ([formValidateAnswer]). Something given that holds nothing of the type
/// of the question (letters for an integer) is refused
/// ([formAnswerErrorType]), not taken as no answer.
FormAnswerError? formGivenAnswerError(
  CvFormQuestion question,
  CvFormAnswer? given,
) {
  if (!question.hasAnswer) {
    return null;
  }
  var answer = formNormalizeAnswer(question, given);
  if (answer == null && !formAnswerIsEmpty(given)) {
    return FormAnswerError(
      questionId: question.id.v ?? '',
      code: formAnswerErrorType,
    );
  }
  return formValidateAnswer(question, answer);
}

/// The answers of a form, checked: [answers] to keep and [errors] to fix.
class FormValidation {
  /// The answers kept, normalized, in the order of the questions: only
  /// those of the questions that show.
  final List<CvFormAnswer> answers;

  /// The error of each refused question, by question id.
  final Map<String, FormAnswerError> errors;

  /// The result of [formValidateAnswers].
  const FormValidation({required this.answers, required this.errors});

  /// Whether every question that shows has an accepted answer.
  bool get isValid => errors.isEmpty;
}

/// Checks [answers] against [form], as the player before sending and the
/// server before storing: each answer normalized ([formNormalizeAnswer]),
/// the answers of the questions that do not show dropped (unknown ids,
/// skipped questions, informations), the others validated
/// ([formValidateAnswer]); an answer of a wrong type is an error
/// ([formAnswerErrorType]), not a missing answer.
FormValidation formValidateAnswers(
  CvFormDefinitionMixin form,
  Iterable<CvFormAnswer> answers,
) {
  var given = formAnswersById(answers);
  // Normalized first: the conditions read what will be kept.
  var normalized = <String, CvFormAnswer>{};
  for (var question in form.questionList) {
    var id = question.id.v;
    var answer = formNormalizeAnswer(question, given[id]);
    if (id != null && answer != null) {
      normalized[id] = answer;
    }
  }
  var kept = <CvFormAnswer>[];
  var errors = <String, FormAnswerError>{};
  for (var question in formShownQuestions(form, normalized)) {
    var id = question.id.v;
    if (id == null || !question.hasAnswer) {
      continue;
    }
    var answer = normalized[id];
    var error = formGivenAnswerError(question, given[id]);
    if (error != null) {
      errors[id] = error;
    } else if (answer != null) {
      kept.add(answer);
    }
  }
  return FormValidation(answers: kept, errors: errors);
}

/// A question without an id.
const formIssueQuestionIdMissing = 'question_id_missing';

/// A question id that is not letters, digits, `_` and `-` (40 at most,
/// starting with a letter or a digit).
const formIssueQuestionIdInvalid = 'question_id_invalid';

/// Two questions with the same id.
const formIssueQuestionIdDuplicate = 'question_id_duplicate';

/// A question whose type is not one of [formQuestionTypes].
const formIssueTypeUnknown = 'type_unknown';

/// A choice question without any choice.
const formIssueChoicesMissing = 'choices_missing';

/// A choice without an id.
const formIssueChoiceIdMissing = 'choice_id_missing';

/// Two choices of a question with the same id.
const formIssueChoiceIdDuplicate = 'choice_id_duplicate';

/// A condition on a question that does not exist or comes later.
const formIssueConditionQuestion = 'condition_question';

/// A condition on a choice its question does not have.
const formIssueConditionChoice = 'condition_choice';

/// [CvFormQuestion.intMin] over [CvFormQuestion.intMax], or
/// [CvFormQuestion.dateMin] after [CvFormQuestion.dateMax], or a bound
/// that is not a day.
const formIssueRange = 'range';

/// Something wrong in the definition of a form, found by
/// [formDefinitionIssues].
class FormDefinitionIssue {
  /// One of the `formIssue*` codes.
  final String code;

  /// The position of the question in the form.
  final int questionIndex;

  /// The id of the question, when it has one.
  final String? questionId;

  /// The id of the choice the issue is about, when it is about one.
  final String? choiceId;

  /// An issue [code] on the question at [questionIndex] ([questionId] when
  /// it has an id), about its choice [choiceId] when it is about one.
  const FormDefinitionIssue({
    required this.code,
    required this.questionIndex,
    this.questionId,
    this.choiceId,
  });

  @override
  String toString() =>
      'FormDefinitionIssue($code, #$questionIndex'
      '${questionId != null ? ' $questionId' : ''}'
      '${choiceId != null ? ' / $choiceId' : ''})';
}

final _idRegExp = RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9_-]{0,39}$');

/// Whether [id] can be the id of a question or a choice: letters, digits,
/// `_` and `-`, 40 at most, starting with a letter or a digit.
bool formIsValidId(String id) => _idRegExp.hasMatch(id);

/// What is wrong in the questions of [form], in order; empty for a form a
/// player can run: ids present, valid and unique, known types, choices on
/// the choice questions, conditions on earlier questions and their choices,
/// coherent bounds. An editor shows them; a server refuses to open a form
/// that has any.
List<FormDefinitionIssue> formDefinitionIssues(CvFormDefinitionMixin form) {
  var issues = <FormDefinitionIssue>[];
  var earlier = <String, CvFormQuestion>{};
  var questions = form.questionList;
  for (var i = 0; i < questions.length; i++) {
    var question = questions[i];
    var id = question.id.v;
    void issue(String code, {String? choiceId}) => issues.add(
      FormDefinitionIssue(
        code: code,
        questionIndex: i,
        questionId: id,
        choiceId: choiceId,
      ),
    );
    if (id == null || id.isEmpty) {
      issue(formIssueQuestionIdMissing);
    } else if (!formIsValidId(id)) {
      issue(formIssueQuestionIdInvalid);
    } else if (earlier.containsKey(id)) {
      issue(formIssueQuestionIdDuplicate);
    }
    if (!formQuestionTypes.contains(question.type.v)) {
      issue(formIssueTypeUnknown);
    }
    if (question.isChoice) {
      var choices = question.choices.v ?? const <CvFormQuestionChoice>[];
      if (choices.isEmpty) {
        issue(formIssueChoicesMissing);
      }
      var choiceIds = <String>{};
      for (var choice in choices) {
        var choiceId = choice.id.v;
        if (choiceId == null || choiceId.isEmpty) {
          issue(formIssueChoiceIdMissing);
        } else if (!choiceIds.add(choiceId)) {
          issue(formIssueChoiceIdDuplicate, choiceId: choiceId);
        }
      }
    }
    for (var condition
        in question.conditions.v ?? const <CvFormQuestionCondition>[]) {
      var source = earlier[condition.questionId.v];
      if (source == null) {
        issue(formIssueConditionQuestion);
        continue;
      }
      for (var choiceId in condition.allChoiceIds) {
        if (source.choice(choiceId) == null) {
          issue(formIssueConditionChoice, choiceId: choiceId);
        }
      }
    }
    var intMin = question.intMin.v;
    var intMax = question.intMax.v;
    var dateMin = question.dateMin.v;
    var dateMax = question.dateMax.v;
    if ((intMin != null && intMax != null && intMin > intMax) ||
        (dateMin != null && !formIsDay(dateMin)) ||
        (dateMax != null && !formIsDay(dateMax)) ||
        (dateMin != null &&
            dateMax != null &&
            dateMin.compareTo(dateMax) > 0)) {
      issue(formIssueRange);
    }
    if (id != null && id.isNotEmpty) {
      earlier.putIfAbsent(id, () => question);
    }
  }
  return issues;
}
