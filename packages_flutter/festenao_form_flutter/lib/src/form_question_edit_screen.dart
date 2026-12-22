import 'package:cv/cv.dart';
import 'package:festenao_form/festenao_form.dart';
import 'package:material_ui/material_ui.dart';

import 'form_builder_logic.dart';
import 'form_builder_strings.dart';
import 'form_builder_views.dart';

/// The editor of one question of a form: its type, its texts, what its
/// type needs (choices, bounds, format), when it shows, and under
/// *Advanced* its identifier, tags and sheet column.
///
/// Pushed by the form editor; pops with the edited question (a
/// [CvFormQuestion] of its own) when validated, with nothing when left.
/// Nothing is stored here: the form editor saves the form.
class FormQuestionEditScreen extends StatefulWidget {
  /// The question to edit; left untouched, a copy is edited.
  final CvFormQuestion question;

  /// The questions a condition of this one may look at: the ones placed
  /// before it that have an answer (`formBuilderConditionSources`).
  final List<CvFormQuestion> sources;

  /// The ids of the other questions of the form.
  final Set<String> takenIds;

  /// Whether the identifier and the type no longer change (a question of a
  /// form that was opened: its entries hold them).
  final bool locked;

  /// Whether the question is being added (its title, and an identifier
  /// read from its text unless one is typed).
  final bool isNew;

  /// The editor of [question].
  const FormQuestionEditScreen({
    super.key,
    required this.question,
    this.sources = const [],
    this.takenIds = const {},
    this.locked = false,
    this.isNew = false,
  });

  @override
  State<FormQuestionEditScreen> createState() => _FormQuestionEditScreenState();
}

class _ChoiceRow {
  final CvFormQuestionChoice choice;
  final TextEditingController text;

  _ChoiceRow(this.choice) : text = TextEditingController(text: choice.text.v);
}

class _FormQuestionEditScreenState extends State<FormQuestionEditScreen> {
  late final CvFormQuestion _question = formBuilderCopyQuestion(
    widget.question,
  );
  late final _text = TextEditingController(text: _question.text.v);
  late final _title = TextEditingController(text: _question.title.v);
  late final _hint = TextEditingController(text: _question.hint.v);
  late final _id = TextEditingController(text: _question.id.v);
  late final _tags = TextEditingController(
    text: (_question.tags.v ?? const <String>[]).join(', '),
  );
  late final _sheetColumn = TextEditingController(
    text: _question.sheetColumn.v,
  );
  late final _intMin = TextEditingController(
    text: _question.intMin.v?.toString(),
  );
  late final _intMax = TextEditingController(
    text: _question.intMax.v?.toString(),
  );
  late final _intPresets = TextEditingController(
    text: (_question.intPresets.v ?? const <int>[]).join(', '),
  );
  late final List<_ChoiceRow> _choices = [
    for (var choice in _question.choices.v ?? const <CvFormQuestionChoice>[])
      _ChoiceRow(choice),
  ];
  late final List<CvFormQuestionCondition> _conditions = [
    ...?_question.conditions.v,
  ];

  var _changed = false;
  String? _textError;
  String? _idError;
  String? _intMinError;
  String? _intMaxError;
  String? _intPresetsError;
  String? _choicesError;

  FormBuilderStrings get _strings => FormBuilderStrings.of(context);

  @override
  void dispose() {
    for (var controller in [
      _text,
      _title,
      _hint,
      _id,
      _tags,
      _sheetColumn,
      _intMin,
      _intMax,
      _intPresets,
      for (var row in _choices) row.text,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _touch([void Function()? change]) {
    setState(() {
      change?.call();
      _changed = true;
    });
  }

  /// Reads the fields into the question; false when something is refused
  /// (its error then shows).
  bool _read() {
    var strings = _strings;
    var question = _question;
    var text = _text.text.trim();
    var title = _title.text.trim();
    _textError = text.isEmpty && title.isEmpty ? strings.textRequired : null;
    question
      ..text.v = text
      ..title.v = title
      ..hint.v = _hint.text.trim()
      ..sheetColumn.v = _sheetColumn.text.trim()
      ..tags.setValue(formBuilderParseWords(_tags.text));

    // The identifier: typed, or read from the text.
    var id = _id.text.trim();
    _idError = null;
    if (id.isEmpty) {
      id = formBuilderNewId(
        text.isEmpty ? title : text,
        taken: widget.takenIds,
        fallback: 'q',
      );
    } else if (!formIsValidId(id)) {
      _idError = strings.idInvalid;
    } else if (widget.takenIds.contains(id)) {
      _idError = strings.idTaken;
    }
    question.id.v = id;

    _intMinError = _intMaxError = _intPresetsError = null;
    if (question.type.v == formQuestionTypeInt) {
      int? bound(TextEditingController controller, void Function() onError) {
        var value = controller.text.trim();
        if (value.isEmpty) {
          return null;
        }
        var number = int.tryParse(value);
        if (number == null) {
          onError();
        }
        return number;
      }

      var min = bound(_intMin, () => _intMinError = strings.notANumber);
      var max = bound(_intMax, () => _intMaxError = strings.notANumber);
      if (min != null && max != null && min > max) {
        _intMaxError = strings.rangeError;
      }
      question
        ..intMin.setValue(min)
        ..intMax.setValue(max);
      try {
        question.intPresets.setValue(formBuilderParseInts(_intPresets.text));
      } on FormatException {
        _intPresetsError = strings.notANumber;
      }
    }

    _choicesError = null;
    if (question.isChoice) {
      var choices = <CvFormQuestionChoice>[];
      for (var row in _choices) {
        var choiceText = row.text.text.trim();
        if (choiceText.isNotEmpty) {
          choices.add(row.choice..text.v = choiceText);
        }
      }
      if (choices.isEmpty) {
        _choicesError = strings.choicesRequired;
      }
      question.choices.v = choices;
      formBuilderFillChoiceIds(question);
    }

    // The conditions, with only what the type of their question reads. A
    // broken one is not repaired here: without what it looked for it would
    // hold for any answer, and the question would show to everyone.
    var conditions = <CvFormQuestionCondition>[];
    for (var condition in _conditions) {
      var source = _source(condition);
      if (source == null) {
        continue;
      }
      var choiceIds = _knownChoiceIds(source, condition);
      conditions.add(
        CvFormQuestionCondition()
          ..questionId.v = source.id.v
          ..choiceIds.setValue(choiceIds.isEmpty ? null : choiceIds)
          ..boolValue.setValue(
            source.type.v == formQuestionTypeBool
                ? condition.boolValue.v
                : null,
          ),
      );
    }
    question.conditions.setValue(conditions.isEmpty ? null : conditions);

    formBuilderCleanQuestion(question);
    return [
      _textError,
      _idError,
      _intMinError,
      _intMaxError,
      _intPresetsError,
      _choicesError,
      ..._conditions.map(_conditionIssue),
    ].every((error) => error == null);
  }

  /// The choices of [condition] its question [source] has.
  static List<String> _knownChoiceIds(
    CvFormQuestion source,
    CvFormQuestionCondition condition,
  ) => [
    if (source.isChoice)
      for (var choiceId in condition.allChoiceIds)
        if (source.choice(choiceId) != null) choiceId,
  ];

  /// Why [condition] no longer holds for any answer (`formIssueCondition*`):
  /// its question is gone or placed after, or it has nothing left of what the
  /// condition looks for. Null when it is fine.
  String? _conditionIssue(CvFormQuestionCondition condition) {
    var source = _source(condition);
    if (source == null) {
      return formIssueConditionQuestion;
    }
    var boolValue = condition.boolValue.v;
    var isAnyAnswer = condition.allChoiceIds.isEmpty && boolValue == null;
    if (isAnyAnswer ||
        _knownChoiceIds(source, condition).isNotEmpty ||
        (boolValue != null && source.type.v == formQuestionTypeBool)) {
      return null;
    }
    return formIssueConditionChoice;
  }

  void _submit() {
    var ok = _read();
    setState(() {});
    if (ok) {
      // The guard lets a result through.
      _changed = false;
      Navigator.pop(context, _question);
    }
  }

  CvFormQuestion? _source(CvFormQuestionCondition condition) {
    for (var source in widget.sources) {
      if (source.id.v == condition.questionId.v) {
        return source;
      }
    }
    return null;
  }

  Future<void> _pickDay(CvField<String> field) async {
    var day = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(field.v ?? ''),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
    );
    if (day != null && mounted) {
      _touch(() => field.v = formBuilderIsoDay(day));
    }
  }

  @override
  Widget build(BuildContext context) {
    var strings = _strings;
    var question = _question;
    var type = question.type.v;
    return FormUnsavedGuard(
      hasChanges: () => _changed,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.isNew ? strings.newQuestion : strings.question),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(
                key: const ValueKey('form_question_ok'),
                onPressed: _submit,
                child: Text(strings.ok),
              ),
            ),
          ],
        ),
        body: FormBuilderContent(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DropdownButtonFormField<String>(
                key: const ValueKey('form_question_type'),
                initialValue: formQuestionTypes.contains(type) ? type : null,
                decoration: InputDecoration(
                  labelText: strings.type,
                  border: const OutlineInputBorder(),
                  helperText: widget.locked ? strings.locked : null,
                  helperMaxLines: 3,
                ),
                items: [
                  for (var value in formQuestionTypes)
                    DropdownMenuItem(
                      value: value,
                      child: Row(
                        children: [
                          Icon(formQuestionTypeIcon(value), size: 20),
                          const SizedBox(width: 12),
                          Text(strings.typeName(value)),
                        ],
                      ),
                    ),
                ],
                onChanged: widget.locked
                    ? null
                    : (value) => _touch(() => question.type.v = value),
              ),
              const SizedBox(height: 16),
              TextField(
                key: const ValueKey('form_question_text'),
                controller: _text,
                minLines: 1,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: question.hasAnswer
                      ? strings.questionText
                      : strings.informationText,
                  // The text of an information is markdown.
                  helperText: question.hasAnswer
                      ? null
                      : strings.markdownHelper,
                  border: const OutlineInputBorder(),
                  errorText: _textError,
                ),
                onChanged: (_) => _touch(),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _title,
                decoration: InputDecoration(
                  labelText: strings.title,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) => _touch(),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _hint,
                minLines: 1,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: strings.hint,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) => _touch(),
              ),
              if (question.hasAnswer)
                SwitchListTile(
                  key: const ValueKey('form_question_required'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(strings.required),
                  value: question.isRequired,
                  onChanged: (value) =>
                      _touch(() => question.required.v = value),
                ),
              ..._typePanel(context),
              const SizedBox(height: 24),
              ..._conditionsPanel(context),
              const SizedBox(height: 8),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 16),
                // Open when something there needs attention.
                initiallyExpanded: _idError != null,
                title: Text(strings.advanced),
                children: [
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey('form_question_id'),
                    controller: _id,
                    readOnly: widget.locked,
                    decoration: InputDecoration(
                      labelText: strings.id,
                      helperText: strings.idHelp,
                      helperMaxLines: 2,
                      border: const OutlineInputBorder(),
                      errorText: _idError,
                    ),
                    onChanged: (_) => _touch(),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _tags,
                    decoration: InputDecoration(
                      labelText: strings.tags,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) => _touch(),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _sheetColumn,
                    decoration: InputDecoration(
                      labelText: strings.sheetColumn,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) => _touch(),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );

  /// What the type of the question needs.
  List<Widget> _typePanel(BuildContext context) {
    var strings = _strings;
    var question = _question;
    switch (question.type.v) {
      case formQuestionTypeText:
        return [
          _sectionTitle(context, strings.textFormat),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var format in [
                null,
                formTextFormatMultiline,
                formTextFormatEmail,
              ])
                ChoiceChip(
                  label: Text(strings.textFormatName(format)),
                  selected: question.textFormat.v == format,
                  onSelected: (_) =>
                      _touch(() => question.textFormat.setValue(format)),
                ),
            ],
          ),
        ];
      case formQuestionTypeInt:
        return [
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('form_question_int_min'),
                  controller: _intMin,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: strings.intMin,
                    border: const OutlineInputBorder(),
                    errorText: _intMinError,
                  ),
                  onChanged: (_) => _touch(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  key: const ValueKey('form_question_int_max'),
                  controller: _intMax,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: strings.intMax,
                    border: const OutlineInputBorder(),
                    errorText: _intMaxError,
                    errorMaxLines: 2,
                  ),
                  onChanged: (_) => _touch(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _intPresets,
            decoration: InputDecoration(
              labelText: strings.intPresets,
              border: const OutlineInputBorder(),
              errorText: _intPresetsError,
            ),
            onChanged: (_) => _touch(),
          ),
        ];
      case formQuestionTypeDate:
        Widget bound(String label, CvField<String> field) => ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(label),
          subtitle: Text(field.v ?? strings.noDate),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (field.v != null)
                IconButton(
                  tooltip: strings.clear,
                  icon: const Icon(Icons.clear),
                  onPressed: () => _touch(field.clear),
                ),
              IconButton(
                tooltip: label,
                icon: const Icon(Icons.event_outlined),
                onPressed: () => _pickDay(field),
              ),
            ],
          ),
        );
        return [
          bound(strings.dateMin, question.dateMin),
          bound(strings.dateMax, question.dateMax),
        ];
      case formQuestionTypeChoice || formQuestionTypeChoiceMulti:
        return [
          _sectionTitle(context, strings.choices),
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: _choices.length,
            onReorderItem: (oldIndex, newIndex) => _touch(
              () => _choices.insert(newIndex, _choices.removeAt(oldIndex)),
            ),
            itemBuilder: (context, index) {
              var row = _choices[index];
              return Padding(
                key: ObjectKey(row),
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    ReorderableDragStartListener(
                      index: index,
                      child: const Padding(
                        padding: EdgeInsets.only(right: 8),
                        child: Icon(Icons.drag_indicator),
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        key: ValueKey('form_choice_text_$index'),
                        controller: row.text,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText: '${strings.choiceText} ${index + 1}',
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (_) => _touch(),
                      ),
                    ),
                    IconButton(
                      key: ValueKey('form_choice_other_$index'),
                      tooltip: strings.choiceOther,
                      isSelected: row.choice.allowsOther,
                      icon: const Icon(Icons.edit_off_outlined),
                      selectedIcon: const Icon(Icons.edit_outlined),
                      onPressed: () => _touch(
                        () => row.choice.otherType.setValue(
                          row.choice.allowsOther ? null : formOtherTypeText,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: strings.delete,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _touch(() {
                        _choices.removeAt(index).text.dispose();
                      }),
                    ),
                  ],
                ),
              );
            },
          ),
          if (_choicesError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _choicesError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('form_choice_add'),
              icon: const Icon(Icons.add),
              label: Text(strings.addChoice),
              onPressed: () => _touch(
                () => _choices.add(_ChoiceRow(CvFormQuestionChoice())),
              ),
            ),
          ),
        ];
      default:
        return const [];
    }
  }

  /// When the question shows.
  List<Widget> _conditionsPanel(BuildContext context) {
    var strings = _strings;
    var sources = widget.sources;
    return [
      Text(strings.showIf, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 4),
      if (_conditions.isEmpty)
        Text(
          sources.isEmpty ? strings.noConditionSource : strings.alwaysShown,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      for (var (index, condition) in _conditions.indexed)
        Card(
          key: ObjectKey(condition),
          margin: const EdgeInsets.symmetric(vertical: 6),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _conditionEditor(context, index, condition)),
                IconButton(
                  tooltip: strings.delete,
                  icon: const Icon(Icons.close),
                  onPressed: () => _touch(() => _conditions.removeAt(index)),
                ),
              ],
            ),
          ),
        ),
      if (_conditions.length > 1)
        Text(
          strings.conditionsOr,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      if (sources.isNotEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('form_condition_add'),
            icon: const Icon(Icons.add),
            label: Text(strings.addCondition),
            onPressed: () => _touch(
              () => _conditions.add(
                CvFormQuestionCondition()..questionId.v = sources.last.id.v,
              ),
            ),
          ),
        ),
    ];
  }

  Widget _conditionEditor(
    BuildContext context,
    int index,
    CvFormQuestionCondition condition,
  ) {
    var strings = _strings;
    var source = _source(condition);
    var picked = condition.allChoiceIds;
    var issue = _conditionIssue(condition);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey('form_condition_question_$index'),
          isExpanded: true,
          initialValue: source?.id.v,
          decoration: InputDecoration(
            labelText: strings.conditionQuestion,
            border: const OutlineInputBorder(),
            isDense: true,
          ),
          items: [
            for (var other in widget.sources)
              DropdownMenuItem(
                value: other.id.v,
                child: Text(
                  formQuestionLabel(other),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (value) => _touch(() {
            condition
              ..questionId.v = value
              ..choiceId.clear()
              ..choiceIds.clear()
              ..boolValue.clear();
          }),
        ),
        const SizedBox(height: 8),
        if (source != null && source.isChoice)
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (var choice
                  in source.choices.v ?? const <CvFormQuestionChoice>[])
                FilterChip(
                  key: ValueKey('form_condition_${index}_${choice.id.v}'),
                  label: Text(choice.text.v ?? choice.id.v ?? ''),
                  selected: picked.contains(choice.id.v),
                  onSelected: (selected) => _touch(() {
                    var choiceIds = [
                      for (var other
                          in source.choices.v ?? const <CvFormQuestionChoice>[])
                        if (other.id.v == choice.id.v
                            ? selected
                            : picked.contains(other.id.v))
                          other.id.v!,
                    ];
                    condition
                      ..choiceId.clear()
                      ..choiceIds.setValue(choiceIds.isEmpty ? null : choiceIds)
                      ..boolValue.clear();
                  }),
                ),
            ],
          )
        else if (source != null && source.type.v == formQuestionTypeBool)
          Wrap(
            spacing: 8,
            children: [
              for (var value in [true, false])
                ChoiceChip(
                  label: Text(value ? strings.yes : strings.no),
                  selected: condition.boolValue.v == value,
                  onSelected: (selected) => _touch(
                    () => condition
                      ..choiceId.clear()
                      ..choiceIds.clear()
                      ..boolValue.setValue(selected ? value : null),
                  ),
                ),
            ],
          ),
        if (source != null && picked.isEmpty && condition.boolValue.v == null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              strings.anyAnswer,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        if (issue != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              strings.issue(issue),
              key: ValueKey('form_condition_error_$index'),
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }
}
