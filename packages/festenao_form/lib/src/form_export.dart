import 'form_engine.dart';
import 'form_model.dart';

/// The words of an export that depend on the language of the form: the
/// title of the time column, yes and no.
class FormExportTexts {
  /// The title of the column of the time of an entry.
  final String time;

  /// A yes ([formQuestionTypeBool]).
  final String yes;

  /// A no ([formQuestionTypeBool]).
  final String no;

  /// The words [time], [yes] and [no].
  const FormExportTexts({
    required this.time,
    required this.yes,
    required this.no,
  });

  /// In French.
  static const fr = FormExportTexts(time: 'Date', yes: 'Oui', no: 'Non');

  /// In English.
  static const en = FormExportTexts(time: 'Date', yes: 'Yes', no: 'No');

  /// The words of [language] (a form's `language`, `fr` or `en`): English
  /// for `en...`, French otherwise.
  static FormExportTexts of(String? language) =>
      (language ?? formLanguageDefault).startsWith('en') ? en : fr;
}

/// One entry to export: when it was stored and its answers.
class FormExportEntry {
  /// When it was stored, null when unknown (an empty cell).
  final DateTime? time;

  /// Its answers.
  final List<CvFormAnswer> answers;

  /// An entry stored at [time] with [answers].
  const FormExportEntry({required this.time, required this.answers});
}

/// A column of an export.
class FormExportColumn {
  /// Its title, the first row.
  final String title;

  /// The question it shows, null for the time of the entry.
  final String? questionId;

  /// A column [title] showing the question [questionId] (the time when
  /// null).
  const FormExportColumn({required this.title, this.questionId});

  @override
  String toString() => 'FormExportColumn($title, $questionId)';
}

/// The answers of a form as a table: what a csv file or a sheet holds.
class FormExportTable {
  /// The columns: the time of the entry, then one per question.
  final List<FormExportColumn> columns;

  /// One row per entry, a cell per column: a [String], an [int] or null.
  final List<List<Object?>> rows;

  /// The table of [columns] and [rows].
  const FormExportTable({required this.columns, required this.rows});

  /// The titles of the columns.
  List<String> get header => [for (var column in columns) column.title];

  /// The header then the rows.
  List<List<Object?>> get values => [header, ...rows];
}

/// The title of [question] in an export: its `sheetColumn`, else its text,
/// its title or its id.
String formExportQuestionTitle(CvFormQuestion question) {
  for (var text in [
    question.sheetColumn.v,
    question.text.v,
    question.title.v,
    question.id.v,
  ]) {
    var trimmed = text?.trim();
    if (trimmed != null && trimmed.isNotEmpty) {
      return trimmed;
    }
  }
  return '?';
}

/// The columns of an export of [form]: the time of the entry ([texts]),
/// then one per question that takes an answer, in the order of the form,
/// then one per question id met in [answers] that the form no longer has
/// (a deleted question, titled by its id). Two columns of the same title
/// get a number: `Nom (2)`.
List<FormExportColumn> formExportColumns(
  CvFormDefinitionMixin form, {
  Iterable<List<CvFormAnswer>> answers = const [],
  FormExportTexts? texts,
}) {
  texts ??= FormExportTexts.of(form.language.v);
  var titles = <String>{texts.time};
  String unique(String title) {
    var result = title;
    for (var index = 2; titles.contains(result); index++) {
      result = '$title ($index)';
    }
    titles.add(result);
    return result;
  }

  var columns = <FormExportColumn>[FormExportColumn(title: texts.time)];
  var ids = <String>{};
  for (var question in form.questionList) {
    var id = question.id.v;
    if (id == null || !question.hasAnswer || !ids.add(id)) {
      continue;
    }
    columns.add(
      FormExportColumn(
        title: unique(formExportQuestionTitle(question)),
        questionId: id,
      ),
    );
  }
  for (var list in answers) {
    for (var answer in list) {
      var id = answer.id.v;
      if (id != null && ids.add(id)) {
        columns.add(FormExportColumn(title: unique(id), questionId: id));
      }
    }
  }
  return columns;
}

/// The cell of [answer] to [question] (null when the form no longer has
/// it): a text as typed, a number as an [int], yes or no ([texts]), a day
/// `yyyy-MM-dd`, the choices by their `sheetValue` (their text when none)
/// joined by `, `, the free value of an "other" choice in place of the
/// choice. Null when there is no answer.
Object? formExportCell(
  CvFormQuestion? question,
  CvFormAnswer? answer, {
  FormExportTexts texts = FormExportTexts.fr,
}) {
  if (answer == null || formAnswerIsEmpty(answer)) {
    return null;
  }
  var choiceIds = [?answer.choiceId.v, ...?answer.choiceIds.v];
  if (choiceIds.isNotEmpty) {
    var values = <Object>[];
    for (var choiceId in choiceIds) {
      var choice = question?.choice(choiceId);
      Object? other;
      if (choice != null && choice.allowsOther) {
        other = choice.otherType.v == formOtherTypeInt
            ? answer.intValue.v
            : answer.text.v;
      }
      values.add(
        other ?? _nonEmpty(choice?.sheetValue.v) ?? choice?.text.v ?? choiceId,
      );
    }
    if (values.length == 1) {
      return values.first;
    }
    return values.join(', ');
  }
  if (answer.boolValue.v case var value?) {
    return value ? texts.yes : texts.no;
  }
  if (answer.intValue.v case var value?) {
    return value;
  }
  return answer.text.v ?? answer.date.v;
}

String? _nonEmpty(String? text) =>
    (text == null || text.trim().isEmpty) ? null : text;

String _two(int value) => value.toString().padLeft(2, '0');

/// [time] as `yyyy-MM-dd HH:mm:ss`, as it is (convert it to the time zone
/// of the reader first).
String formExportTimeText(DateTime time) =>
    '${time.year.toString().padLeft(4, '0')}-${_two(time.month)}-'
    '${_two(time.day)} ${_two(time.hour)}:${_two(time.minute)}:'
    '${_two(time.second)}';

/// The answers of [entries] to [form] as a table ([formExportColumns],
/// [formExportCell]), a row per entry in their order. The time of an entry
/// is written by [formatTime] ([formExportTimeText] of its local time by
/// default); [texts] are those of the language of the form by default.
FormExportTable formExportTable(
  CvFormDefinitionMixin form,
  Iterable<FormExportEntry> entries, {
  String Function(DateTime time)? formatTime,
  FormExportTexts? texts,
}) {
  texts ??= FormExportTexts.of(form.language.v);
  formatTime ??= (time) => formExportTimeText(time.toLocal());
  var list = entries.toList();
  var columns = formExportColumns(
    form,
    answers: [for (var entry in list) entry.answers],
    texts: texts,
  );
  var rows = <List<Object?>>[];
  for (var entry in list) {
    var answers = formAnswersById(entry.answers);
    rows.add([
      for (var column in columns)
        if (column.questionId case var questionId?)
          formExportCell(
            form.question(questionId),
            answers[questionId],
            texts: texts,
          )
        else if (entry.time case var time?)
          formatTime(time)
        else
          null,
    ]);
  }
  return FormExportTable(columns: columns, rows: rows);
}
