import 'dart:async';

import 'package:festenao_common/festenao_sdb.dart';
import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:material_ui/material_ui.dart';

import 'form_builder_strings.dart';
import 'form_builder_views.dart';
import 'form_edit_screen.dart';

/// The forms of a project, the last changed first: a row opens a form as
/// its organizers read it ([onOpen]), its edit icon its editor, the button
/// creates one (in its editor, then opened).
class FormsScreen extends StatefulWidget {
  /// The forms.
  final FormCatalogSdb catalog;

  /// Opens the form [formId] (its read view, `FormScreen`).
  final void Function(BuildContext context, String formId) onOpen;

  /// The leading widget of the app bar (an up button), the default back
  /// button when null.
  final Widget? leading;

  /// The title of the screen, [FormBuilderStrings.forms] when null.
  final String? title;

  /// The actions of the app bar (an app's own: its account, its settings),
  /// none when null.
  final List<Widget>? actions;

  /// Opens the editor of a new form (an app's route); when null the editor
  /// is pushed ([showFormEditor]), then the form saved opened ([onOpen]).
  final void Function(BuildContext context)? onCreate;

  /// Opens the editor of the form `formId` (an app's route); pushed
  /// ([showFormEditor]) when null.
  final void Function(BuildContext context, String formId)? onEdit;

  /// The forms of [catalog].
  const FormsScreen({
    super.key,
    required this.catalog,
    required this.onOpen,
    this.leading,
    this.title,
    this.actions,
    this.onCreate,
    this.onEdit,
  });

  @override
  State<FormsScreen> createState() => _FormsScreenState();
}

class _FormsScreenState extends State<FormsScreen> {
  StreamSubscription<List<SdbForm>>? _subscription;
  List<SdbForm>? _forms;

  @override
  void initState() {
    super.initState();
    _subscription = widget.catalog.onForms().listen((forms) {
      if (mounted) {
        setState(() => _forms = forms);
      }
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _create() async {
    var onCreate = widget.onCreate;
    if (onCreate != null) {
      onCreate(context);
      return;
    }
    var id = await showFormEditor(context, catalog: widget.catalog);
    if (id != null && mounted) {
      widget.onOpen(context, id);
    }
  }

  void _edit(String formId) {
    var onEdit = widget.onEdit;
    if (onEdit != null) {
      onEdit(context, formId);
    } else {
      showFormEditor(context, catalog: widget.catalog, formId: formId);
    }
  }

  @override
  Widget build(BuildContext context) {
    var strings = FormBuilderStrings.of(context);
    var forms = _forms;
    return Scaffold(
      appBar: AppBar(
        leading: widget.leading,
        title: Text(widget.title ?? strings.forms),
        actions: widget.actions,
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('form_create'),
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: Text(strings.newForm),
      ),
      body: forms == null
          ? const Center(child: CircularProgressIndicator())
          : forms.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(strings.noForm, textAlign: TextAlign.center),
              ),
            )
          : FormBuilderContent(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  for (var form in forms)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        key: ValueKey('form_row_${form.id}'),
                        leading: const Icon(Icons.assignment_outlined),
                        title: Text(form.name.v ?? strings.unnamed),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              FormStatusChip(status: form.effectiveStatus),
                              Text(
                                strings.questionCount(form.questionList.length),
                              ),
                            ],
                          ),
                        ),
                        trailing: IconButton(
                          key: ValueKey('form_row_edit_${form.id}'),
                          tooltip: strings.edit,
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _edit(form.id),
                        ),
                        onTap: () => widget.onOpen(context, form.id),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
