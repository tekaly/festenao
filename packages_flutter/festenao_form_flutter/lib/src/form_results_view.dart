import 'dart:async';
import 'dart:typed_data';

import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tekaly_file_download/download_file.dart';
import 'package:tekartik_app_list_view_flutter/list_view_flutter.dart';
import 'package:tekartik_app_url_launcher_flutter/web_launch_uri.dart';

import 'form_builder_strings.dart';
import 'form_builder_views.dart';
import 'form_cursor_pager.dart';
import 'form_results_export.dart';
import 'form_sheet_view.dart';

/// The answers of a form, as its writers read them through the api
/// (`form/entry_list`): the summary (one card per question: the choices
/// counted, the numbers averaged, yes and no) and each answer, the last
/// first, which a writer can delete: a lazy list, read page by page as it
/// scrolls, so that a form of many answers shows them all. Test answers
/// are hidden unless asked.
/// The answers are exported as csv, and kept in a Google sheet when the
/// server has the sheet export ([FormSheetView]).
class FormResultsView extends StatefulWidget {
  /// Reads and deletes the entries.
  final FormApiClient apiClient;

  /// The form.
  final String formId;

  /// The current definition of the form: the texts of the questions and of
  /// their choices.
  final CvFormDefinitionMixin form;

  /// Saves the csv export ([filename], its [bytes]): a download on the
  /// web, a save dialog elsewhere by default.
  final Future<void> Function(String filename, Uint8List bytes)? saveFile;

  /// Opens a spreadsheet, in a new tab of the browser by default.
  final void Function(Uri uri)? openUri;

  /// The answers of the form [formId].
  const FormResultsView({
    super.key,
    required this.apiClient,
    required this.formId,
    required this.form,
    this.saveFile,
    this.openUri,
  });

  @override
  State<FormResultsView> createState() => _FormResultsViewState();
}

class _FormResultsViewState extends State<FormResultsView>
    with AutomaticKeepAliveClientMixin {
  /// The answers asked of the api at once.
  static const _apiPageSize = 100;

  /// The answers a page of the list holds.
  static const _listPageSize = 25;

  CvFormSummary? _summary;

  /// The sheet of the form, null while not read or when none is linked.
  CvFormSheet? _sheet;
  FormCursorPager<CvFormEntry>? _pager;
  LazyListController<CvFormEntry>? _controller;
  Object? _error;
  var _loading = false;
  var _showTests = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  /// A page of the answers after [cursor]; the first one brings the
  /// summary.
  Future<FormCursorPage<CvFormEntry>> _getPage(
    String? cursor,
    int limit,
  ) async {
    var result = await widget.apiClient.getEntries(
      widget.formId,
      limit: limit,
      before: cursor,
    );
    if (cursor == null) {
      _summary = result.summary.v;
    }
    var entries = result.entries.v ?? const <CvFormEntry>[];
    return (
      items: entries,
      next: entries.isEmpty ? null : entries.last.created.v,
    );
  }

  /// Reads the first answers again (and the summary), then lists them from
  /// a new pager.
  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      var pager = FormCursorPager<CvFormEntry>(
        getPage: _getPage,
        apiPageSize: _apiPageSize,
        keep: _showTests ? null : (entry) => !entry.isTest,
      );
      await pager.getItems(0, _listPageSize);
      if (mounted) {
        var previous = _controller;
        setState(() {
          _pager = pager;
          _controller = LazyListController<CvFormEntry>.future(
            getItems: pager.getItems,
            pageSize: _listPageSize,
          );
        });
        previous?.dispose();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e);
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  var _exporting = false;

  Future<void> _exportCsv() async {
    var strings = FormBuilderStrings.of(context);
    var messenger = ScaffoldMessenger.of(context);
    setState(() => _exporting = true);
    try {
      var entries = await widget.apiClient.getAllEntries(widget.formId);
      var filename = formResultsCsvFilename(
        widget.form.name.v,
        widget.formId,
        DateTime.now(),
      );
      var bytes = formCsvBytes(formResultsCsv(widget.form, entries));
      var saveFile = widget.saveFile ?? _downloadFile;
      await saveFile(filename, bytes);
      messenger.showSnackBar(
        SnackBar(content: Text(strings.exportCsvDone(filename))),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(strings.exportCsvError)));
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  static Future<void> _downloadFile(String filename, Uint8List bytes) =>
      downloadFile(
        DownloadFileInfo(filename: filename, data: bytes, mimeType: 'text/csv'),
      );

  Future<void> _delete(CvFormEntry entry) async {
    var strings = FormBuilderStrings.of(context);
    var id = entry.id.v;
    var sheet = _sheet;
    // Written on demand, the sheet keeps the row (a test entry has none).
    var keptInSheet = sheet != null && !sheet.isAuto && !entry.isTest;
    if (id == null ||
        !await formBuilderConfirm(
          context,
          text: [
            strings.deleteEntryConfirm,
            if (keptInSheet) strings.deleteEntrySheet,
          ].join('\n\n'),
          action: strings.delete,
        )) {
      return;
    }
    await widget.apiClient.deleteEntry(formId: widget.formId, entryId: id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    var strings = FormBuilderStrings.of(context);
    var pager = _pager;
    var controller = _controller;
    if (pager == null || controller == null) {
      return Center(
        child: _error != null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(strings.resultsError),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: _load, child: Text(strings.retry)),
                ],
              )
            : const CircularProgressIndicator(),
      );
    }
    var theme = Theme.of(context);
    var summary = _summary;
    var noEntry = pager.isDone && pager.items.isEmpty;
    var questions = widget.form.questionList;
    return RefreshIndicator(
      onRefresh: _load,
      child: FormBuilderContent(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverList.list(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          strings.entryCount(summary?.entryCount.v ?? 0),
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('form_results_csv'),
                        tooltip: strings.exportCsv,
                        icon: const Icon(Icons.download_rounded),
                        onPressed: _exporting ? null : _exportCsv,
                      ),
                      IconButton(
                        tooltip: strings.refresh,
                        icon: const Icon(Icons.refresh),
                        onPressed: _loading ? null : _load,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  FormSheetView(
                    apiClient: widget.apiClient,
                    formId: widget.formId,
                    form: widget.form,
                    onOpen: widget.openUri ?? webLaunchUri,
                    onSheet: (sheet) => _sheet = sheet,
                  ),
                  if (summary != null && (summary.entryCount.v ?? 0) > 0) ...[
                    const SizedBox(height: 8),
                    Text(strings.summary, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 8),
                    for (var question in questions)
                      if (question.hasAnswer &&
                          summary.questions.v?[question.id.v] != null)
                        _QuestionSummaryCard(
                          question: question,
                          summary: summary.questions.v![question.id.v]!,
                          entryCount: summary.entryCount.v ?? 0,
                        ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          strings.entries,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      Text(strings.showTests, style: theme.textTheme.bodySmall),
                      Switch(
                        value: _showTests,
                        onChanged: _loading
                            ? null
                            : (value) {
                                setState(() => _showTests = value);
                                unawaited(_load());
                              },
                      ),
                    ],
                  ),
                  if (noEntry)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(strings.noEntry),
                    ),
                ],
              ),
            ),
            if (!noEntry)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                sliver: SliverLazyList<CvFormEntry>(
                  controller: controller,
                  itemBuilder: (context, entry, index) => _EntryCard(
                    key: ValueKey('form_entry_${entry.id.v}'),
                    entry: entry,
                    form: widget.form,
                    onDelete: () => _delete(entry),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _QuestionSummaryCard extends StatelessWidget {
  final CvFormQuestion question;
  final CvFormQuestionSummary summary;
  final int entryCount;

  const _QuestionSummaryCard({
    required this.question,
    required this.summary,
    required this.entryCount,
  });

  @override
  Widget build(BuildContext context) {
    var strings = FormBuilderStrings.of(context);
    var theme = Theme.of(context);
    var answered = summary.answeredCount.v ?? 0;
    Widget bar(String label, int count) {
      var ratio = answered == 0 ? 0.0 : count / answered;
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(label)),
                Text('$count · ${(ratio * 100).round()} %'),
              ],
            ),
            const SizedBox(height: 2),
            LinearProgressIndicator(value: ratio),
          ],
        ),
      );
    }

    var lines = <Widget>[];
    if (question.isChoice) {
      for (var choice in question.choices.v ?? const <CvFormQuestionChoice>[]) {
        lines.add(
          bar(
            choice.text.v ?? choice.id.v ?? '',
            summary.choiceCount(choice.id.v ?? ''),
          ),
        );
      }
    } else if (question.type.v == formQuestionTypeBool) {
      lines
        ..add(bar(strings.yes, summary.boolTrue.v ?? 0))
        ..add(bar(strings.no, summary.boolFalse.v ?? 0));
    } else if (question.type.v == formQuestionTypeInt) {
      var average = summary.intAverage;
      lines.add(
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            [
              if (average != null)
                '${strings.average} ${average.toStringAsFixed(1)}',
              if (summary.intMin.v != null)
                '${strings.intMin} ${summary.intMin.v}',
              if (summary.intMax.v != null)
                '${strings.intMax} ${summary.intMax.v}',
              if (summary.intSum.v != null)
                '${strings.total} ${summary.intSum.v}',
            ].join(' · '),
          ),
        ),
      );
    }
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              formQuestionLabel(question),
              style: theme.textTheme.titleSmall,
            ),
            Text(
              '${strings.answered(answered)} / $entryCount',
              style: theme.textTheme.bodySmall,
            ),
            ...lines,
          ],
        ),
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  final CvFormEntry entry;
  final CvFormDefinitionMixin form;
  final VoidCallback onDelete;

  const _EntryCard({
    super.key,
    required this.entry,
    required this.form,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    var strings = FormBuilderStrings.of(context);
    var theme = Theme.of(context);
    var answers = entry.answers.v ?? const <CvFormAnswer>[];
    var version = entry.formVersion.v;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        title: Text(
          formBuilderDateTimeText(context, entry.created.v) ?? '',
          style: theme.textTheme.titleSmall,
        ),
        subtitle: Text(
          [
            if (entry.isTest) strings.test,
            if (version != null && version != form.version.v)
              strings.entryVersion(version),
            if (answers.isNotEmpty)
              formAnswerText(
                form.question(answers.first.id.v),
                answers.first,
                strings,
              ),
          ].join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
        children: [
          for (var answer in answers)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(
                form.question(answer.id.v) == null
                    ? (answer.id.v ?? '')
                    : formQuestionLabel(form.question(answer.id.v)!),
                style: theme.textTheme.labelMedium,
              ),
              subtitle: Text(
                formAnswerText(form.question(answer.id.v), answer, strings),
                style: theme.textTheme.bodyMedium,
              ),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              icon: const Icon(Icons.delete_outline),
              label: Text(strings.delete),
              onPressed: onDelete,
            ),
          ),
        ],
      ),
    );
  }
}
