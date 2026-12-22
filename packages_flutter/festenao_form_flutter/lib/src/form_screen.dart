import 'dart:async';

import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'form_builder_strings.dart';
import 'form_builder_views.dart';
import 'form_edit_screen.dart';
import 'form_player_widget.dart';
import 'form_results_view.dart';

/// Shows [form] as a respondent gets it, in a dialog: the player from its
/// start screen to its thank you. Nothing is sent.
Future<void> showFormPreview(
  BuildContext context,
  CvFormDefinitionMixin form,
) => showDialog<void>(
  context: context,
  builder: (context) => _FormPreviewDialog(form: form.toFormDefinition()),
);

class _FormPreviewDialog extends StatefulWidget {
  final CvFormDefinition form;

  const _FormPreviewDialog({required this.form});

  @override
  State<_FormPreviewDialog> createState() => _FormPreviewDialogState();
}

class _FormPreviewDialogState extends State<_FormPreviewDialog> {
  late final _controller = FormPlayerController(form: widget.form);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var strings = FormBuilderStrings.of(context);
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.previewNote,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('form_preview_close'),
                    tooltip: strings.close,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: FormPlayerWidget(controller: _controller),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A form as its organizers read it: its questions (what each asks, when
/// it shows), its settings and, with an [apiClient], its answers. Nothing
/// is editable here: *Edit* opens the editor (`FormEditScreen`) on the
/// same tab, *Preview* plays the form, the status has its own actions
/// (open, close) and the menu duplicates or deletes the form.
///
/// Follows the stored form: a change synced from another device shows.
class FormScreen extends StatefulWidget {
  /// The forms.
  final FormCatalogSdb catalog;

  /// The form shown.
  final String formId;

  /// Reads the entries of the form (`form/entry_list`, the writers of the
  /// project): the *Answers* tab is there when given.
  final FormApiClient? apiClient;

  /// The leading widget of the app bar (an up button), the default back
  /// button when null.
  final Widget? leading;

  /// Called once the form was deleted, to leave the screen; the screen is
  /// popped when null.
  final VoidCallback? onDeleted;

  /// The address of the form on the page its respondents open (the page of
  /// the forms, `/f/<project>/<form>` on its hosts): the settings show it,
  /// with a copy action and its QR code. None shown when null (no page
  /// serves the forms of the app).
  final Uri? publicUri;

  /// Opens the editor of the form on the tab `tab` (0 the questions, 1 the
  /// settings; an app's route); pushed ([showFormEditor]) when null.
  final void Function(BuildContext context, int tab)? onEdit;

  /// The read view of the form [formId] of [catalog].
  const FormScreen({
    super.key,
    required this.catalog,
    required this.formId,
    this.apiClient,
    this.leading,
    this.onDeleted,
    this.publicUri,
    this.onEdit,
  });

  @override
  State<FormScreen> createState() => _FormScreenState();
}

class _FormScreenState extends State<FormScreen>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(
    length: widget.apiClient == null ? 2 : 3,
    vsync: this,
  );
  StreamSubscription<SdbForm?>? _subscription;
  SdbForm? _form;
  var _loaded = false;

  FormBuilderStrings get _strings => FormBuilderStrings.of(context);

  @override
  void initState() {
    super.initState();
    _subscription = widget.catalog.onForm(widget.formId).listen((form) {
      if (mounted) {
        setState(() {
          _form = form;
          _loaded = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _edit() async {
    // The answers tab has no editor: the questions.
    var tab = _tabs.index.clamp(0, 1);
    var onEdit = widget.onEdit;
    if (onEdit != null) {
      onEdit(context, tab);
      return;
    }
    await showFormEditor(
      context,
      catalog: widget.catalog,
      formId: widget.formId,
      initialTab: tab,
    );
  }

  Future<void> _setStatus(String status) => widget.catalog.updateForm(
    widget.formId,
    (form) => form.status.v = status,
  );

  Future<void> _duplicate(SdbForm form) async {
    var strings = _strings;
    var messenger = ScaffoldMessenger.of(context);
    var copy = SdbForm()
      ..fromMap(form.toFormDefinition().toMap())
      ..name.v = '${form.name.v ?? strings.unnamed} (2)'
      ..status.v = formStatusDraft;
    await widget.catalog.addForm(copy);
    messenger.showSnackBar(
      SnackBar(content: Text('${strings.duplicate}: ${copy.name.v}')),
    );
  }

  /// Releases the Google spreadsheet linked to the form, if any: once the
  /// form is deleted no screen can, and it takes no other form. Best effort
  /// (offline, a server without sheets): the form is deleted anyway.
  Future<void> _unlinkSheet() async {
    try {
      await widget.apiClient
          ?.setSheet(widget.formId, spreadsheetId: null)
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      // Stays linked.
    }
  }

  Future<void> _delete(SdbForm form) async {
    var strings = _strings;
    if (!await formBuilderConfirm(
      context,
      text: strings.deleteFormConfirm(form.name.v ?? strings.unnamed),
      action: strings.delete,
    )) {
      return;
    }
    await _unlinkSheet();
    await widget.catalog.deleteForm(widget.formId);
    if (!mounted) {
      return;
    }
    var onDeleted = widget.onDeleted;
    if (onDeleted != null) {
      onDeleted();
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    var strings = _strings;
    var form = _form;
    if (form == null) {
      return Scaffold(
        appBar: AppBar(leading: widget.leading),
        body: Center(
          child: _loaded
              ? Text(strings.formNotFound)
              : const CircularProgressIndicator(),
        ),
      );
    }
    var apiClient = widget.apiClient;
    return Scaffold(
      appBar: AppBar(
        leading: widget.leading,
        title: Text(form.name.v ?? strings.unnamed),
        actions: [
          IconButton(
            key: const ValueKey('form_preview'),
            tooltip: strings.preview,
            icon: const Icon(Icons.play_circle_outline),
            onPressed: () => showFormPreview(context, form),
          ),
          IconButton(
            key: const ValueKey('form_edit'),
            tooltip: strings.edit,
            icon: const Icon(Icons.edit_outlined),
            onPressed: _edit,
          ),
          PopupMenuButton<String>(
            key: const ValueKey('form_menu'),
            onSelected: (action) =>
                action == 'duplicate' ? _duplicate(form) : _delete(form),
            itemBuilder: (context) => [
              PopupMenuItem(value: 'duplicate', child: Text(strings.duplicate)),
              PopupMenuItem(value: 'delete', child: Text(strings.delete)),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: [
            Tab(text: strings.questions),
            Tab(text: strings.settings),
            if (apiClient != null) Tab(text: strings.results),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _questionsTab(context, form),
          _settingsTab(context, form),
          if (apiClient != null)
            FormResultsView(
              apiClient: apiClient,
              formId: widget.formId,
              form: form,
            ),
        ],
      ),
    );
  }

  Widget _questionsTab(BuildContext context, SdbForm form) {
    var strings = _strings;
    var theme = Theme.of(context);
    var questions = form.questionList;
    return FormBuilderContent(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FormIssuesView(issues: formDefinitionIssues(form)),
          if (questions.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(strings.noQuestion, textAlign: TextAlign.center),
            ),
          for (var (index, question) in questions.indexed)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(formQuestionTypeIcon(question.type.v)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${index + 1}. ${formQuestionLabel(question)}'
                            '${question.isRequired ? ' *' : ''}',
                            style: theme.textTheme.titleSmall,
                          ),
                          for (var line in [
                            strings.typeName(question.type.v),
                            formQuestionDetail(question, strings),
                            formQuestionConditionsText(
                              question,
                              questions,
                              strings,
                            ),
                          ])
                            if (line != null && line.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  line,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// The address of the form [uri], copied or shown as a QR code; a note
  /// while the form is not open ([status]).
  Widget _linkSection(BuildContext context, Uri uri, String status) {
    var strings = _strings;
    var theme = Theme.of(context);
    var link = uri.toString();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(strings.formLink, style: theme.textTheme.labelMedium),
          const SizedBox(height: 4),
          SelectableText(
            link,
            key: const ValueKey('form_link'),
            style: theme.textTheme.bodyLarge,
          ),
          if (status != formStatusOpen)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                strings.formLinkNotOpen,
                style: theme.textTheme.bodySmall,
              ),
            ),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                key: const ValueKey('form_link_copy'),
                onPressed: () async {
                  var messenger = ScaffoldMessenger.of(context);
                  await Clipboard.setData(ClipboardData(text: link));
                  messenger.showSnackBar(
                    SnackBar(content: Text(strings.formLinkCopied)),
                  );
                },
                icon: const Icon(Icons.copy_rounded),
                label: Text(strings.formLinkCopy),
              ),
              TextButton.icon(
                key: const ValueKey('form_link_qr'),
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (context) => _FormLinkQrDialog(link: link),
                ),
                icon: const Icon(Icons.qr_code_rounded),
                label: Text(strings.formLinkQr),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _settingsTab(BuildContext context, SdbForm form) {
    var strings = _strings;
    var theme = Theme.of(context);
    var status = form.effectiveStatus;
    var issues = formDefinitionIssues(form);
    var canOpen = issues.isEmpty && form.questionList.isNotEmpty;
    Widget row(String label, String? value) => value == null || value.isEmpty
        ? const SizedBox.shrink()
        : ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(label, style: theme.textTheme.labelMedium),
            subtitle: Text(value, style: theme.textTheme.bodyLarge),
          );
    return FormBuilderContent(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              FormStatusChip(status: status),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  strings.statusHelp(status),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: status == formStatusOpen
                ? OutlinedButton(
                    key: const ValueKey('form_close'),
                    onPressed: () => _setStatus(formStatusClosed),
                    child: Text(strings.closeForm),
                  )
                : FilledButton(
                    key: const ValueKey('form_open'),
                    onPressed: canOpen
                        ? () => _setStatus(formStatusOpen)
                        : null,
                    child: Text(
                      status == formStatusClosed
                          ? strings.reopenForm
                          : strings.openForm,
                    ),
                  ),
          ),
          if (status != formStatusOpen && !canOpen)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                issues.isEmpty ? strings.noQuestion : strings.fixBeforeOpen,
                style: theme.textTheme.bodySmall,
              ),
            ),
          if (widget.publicUri case var uri?)
            _linkSection(context, uri, status),
          const SizedBox(height: 8),
          FormIssuesView(issues: issues),
          row(strings.name, form.name.v),
          row(strings.welcome, form.welcome.v),
          row(strings.description, form.description.v),
          row(strings.thankYou, form.thankYou.v),
          row(strings.layout, strings.layoutName(form.effectiveLayout)),
          row(strings.language, strings.languageName(form.effectiveLanguage)),
          row(strings.openAt, formBuilderDateTimeText(context, form.openAt.v)),
          row(
            strings.closeAt,
            formBuilderDateTimeText(context, form.closeAt.v),
          ),
          row(strings.version, form.version.v?.toString()),
          row(
            strings.updated,
            formBuilderDateTimeText(context, form.updated.v?.toIso8601String()),
          ),
        ],
      ),
    );
  }
}

/// The QR code of the [link] of a form, its text under it.
class _FormLinkQrDialog extends StatelessWidget {
  final String link;

  const _FormLinkQrDialog({required this.link});

  @override
  Widget build(BuildContext context) {
    var strings = FormBuilderStrings.of(context);
    return AlertDialog(
      title: Text(strings.formLinkQr),
      content: SizedBox(
        width: 260,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ColoredBox(
              color: Colors.white,
              child: QrImageView(data: link, size: 240),
            ),
            const SizedBox(height: 8),
            SelectableText(link, style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.close),
        ),
      ],
    );
  }
}
