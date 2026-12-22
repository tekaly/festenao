---
name: festenao-form
description: >-
  Use when defining, playing, validating or storing a form or a survey
  (tkform) with festenao_form, pure Dart: CvFormDefinition and
  CvFormDefinitionMixin (name, status, openAt/closeAt, layout, questions,
  version), CvFormQuestion (type text/int/bool/choice/choice_multi/date/
  information, required, choices with an "other" free value, intMin/intMax,
  dateMin/dateMax, conditions, tags), CvFormAnswer, the "show when"
  conditions (formShownQuestions), the validation shared by a player and a
  server (formValidateAnswers, FormAnswerError codes), the checks of an
  editor (formDefinitionIssues), FormPlayerController (one question per
  screen or one page), the answers as a table for a csv or a spreadsheet
  (formExportTable, formExportColumns, formExportCell), and reading the
  first survey model (formDefinitionFromSurveyMap).
---

# Forms core (festenao_form)

The definition of a form, its answers and their rules, without any ui or
backend: a player (Flutter, a web page), an editor and a server all import
it, so an answer refused on the server is refused the same way in the form.

## Guidelines

* Dependency (git, not on pub.dev), then
  `import 'package:festenao_form/festenao_form.dart';`:
  ```yaml
  dependencies:
    festenao_form:
      git:
        url: https://github.com/tekaly/festenao
        path: packages/festenao_form
      version: '>=0.1.0'
  ```
* Call `initFormBuilders()` once before reading a form or an answer from a
  map (`map.cv<CvFormDefinition>()`).
* A stored form mixes `CvFormDefinitionMixin` in its record and lists
  `formDefinitionFields` in its `fields`; `toFormDefinition()` gives what a
  player may read (nothing else of the record).
* Ids (`CvFormQuestion.id`, `CvFormQuestionChoice.id`) are what answers and
  exports hold: letters, digits, `_`, `-` (`formIsValidId`), never changed
  once a form has answers.
* A question is optional unless `required` is true. An `information` takes
  no answer.
* Conditions: a question without any always shows; with some, it shows when
  one holds. A condition names an **earlier** question and its choices
  (`choiceId`, `choiceIds`), a yes or no (`boolValue`), or nothing (any
  answer). Hiding a question hides the ones that depend on it.
* Validate with `formValidateAnswers(form, answers)` in the player before
  sending **and** on the server before storing: it returns the answers to
  keep (normalized, hidden and unknown questions dropped) and the errors by
  question id. Map `FormAnswerError.code` (`formAnswerError*`) to a message,
  with a generic one for a code you do not know.
* An `int` answer is within `intMin` and `intMax`, and within
  ±`formIntMaxValue` (2^53 - 1) without them: the sums stay right.
* Dates are `yyyy-MM-dd` strings, `openAt` and `closeAt` ISO 8601 UTC
  strings (`isOpenAt(now)`).
* Before opening a form, `formDefinitionIssues(form)` must be empty.
* **Exports** (a csv, a Google sheet) share one table:
  `formExportTable(form, entries, formatTime:, texts:)` with
  `FormExportEntry(time:, answers:)`, the oldest first, gives a header
  (`Date`, then a column per answerable question in form order, its
  title `sheetColumn` else its text, then the ids of questions deleted
  since; a repeated title gets ` (2)`) and a row per entry. A cell holds
  the `sheetValue` (else the text) of the choices, joined by `, `, the
  free value of an "other" in its place, yes or no
  (`FormExportTexts.of(language)`), an `int` as a number. Times default
  to local `yyyy-MM-dd HH:mm:ss` (`formExportTimeText`). A text
  starting with `=` stays a text: a csv writer prefixes it (festenao
  form flutter `formCsvCell`), a sheet is written in `RAW`.

## Example

```dart
initFormBuilders();
var form = CvFormDefinition()
  ..name.v = 'Covoiturage'
  ..status.v = formStatusOpen
  ..questions.v = [
    CvFormQuestion()
      ..id.v = 'car'
      ..type.v = formQuestionTypeBool
      ..text.v = 'Venez-vous en voiture ?'
      ..required.v = true,
    CvFormQuestion()
      ..id.v = 'seats'
      ..type.v = formQuestionTypeInt
      ..text.v = 'Places libres'
      ..intMin.v = 0
      ..intMax.v = 8
      ..conditions.v = [
        CvFormQuestionCondition()
          ..questionId.v = 'car'
          ..boolValue.v = true,
      ],
  ];
assert(formDefinitionIssues(form).isEmpty);

// One question per screen.
var player = FormPlayerController(form: form);
player.setAnswer('car', CvFormAnswer()..boolValue.v = true);
player.next(); // true: on `seats`, shown because of the yes
player.setAnswer('seats', CvFormAnswer()..intValue.v = 12);
player.next(); // false: too_high, limit 8
player.shownErrorOf(player.current!)!.code; // formAnswerErrorTooHigh
player.setAnswer('seats', CvFormAnswer()..intValue.v = 3);
player.next(); // true, player.isAtEnd
var answers = player.entryAnswers; // what to send

// On the server.
var validation = formValidateAnswers(form, answers);
if (validation.isValid && form.isOpenAt(DateTime.timestamp())) {
  // store validation.answers
}
```

`FormPlayerController.addListener` has the shape of a `Listenable`: wrap it
in the one of the ui library (`ListenableBuilder`).

## The first survey model

`formDefinitionFromSurveyMap(map)` reads a survey stored with the old names
(`answerType`, `answerEmptyAllowed`, `answerChoices`, `answerInt*`,
`conditions.list` of `answerChoiceId`, `otherAnswerType`): same ids, same
sheet columns, the new field names.
