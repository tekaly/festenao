import 'dart:convert';

import 'package:festenao_common/festenao_sdb.dart';
import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:material_ui/material_ui.dart';

import 'form_builder_logic.dart';
import 'form_builder_strings.dart';
import 'form_builder_views.dart';
import 'form_question_edit_screen.dart';

/// Opens the editor of the form [formId] of [catalog] (a new form when
/// null) on top of the current screen; the id of the form once saved, null
/// when the editor was left without saving.
Future<String?> showFormEditor(
  BuildContext context, {
  required FormCatalogSdb catalog,
  String? formId,
  int initialTab = 0,
}) => Navigator.push<String>(
  context,
  MaterialPageRoute(
    builder: (context) => FormEditScreen(
      catalog: catalog,
      formId: formId,
      initialTab: initialTab,
    ),
  ),
);

/// The editor of a form, in the two tabs of its read view
/// (`FormScreen`): its questions (add, edit, reorder, duplicate, delete)
/// and its settings (name, status, texts, layout, language, schedule).
///
/// A copy is edited: *Save* writes it to the catalog (one new version) and
/// pops with the id of the form, leaving asks first when something
/// changed. A new form ([formId] null) is created by its first save.
class FormEditScreen extends StatefulWidget {
  /// The forms.
  final FormCatalogSdb catalog;

  /// The form edited, null for a new one.
  final String? formId;

  /// The tab shown first: 0 the questions, 1 the settings. A new form
  /// opens on its settings (its name).
  final int initialTab;

  /// Called once the form [formId] was saved (a new form: its new id), to
  /// leave the editor; it is popped with the id when null. An app that
  /// routes the editor (its own url) goes to the read view of the form.
  final void Function(BuildContext context, String formId)? onSaved;

  /// The editor of the form [formId] of [catalog].
  const FormEditScreen({
    super.key,
    required this.catalog,
    this.formId,
    this.initialTab = 0,
    this.onSaved,
  });

  @override
  State<FormEditScreen> createState() => _FormEditScreenState();
}

class _FormEditScreenState extends State<FormEditScreen>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(
    length: 2,
    vsync: this,
    initialIndex: widget.formId == null ? 1 : widget.initialTab.clamp(0, 1),
  );
  final _name = TextEditingController();
  final _welcome = TextEditingController();
  final _description = TextEditingController();
  final _thankYou = TextEditingController();

  /// The copy edited, null while loading.
  CvFormDefinition? _form;
  var _missing = false;
  var _saving = false;
  var _initial = '';
  String? _nameError;

  /// The ids of the questions whose id and type no longer change.
  var _lockedIds = <String>{};

  FormBuilderStrings get _strings => FormBuilderStrings.of(context);

  List<CvFormQuestion> get _questions => _form!.questions.v ??= [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    for (var controller in [_name, _welcome, _description, _thankYou]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    initFormSdbBuilders();
    CvFormDefinition form;
    var id = widget.formId;
    if (id == null) {
      form = CvFormDefinition();
    } else {
      var stored = await widget.catalog.getForm(id);
      if (!mounted) {
        return;
      }
      if (stored == null) {
        setState(() => _missing = true);
        return;
      }
      form = stored.toFormDefinition();
      if (stored.effectiveStatus != formStatusDraft) {
        _lockedIds = {
          for (var question in stored.questionList)
            if (question.id.v != null) question.id.v!,
        };
      }
    }
    form.questions.v = [...form.questionList];
    _name.text = form.name.v ?? '';
    _welcome.text = form.welcome.v ?? '';
    _description.text = form.description.v ?? '';
    _thankYou.text = form.thankYou.v ?? '';
    setState(() {
      _form = form;
      _initial = _snapshot();
    });
  }

  /// Writes the text fields into the form.
  void _readTexts() {
    var form = _form!;
    for (var (field, controller) in [
      (form.name, _name),
      (form.welcome, _welcome),
      (form.description, _description),
      (form.thankYou, _thankYou),
    ]) {
      var text = controller.text.trim();
      field.setValue(text.isEmpty ? null : text);
    }
  }

  /// The form as it would be saved, as a text to compare.
  String _snapshot() {
    _readTexts();
    return jsonEncode(_form!.toMap());
  }

  bool get _hasChanges => _form != null && _snapshot() != _initial;

  Future<void> _save() async {
    var strings = _strings;
    var form = _form!;
    _readTexts();
    if ((form.name.v ?? '').isEmpty) {
      setState(() => _nameError = strings.nameRequired);
      _tabs.animateTo(1);
      return;
    }
    if (form.effectiveStatus == formStatusOpen &&
        (form.questionList.isEmpty || formDefinitionIssues(form).isNotEmpty)) {
      _tabs.animateTo(0);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.openWithIssues)));
      return;
    }
    setState(() {
      _nameError = null;
      _saving = true;
    });
    try {
      var id = widget.formId;
      if (id == null) {
        id = (await widget.catalog.addForm(SdbForm()..fromMap(form.toMap())))
            .id;
      } else {
        await widget.catalog.setFormDefinition(id, form);
      }
      _initial = _snapshot();
      if (mounted) {
        var onSaved = widget.onSaved;
        if (onSaved != null) {
          onSaved(context, id);
        } else {
          Navigator.pop(context, id);
        }
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Set<String> _takenIds({CvFormQuestion? except}) => {
    for (var question in _questions)
      if (!identical(question, except) && (question.id.v ?? '').isNotEmpty)
        question.id.v!,
  };

  Future<void> _addQuestion() async {
    var strings = _strings;
    var type = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                strings.pickType,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (var type in formQuestionTypes)
              ListTile(
                key: ValueKey('form_type_$type'),
                leading: Icon(formQuestionTypeIcon(type)),
                title: Text(strings.typeName(type)),
                subtitle: Text(strings.typeHelp(type)),
                onTap: () => Navigator.pop(context, type),
              ),
          ],
        ),
      ),
    );
    if (type == null || !mounted) {
      return;
    }
    var questions = _questions;
    var question = await Navigator.push<CvFormQuestion>(
      context,
      MaterialPageRoute(
        builder: (context) => FormQuestionEditScreen(
          question: CvFormQuestion()..type.v = type,
          sources: formBuilderConditionSources(questions, questions.length),
          takenIds: _takenIds(),
          isNew: true,
        ),
      ),
    );
    if (question != null && mounted) {
      setState(() => questions.add(question));
    }
  }

  Future<void> _editQuestion(int index) async {
    var questions = _questions;
    var current = questions[index];
    var question = await Navigator.push<CvFormQuestion>(
      context,
      MaterialPageRoute(
        builder: (context) => FormQuestionEditScreen(
          question: current,
          sources: formBuilderConditionSources(questions, index),
          takenIds: _takenIds(except: current),
          locked: _lockedIds.contains(current.id.v),
        ),
      ),
    );
    if (question != null && mounted) {
      setState(() => questions[index] = question);
    }
  }

  Future<void> _deleteQuestion(int index) async {
    var strings = _strings;
    if (await formBuilderConfirm(
          context,
          text: strings.deleteQuestionConfirm,
          action: strings.delete,
        ) &&
        mounted) {
      setState(() => _questions.removeAt(index));
    }
  }

  Future<void> _pickDateTime(CvField<String> field) async {
    var current = DateTime.tryParse(field.v ?? '')?.toLocal();
    var day = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100, 12, 31),
    );
    if (day == null || !mounted) {
      return;
    }
    var time = await showTimePicker(
      context: context,
      initialTime: current == null
          ? const TimeOfDay(hour: 0, minute: 0)
          : TimeOfDay.fromDateTime(current),
    );
    if (time == null || !mounted) {
      return;
    }
    setState(
      () => field.v = DateTime(
        day.year,
        day.month,
        day.day,
        time.hour,
        time.minute,
      ).toUtc().toIso8601String(),
    );
  }

  @override
  Widget build(BuildContext context) {
    var strings = _strings;
    var form = _form;
    if (form == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: _missing
              ? Text(strings.formNotFound)
              : const CircularProgressIndicator(),
        ),
      );
    }
    return FormUnsavedGuard(
      hasChanges: () => _hasChanges,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.formId == null ? strings.newForm : strings.edit),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(
                key: const ValueKey('form_save'),
                onPressed: _saving ? null : _save,
                child: Text(strings.save),
              ),
            ),
          ],
          bottom: TabBar(
            controller: _tabs,
            tabs: [
              Tab(text: strings.questions),
              Tab(text: strings.settings),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabs,
          children: [_questionsTab(context), _settingsTab(context)],
        ),
      ),
    );
  }

  Widget _questionsTab(BuildContext context) {
    var strings = _strings;
    var questions = _questions;
    return FormBuilderContent(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FormIssuesView(issues: formDefinitionIssues(_form!)),
          if (questions.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(strings.noQuestion, textAlign: TextAlign.center),
            ),
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: questions.length,
            onReorderItem: (oldIndex, newIndex) => setState(
              () => questions.insert(newIndex, questions.removeAt(oldIndex)),
            ),
            itemBuilder: (context, index) {
              var question = questions[index];
              return Card(
                key: ObjectKey(question),
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  key: ValueKey('form_question_row_$index'),
                  contentPadding: const EdgeInsets.only(left: 8, right: 4),
                  leading: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ReorderableDragStartListener(
                        index: index,
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(Icons.drag_indicator),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(formQuestionTypeIcon(question.type.v)),
                    ],
                  ),
                  title: Text(
                    '${formQuestionLabel(question)}'
                    '${question.isRequired ? ' *' : ''}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${strings.typeName(question.type.v)} · '
                    '${question.id.v ?? ''}',
                  ),
                  trailing: PopupMenuButton<String>(
                    key: ValueKey('form_question_menu_$index'),
                    onSelected: (action) {
                      if (action == 'duplicate') {
                        setState(
                          () => questions.insert(
                            index + 1,
                            formBuilderDuplicateQuestion(
                              question,
                              taken: _takenIds(),
                            ),
                          ),
                        );
                      } else {
                        _deleteQuestion(index);
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'duplicate',
                        child: Text(strings.duplicate),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(strings.delete),
                      ),
                    ],
                  ),
                  onTap: () => _editQuestion(index),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              key: const ValueKey('form_question_add'),
              icon: const Icon(Icons.add),
              label: Text(strings.addQuestion),
              onPressed: _addQuestion,
            ),
          ),
        ],
      ),
    );
  }

  Widget _settingsTab(BuildContext context) {
    var strings = _strings;
    var form = _form!;
    Widget multiline(TextEditingController controller, String label) => Padding(
      padding: const EdgeInsets.only(top: 16),
      child: TextField(
        controller: controller,
        minLines: 2,
        maxLines: 8,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: label,
          // The player draws them as markdown.
          helperText: strings.markdownHelper,
          border: const OutlineInputBorder(),
          alignLabelWithHint: true,
        ),
      ),
    );
    Widget schedule(String label, CvField<String> field) => ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(
        formBuilderDateTimeText(context, field.v) ?? strings.noDate,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (field.v != null)
            IconButton(
              tooltip: strings.clear,
              icon: const Icon(Icons.clear),
              onPressed: () => setState(field.clear),
            ),
          IconButton(
            tooltip: label,
            icon: const Icon(Icons.event_outlined),
            onPressed: () => _pickDateTime(field),
          ),
        ],
      ),
    );
    return FormBuilderContent(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            key: const ValueKey('form_name'),
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: strings.name,
              border: const OutlineInputBorder(),
              errorText: _nameError,
            ),
          ),
          const SizedBox(height: 16),
          Text(strings.status, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<String>(
              key: const ValueKey('form_status'),
              showSelectedIcon: false,
              segments: [
                for (var status in formStatuses)
                  ButtonSegment(
                    value: status,
                    label: Text(strings.statusName(status)),
                  ),
              ],
              selected: {form.effectiveStatus},
              onSelectionChanged: (selection) =>
                  setState(() => form.status.v = selection.first),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            strings.statusHelp(form.effectiveStatus),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          multiline(_welcome, strings.welcome),
          multiline(_description, strings.description),
          multiline(_thankYou, strings.thankYou),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: form.effectiveLayout,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: strings.layout,
              border: const OutlineInputBorder(),
            ),
            items: [
              for (var layout in formLayouts)
                DropdownMenuItem(
                  value: layout,
                  child: Text(strings.layoutName(layout)),
                ),
            ],
            onChanged: (value) => setState(() => form.layout.v = value),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: form.effectiveLanguage == 'en' ? 'en' : 'fr',
            isExpanded: true,
            decoration: InputDecoration(
              labelText: strings.language,
              border: const OutlineInputBorder(),
            ),
            items: [
              for (var language in ['fr', 'en'])
                DropdownMenuItem(
                  value: language,
                  child: Text(strings.languageName(language)),
                ),
            ],
            onChanged: (value) => setState(() => form.language.v = value),
          ),
          const SizedBox(height: 8),
          schedule(strings.openAt, form.openAt),
          schedule(strings.closeAt, form.closeAt),
        ],
      ),
    );
  }
}
