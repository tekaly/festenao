import 'dart:async';

import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_api.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tkcms_common/tkcms_api.dart' show ApiException;

import 'form_builder_strings.dart';
import 'form_builder_views.dart';

/// The text of a failure of a sheet command.
String _sheetErrorText(
  FormBuilderStrings strings,
  Object error,
  String? shareWith,
) {
  if (error is ApiException) {
    switch (error.error?.code.v) {
      case 'permission-denied':
        return strings.sheetNotShared(shareWith);
      case 'failed-precondition':
        return strings.sheetTaken;
      case 'not-found':
        return strings.sheetNotFound;
      case 'unavailable':
        return strings.sheetUnavailable;
    }
  }
  return '$error';
}

/// The Google sheet of a form: the spreadsheet its organizer linked
/// (`form/sheet_set`), how it is kept up to date and how the last write
/// went, with the actions to link one, write it again, change it or unlink
/// it. Nothing is shown when the server has no sheet export.
class FormSheetView extends StatefulWidget {
  /// The form api.
  final FormApiClient apiClient;

  /// The form.
  final String formId;

  /// Its definition (its language names the default tab).
  final CvFormDefinitionMixin form;

  /// Opens the spreadsheet; none (no open action) when null.
  final void Function(Uri uri)? onOpen;

  /// Called with the sheet of the form once read and at each change, null
  /// when none is linked.
  final void Function(CvFormSheet? sheet)? onSheet;

  /// The sheet of the form [formId].
  const FormSheetView({
    super.key,
    required this.apiClient,
    required this.formId,
    required this.form,
    this.onOpen,
    this.onSheet,
  });

  @override
  State<FormSheetView> createState() => _FormSheetViewState();
}

class _FormSheetViewState extends State<FormSheetView> {
  ApiFormSheetResult? _result;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  void _setResult(ApiFormSheetResult result) {
    setState(() => _result = result);
    widget.onSheet?.call(result.sheet.v);
  }

  Future<void> _load() async {
    try {
      var result = await widget.apiClient.getSheet(widget.formId);
      if (mounted) {
        _setResult(result);
      }
    } catch (_) {
      // A server without the sheet commands: nothing shown.
    }
  }

  Future<void> _run(Future<ApiFormSheetResult> Function() action) async {
    var strings = FormBuilderStrings.of(context);
    var messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      var result = await action();
      if (mounted) {
        _setResult(result);
      }
      messenger.showSnackBar(SnackBar(content: Text(strings.sheetWritten)));
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(_sheetErrorText(strings, e, _result?.shareWith.v)),
        ),
      );
      await _load();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _edit() async {
    var result = await showDialog<ApiFormSheetResult>(
      context: context,
      builder: (context) => _FormSheetLinkDialog(
        apiClient: widget.apiClient,
        formId: widget.formId,
        form: widget.form,
        shareWith: _result?.shareWith.v,
        sheet: _result?.sheet.v,
      ),
    );
    if (result != null && mounted) {
      _setResult(result);
    }
  }

  Future<void> _unlink() async {
    var strings = FormBuilderStrings.of(context);
    if (!await formBuilderConfirm(
      context,
      text: strings.sheetUnlinkConfirm,
      action: strings.sheetUnlink,
    )) {
      return;
    }
    await _run(
      () => widget.apiClient.setSheet(widget.formId, spreadsheetId: null),
    );
  }

  @override
  Widget build(BuildContext context) {
    var result = _result;
    if (result == null || result.available.v != true) {
      return const SizedBox.shrink();
    }
    var strings = FormBuilderStrings.of(context);
    var theme = Theme.of(context);
    var sheet = result.sheet.v;
    var lines = <Widget>[];
    var actions = <Widget>[];
    if (sheet == null) {
      lines.add(Text(strings.sheetNone));
      actions.add(
        FilledButton.tonalIcon(
          key: const ValueKey('form_sheet_link'),
          onPressed: _busy ? null : _edit,
          icon: const Icon(Icons.add_link),
          label: Text(strings.sheetLink),
        ),
      );
    } else {
      var spreadsheetId = sheet.spreadsheetId.v ?? '';
      lines
        ..add(
          Text(
            strings.sheetLinked(
              sheet.title.v ?? spreadsheetId,
              sheet.tab.v ?? '',
            ),
            style: theme.textTheme.bodyLarge,
          ),
        )
        ..add(Text(sheet.isAuto ? strings.sheetAutoOn : strings.sheetAutoOff));
      if (formBuilderDateTimeText(context, sheet.synced.v) case var time?) {
        lines.add(
          Text(
            strings.sheetSynced(time, sheet.rowCount.v ?? 0),
            style: theme.textTheme.bodySmall,
          ),
        );
      }
      if (sheet.error.v case var error?) {
        lines.add(
          Text(
            strings.sheetFailed(error),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        );
      }
      if (widget.onOpen case var onOpen?) {
        actions.add(
          TextButton.icon(
            key: const ValueKey('form_sheet_open'),
            onPressed: () => onOpen(formSpreadsheetUri(spreadsheetId)),
            icon: const Icon(Icons.open_in_new),
            label: Text(strings.sheetOpen),
          ),
        );
      }
      actions.addAll([
        TextButton.icon(
          key: const ValueKey('form_sheet_sync'),
          onPressed: _busy
              ? null
              : () => _run(() => widget.apiClient.syncSheet(widget.formId)),
          icon: const Icon(Icons.sync),
          label: Text(strings.sheetSync),
        ),
        TextButton.icon(
          key: const ValueKey('form_sheet_settings'),
          onPressed: _busy ? null : _edit,
          icon: const Icon(Icons.tune),
          label: Text(strings.sheetSettings),
        ),
        TextButton.icon(
          key: const ValueKey('form_sheet_unlink'),
          onPressed: _busy ? null : _unlink,
          icon: const Icon(Icons.link_off),
          label: Text(strings.sheetUnlink),
        ),
      ]);
    }
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.table_chart_outlined),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    strings.sheetTitle,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (_busy)
                  const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ...lines,
            const SizedBox(height: 4),
            Wrap(spacing: 8, children: actions),
          ],
        ),
      ),
    );
  }
}

/// Links a spreadsheet to a form, or changes the one linked ([sheet]): the
/// steps to share it with the server, its link, its tab, whether each new
/// answer is added. Pops the result of `form/sheet_set` once linked.
class _FormSheetLinkDialog extends StatefulWidget {
  final FormApiClient apiClient;
  final String formId;
  final CvFormDefinitionMixin form;
  final String? shareWith;
  final CvFormSheet? sheet;

  const _FormSheetLinkDialog({
    required this.apiClient,
    required this.formId,
    required this.form,
    required this.shareWith,
    required this.sheet,
  });

  @override
  State<_FormSheetLinkDialog> createState() => _FormSheetLinkDialogState();
}

class _FormSheetLinkDialogState extends State<_FormSheetLinkDialog> {
  late final _url = TextEditingController(
    text: switch (widget.sheet?.spreadsheetId.v) {
      var id? => formSpreadsheetUri(id).toString(),
      null => '',
    },
  );
  late final _tab = TextEditingController(text: widget.sheet?.tab.v ?? '');
  late var _auto = widget.sheet?.isAuto ?? true;
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    _url.dispose();
    _tab.dispose();
    super.dispose();
  }

  Future<void> _link() async {
    var strings = FormBuilderStrings.of(context);
    var spreadsheetId = formSpreadsheetIdFromText(_url.text);
    if (spreadsheetId == null) {
      setState(() => _error = strings.sheetUrlInvalid);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      var tab = _tab.text.trim();
      var result = await widget.apiClient.setSheet(
        widget.formId,
        spreadsheetId: spreadsheetId,
        tab: tab.isEmpty ? null : tab,
        auto: _auto,
      );
      if (mounted) {
        Navigator.of(context).pop(result);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = _sheetErrorText(strings, e, widget.shareWith));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    var strings = FormBuilderStrings.of(context);
    var theme = Theme.of(context);
    var shareWith = widget.shareWith;
    return AlertDialog(
      title: Text(strings.sheetTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(strings.sheetStepCreate),
            const SizedBox(height: 8),
            Text(strings.sheetStepShare),
            if (shareWith != null)
              Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      shareWith,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('form_sheet_share_copy'),
                    tooltip: strings.formLinkCopy,
                    icon: const Icon(Icons.copy_rounded),
                    onPressed: () async {
                      var messenger = ScaffoldMessenger.of(context);
                      await Clipboard.setData(ClipboardData(text: shareWith));
                      messenger.showSnackBar(
                        SnackBar(content: Text(strings.sheetAddressCopied)),
                      );
                    },
                  ),
                ],
              ),
            const SizedBox(height: 8),
            Text(strings.sheetStepPaste),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('form_sheet_url'),
              controller: _url,
              decoration: InputDecoration(
                labelText: strings.sheetUrl,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('form_sheet_tab'),
              controller: _tab,
              maxLength: formSheetTabMaxLength,
              decoration: InputDecoration(
                labelText: strings.sheetTab,
                helperText: strings.sheetTabHint(
                  formSheetTabDefault(widget.form.language.v),
                ),
                helperMaxLines: 3,
                border: const OutlineInputBorder(),
              ),
            ),
            SwitchListTile(
              key: const ValueKey('form_sheet_auto'),
              contentPadding: EdgeInsets.zero,
              title: Text(strings.sheetAuto),
              value: _auto,
              onChanged: (value) => setState(() => _auto = value),
            ),
            if (_error case var error?)
              Text(
                error,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          key: const ValueKey('form_sheet_save'),
          onPressed: _busy ? null : _link,
          child: Text(widget.sheet == null ? strings.sheetLink : strings.save),
        ),
      ],
    );
  }
}
