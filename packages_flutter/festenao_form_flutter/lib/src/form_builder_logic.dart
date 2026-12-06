import 'package:cv/cv.dart';
import 'package:festenao_form/festenao_form.dart';

const _accents = {
  'à': 'a',
  'â': 'a',
  'ä': 'a',
  'á': 'a',
  'ã': 'a',
  'å': 'a',
  'ç': 'c',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'í': 'i',
  'î': 'i',
  'ï': 'i',
  'ì': 'i',
  'ñ': 'n',
  'ô': 'o',
  'ö': 'o',
  'ó': 'o',
  'ò': 'o',
  'õ': 'o',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ú': 'u',
  'ÿ': 'y',
  'œ': 'oe',
  'æ': 'ae',
  'ß': 'ss',
};

/// The longest id [formBuilderNewId] makes from a text.
const formBuilderIdTextLength = 24;

/// An id for a new question or choice, read from its [text] (`Votre moyen
/// de transport ?` gives `votre_moyen_de_transport`): lowercase letters
/// without accents, digits and `_`, [formBuilderIdTextLength] at most, a
/// number added when it is among [taken]. [fallback] (`q`, `c`) is used
/// when [text] holds no letter nor digit. Always a valid id
/// ([formIsValidId]).
String formBuilderNewId(
  String? text, {
  required Set<String> taken,
  required String fallback,
}) {
  var buffer = StringBuffer();
  var pendingSeparator = false;
  for (var rune in (text ?? '').toLowerCase().runes) {
    var char = String.fromCharCode(rune);
    char = _accents[char] ?? char;
    var isWord = RegExp(r'^[a-z0-9]+$').hasMatch(char);
    if (isWord) {
      if (pendingSeparator && buffer.isNotEmpty) {
        buffer.write('_');
      }
      pendingSeparator = false;
      buffer.write(char);
    } else {
      pendingSeparator = true;
    }
  }
  var base = buffer.toString();
  if (base.length > formBuilderIdTextLength) {
    base = base.substring(0, formBuilderIdTextLength);
    while (base.endsWith('_')) {
      base = base.substring(0, base.length - 1);
    }
  }
  if (base.isEmpty) {
    // `q1`, `q2`...: never the bare fallback.
    for (var i = 1; ; i++) {
      var id = '$fallback$i';
      if (!taken.contains(id)) {
        return id;
      }
    }
  }
  if (!taken.contains(base)) {
    return base;
  }
  for (var i = 2; ; i++) {
    var id = '${base}_$i';
    if (!taken.contains(id)) {
      return id;
    }
  }
}

/// A copy of [question] that shares nothing with it.
CvFormQuestion formBuilderCopyQuestion(CvFormQuestion question) {
  initFormBuilders();
  return CvFormQuestion()..fromMap(question.toMap());
}

/// A copy of [question] to add after it: the same, with an id of its own
/// (not among [taken]).
CvFormQuestion formBuilderDuplicateQuestion(
  CvFormQuestion question, {
  required Set<String> taken,
}) {
  var copy = formBuilderCopyQuestion(question);
  var id = question.id.v;
  copy.id.v = formBuilderNewId(
    id == null || id.isEmpty ? question.text.v : id,
    taken: taken,
    fallback: 'q',
  );
  return copy;
}

/// Gives an id to the choices of [question] that have none (read from
/// their text), the others keep theirs: an id never changes once given,
/// the entries hold it.
void formBuilderFillChoiceIds(CvFormQuestion question) {
  var choices = question.choices.v;
  if (choices == null) {
    return;
  }
  var taken = {
    for (var choice in choices)
      if ((choice.id.v ?? '').isNotEmpty) choice.id.v!,
  };
  for (var choice in choices) {
    if ((choice.id.v ?? '').isEmpty) {
      var id = formBuilderNewId(choice.text.v, taken: taken, fallback: 'c');
      choice.id.v = id;
      taken.add(id);
    }
  }
}

/// Removes from [question] what its type does not use (the choices of a
/// question that became a text, the bounds of another type, an answer
/// required on an information), so that a type changed in the editor
/// leaves nothing behind.
void formBuilderCleanQuestion(CvFormQuestion question) {
  var type = question.type.v;
  if (!question.isChoice) {
    question.choices.clear();
  }
  if (type != formQuestionTypeInt) {
    question
      ..intMin.clear()
      ..intMax.clear()
      ..intPresets.clear();
  }
  if (type != formQuestionTypeText) {
    question.textFormat.clear();
  }
  if (type != formQuestionTypeDate) {
    question
      ..dateMin.clear()
      ..dateMax.clear();
  }
  if (!question.hasAnswer) {
    question.required.clear();
  }
  for (var field in [
    question.title,
    question.text,
    question.hint,
    question.sheetColumn,
  ]) {
    if ((field.v ?? '').trim().isEmpty) {
      field.clear();
    }
  }
  if (question.required.v == false) {
    question.required.clear();
  }
  for (var list in <CvField<List<Object?>>>[
    question.intPresets,
    question.tags,
    question.conditions,
  ]) {
    if (list.v?.isEmpty ?? false) {
      list.clear();
    }
  }
}

/// The questions of [form] a condition of the question at [index] may look
/// at: the ones before it that have an id and an answer.
List<CvFormQuestion> formBuilderConditionSources(
  List<CvFormQuestion> questions,
  int index,
) => [
  for (var i = 0; i < index && i < questions.length; i++)
    if (questions[i].hasAnswer && (questions[i].id.v ?? '').isNotEmpty)
      questions[i],
];

/// The integers written in [text] (`1, 2, 3` or `1 2 3`), null when it
/// holds none, a [FormatException] when a part is not an integer.
List<int>? formBuilderParseInts(String text) {
  var parts = text
      .split(RegExp(r'[\s,;]+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) {
    return null;
  }
  return [for (var part in parts) int.parse(part)];
}

/// The words written in [text], separated by commas or spaces (the tags of
/// a question), null when it holds none.
List<String>? formBuilderParseWords(String text) {
  var parts = text
      .split(RegExp(r'[\s,;]+'))
      .where((part) => part.isNotEmpty)
      .toList();
  return parts.isEmpty ? null : parts;
}

/// [day] as a question holds it: `2026-07-14`.
String formBuilderIsoDay(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';
