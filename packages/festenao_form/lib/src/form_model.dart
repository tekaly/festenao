import 'package:cv/cv.dart';

/// A question answered by a text ([CvFormAnswer.text]).
const formQuestionTypeText = 'text';

/// A question answered by an integer ([CvFormAnswer.intValue]).
const formQuestionTypeInt = 'int';

/// A question answered by yes or no ([CvFormAnswer.boolValue]).
const formQuestionTypeBool = 'bool';

/// A question answered by one of its choices ([CvFormAnswer.choiceId]).
const formQuestionTypeChoice = 'choice';

/// A question answered by any number of its choices
/// ([CvFormAnswer.choiceIds]).
const formQuestionTypeChoiceMulti = 'choice_multi';

/// A question answered by a day ([CvFormAnswer.date], `yyyy-MM-dd`).
const formQuestionTypeDate = 'date';

/// A step that only shows its title and text: no answer.
const formQuestionTypeInformation = 'information';

/// The types of a question ([CvFormQuestion.type]).
const formQuestionTypes = [
  formQuestionTypeText,
  formQuestionTypeInt,
  formQuestionTypeBool,
  formQuestionTypeChoice,
  formQuestionTypeChoiceMulti,
  formQuestionTypeDate,
  formQuestionTypeInformation,
];

/// A form being written: not answerable, not readable by the public.
const formStatusDraft = 'draft';

/// A form that can be answered (within its schedule).
const formStatusOpen = 'open';

/// A form that no longer takes answers.
const formStatusClosed = 'closed';

/// The statuses of a form ([CvFormDefinitionMixin.status]).
const formStatuses = [formStatusDraft, formStatusOpen, formStatusClosed];

/// One question per screen (the default layout).
const formLayoutScreens = 'screens';

/// Every question on one page.
const formLayoutPage = 'page';

/// The layouts of a form ([CvFormDefinitionMixin.layout]).
const formLayouts = [formLayoutScreens, formLayoutPage];

/// A text answered on several lines ([CvFormQuestion.textFormat]).
const formTextFormatMultiline = 'multiline';

/// A text that must be an email address ([CvFormQuestion.textFormat]).
const formTextFormatEmail = 'email';

/// The free value of an "other" choice is a text
/// ([CvFormQuestionChoice.otherType], in [CvFormAnswer.text]).
const formOtherTypeText = 'text';

/// The free value of an "other" choice is an integer
/// ([CvFormQuestionChoice.otherType], in [CvFormAnswer.intValue]).
const formOtherTypeInt = 'int';

/// The longest text an answer may hold.
const formTextMaxLength = 2000;

/// The largest integer an answer may hold (2^53 - 1, exact on the web too),
/// its opposite the smallest, whatever the bounds of the question.
const formIntMaxValue = 9007199254740991;

/// The language of a form that names none.
const formLanguageDefault = 'fr';

var _initialized = false;

/// Registers the models of a form for cv (`cvAddConstructors`). Call it once
/// before reading a form or an answer from a map; calling it again does
/// nothing.
void initFormBuilders() {
  if (!_initialized) {
    _initialized = true;
    cvAddConstructors([
      CvFormDefinition.new,
      CvFormQuestion.new,
      CvFormQuestionChoice.new,
      CvFormQuestionCondition.new,
      CvFormAnswer.new,
    ]);
  }
}

/// One option of a choice question.
class CvFormQuestionChoice extends CvModelBase {
  /// Its id, unique in its question and never changed once answered: the
  /// answers hold it.
  final id = CvField<String>('id');

  /// What the respondent reads.
  final text = CvField<String>('text');

  /// The value written in an export instead of [text], when set.
  final sheetValue = CvField<String>('sheetValue');

  /// Set when the choice comes with a free value the respondent types
  /// ("Other: ..."): [formOtherTypeText] or [formOtherTypeInt]. Null for a
  /// plain choice.
  final otherType = CvField<String>('otherType');

  /// Whether the choice comes with a free value ([otherType] set).
  bool get allowsOther => otherType.v != null;

  @override
  CvFields get fields => [id, text, sheetValue, otherType];
}

/// When a question shows: the answer of an earlier question
/// ([questionId]) has one of [choiceId] and [choiceIds], or is [boolValue].
/// With none of the three, any answer of that question does.
class CvFormQuestionCondition extends CvModelBase {
  /// The id of the earlier question looked at.
  final questionId = CvField<String>('questionId');

  /// A choice of that question that shows this one.
  final choiceId = CvField<String>('choiceId');

  /// More choices of that question that show this one (any of them).
  final choiceIds = CvListField<String>('choiceIds');

  /// The yes or no of that question that shows this one.
  final boolValue = CvField<bool>('bool');

  /// [choiceId] and [choiceIds] together, without duplicates.
  Set<String> get allChoiceIds => {?choiceId.v, ...?choiceIds.v};

  @override
  CvFields get fields => [questionId, choiceId, choiceIds, boolValue];
}

/// One step of a form: a typed question, or an information.
class CvFormQuestion extends CvModelBase {
  /// Its id, unique in the form and never changed once answered: the
  /// answers and the export columns hold it.
  final id = CvField<String>('id');

  /// Its type, one of [formQuestionTypes].
  final type = CvField<String>('type');

  /// A heading above the question, optional.
  final title = CvField<String>('title');

  /// The question itself (the text of an information).
  final text = CvField<String>('text');

  /// A help line under the question, optional.
  final hint = CvField<String>('hint');

  /// Whether an answer is needed to go on. Optional when null.
  final required = CvField<bool>('required');

  /// The choices of a [formQuestionTypeChoice] or
  /// [formQuestionTypeChoiceMulti] question, in order.
  final choices = CvModelListField<CvFormQuestionChoice>('choices');

  /// The smallest integer accepted ([formQuestionTypeInt]), the opposite of
  /// [formIntMaxValue] when null.
  final intMin = CvField<int>('intMin');

  /// The largest integer accepted ([formQuestionTypeInt]),
  /// [formIntMaxValue] when null.
  final intMax = CvField<int>('intMax');

  /// Values offered as shortcuts next to the field ([formQuestionTypeInt]).
  final intPresets = CvListField<int>('intPresets');

  /// What a [formQuestionTypeText] answer is: [formTextFormatMultiline],
  /// [formTextFormatEmail], a single free line when null.
  final textFormat = CvField<String>('textFormat');

  /// The first day accepted ([formQuestionTypeDate], `yyyy-MM-dd`), none
  /// when null.
  final dateMin = CvField<String>('dateMin');

  /// The last day accepted ([formQuestionTypeDate], `yyyy-MM-dd`), none
  /// when null.
  final dateMax = CvField<String>('dateMax');

  /// The column of the question in an export, its [id] when null.
  final sheetColumn = CvField<String>('sheetColumn');

  /// When the question shows: always without any, else when one of them
  /// holds (see [CvFormQuestionCondition]). A question that does not show
  /// is skipped and its answer dropped.
  final conditions = CvModelListField<CvFormQuestionCondition>('conditions');

  /// Free labels (`firstName`, `email`, `availability`...) an importer
  /// finds the question by.
  final tags = CvListField<String>('tags');

  /// Whether an answer is needed ([required] set to true).
  bool get isRequired => required.v ?? false;

  /// Whether the question takes an answer (anything but an information).
  bool get hasAnswer => type.v != formQuestionTypeInformation;

  /// Whether its answer is one or several of [choices].
  bool get isChoice =>
      type.v == formQuestionTypeChoice || type.v == formQuestionTypeChoiceMulti;

  /// Its choice of id [choiceId], null when it has none.
  CvFormQuestionChoice? choice(String? choiceId) {
    for (var choice in choices.v ?? const <CvFormQuestionChoice>[]) {
      if (choice.id.v == choiceId) {
        return choice;
      }
    }
    return null;
  }

  @override
  CvFields get fields => [
    id,
    type,
    title,
    text,
    hint,
    required,
    choices,
    intMin,
    intMax,
    intPresets,
    textFormat,
    dateMin,
    dateMax,
    sheetColumn,
    conditions,
    tags,
  ];
}

/// The answer to one question. Only the fields of the type of its question
/// are set: [text], [intValue], [boolValue], [date], [choiceId] or
/// [choiceIds]; an "other" choice adds its free value in [text] or
/// [intValue].
class CvFormAnswer extends CvModelBase {
  /// The id of the question answered.
  final id = CvField<String>('id');

  /// A text answer, or the free text of an "other" choice.
  final text = CvField<String>('text');

  /// An integer answer, or the free integer of an "other" choice.
  final intValue = CvField<int>('int');

  /// A yes or no answer.
  final boolValue = CvField<bool>('bool');

  /// A day, `yyyy-MM-dd`.
  final date = CvField<String>('date');

  /// The choice of a single choice question.
  final choiceId = CvField<String>('choiceId');

  /// The choices of a multiple choice question.
  final choiceIds = CvListField<String>('choiceIds');

  @override
  CvFields get fields => [
    id,
    text,
    intValue,
    boolValue,
    date,
    choiceId,
    choiceIds,
  ];
}

/// What a form is for whoever answers it: its texts, its status and its
/// questions. Mixed in the stored record of a form and in
/// [CvFormDefinition]; [formDefinitionFields] lists its fields.
mixin CvFormDefinitionMixin implements CvModel {
  /// Its title.
  final name = CvField<String>('name');

  /// A short text shown first, above [description] (markdown).
  final welcome = CvField<String>('welcome');

  /// What the form is about, shown before the first question (markdown).
  final description = CvField<String>('description');

  /// What the respondent reads once their answers are sent (markdown).
  final thankYou = CvField<String>('thankYou');

  /// One of [formStatuses]; a draft when null.
  final status = CvField<String>('status');

  /// When it starts taking answers (ISO 8601, UTC), at once when null.
  final openAt = CvField<String>('openAt');

  /// When it stops taking answers (ISO 8601, UTC), never when null.
  final closeAt = CvField<String>('closeAt');

  /// One of [formLayouts]; [formLayoutScreens] when null.
  final layout = CvField<String>('layout');

  /// The language of its texts and of the player around them
  /// ([formLanguageDefault] when null).
  final language = CvField<String>('language');

  /// Its questions, in order.
  final questions = CvModelListField<CvFormQuestion>('questions');

  /// A counter raised at each saved change; an entry records the one it
  /// answered.
  final version = CvField<int>('version');

  /// The fields of the mixin, for the `fields` of the class mixing it in.
  CvFields get formDefinitionFields => [
    name,
    welcome,
    description,
    thankYou,
    status,
    openAt,
    closeAt,
    layout,
    language,
    questions,
    version,
  ];
}

/// A form as sent to a player: [CvFormDefinitionMixin] alone.
class CvFormDefinition extends CvModelBase with CvFormDefinitionMixin {
  @override
  CvFields get fields => formDefinitionFields;
}

/// Reading a form definition.
extension CvFormDefinitionMixinExt on CvFormDefinitionMixin {
  /// Its status, a draft when none is set.
  String get effectiveStatus => status.v ?? formStatusDraft;

  /// Its layout, [formLayoutScreens] when none is set.
  String get effectiveLayout => layout.v ?? formLayoutScreens;

  /// Its language, [formLanguageDefault] when none is set.
  String get effectiveLanguage => language.v ?? formLanguageDefault;

  /// Its questions, an empty list when none.
  List<CvFormQuestion> get questionList =>
      questions.v ?? const <CvFormQuestion>[];

  /// Its question of id [questionId], null when it has none.
  CvFormQuestion? question(String? questionId) {
    for (var question in questionList) {
      if (question.id.v == questionId) {
        return question;
      }
    }
    return null;
  }

  /// Whether it takes answers at [now]: open, and within [openAt] and
  /// [closeAt] when set.
  bool isOpenAt(DateTime now) {
    if (effectiveStatus != formStatusOpen) {
      return false;
    }
    var opens = DateTime.tryParse(openAt.v ?? '');
    if (opens != null && now.isBefore(opens)) {
      return false;
    }
    var closes = DateTime.tryParse(closeAt.v ?? '');
    return closes == null || now.isBefore(closes);
  }

  /// A copy as [CvFormDefinition]: only what a player reads, nothing of the
  /// record it is mixed in (an export target, private notes).
  CvFormDefinition toFormDefinition() {
    initFormBuilders();
    return CvFormDefinition()..fromMap(
      toMap(columns: [for (var field in formDefinitionFields) field.name]),
    );
  }
}
