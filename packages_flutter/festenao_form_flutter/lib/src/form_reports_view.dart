import 'dart:async';

import 'package:festenao_form_common/festenao_form_api.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tekartik_app_list_view_flutter/list_view_flutter.dart';

import 'form_builder_strings.dart';
import 'form_builder_views.dart';
import 'form_cursor_pager.dart';

/// The reports of the forms of an app (`form/report_list`), as its admins
/// read them: the last first, a lazy list read page by page as it
/// scrolls, those to handle only unless asked. Each one shows its form
/// (opened by [onOpenForm]), its reason, its message and when it came, and
/// is marked handled, or to handle again (`form/report_set`).
class FormReportsView extends StatefulWidget {
  /// Reads and marks the reports, for an admin of the app.
  final FormReportApiClient apiClient;

  /// Opens the form of a report (its page); no link when null.
  final void Function(CvFormReport report)? onOpenForm;

  /// The reports of the app of [apiClient].
  const FormReportsView({super.key, required this.apiClient, this.onOpenForm});

  @override
  State<FormReportsView> createState() => _FormReportsViewState();
}

class _FormReportsViewState extends State<FormReportsView> {
  /// The reports asked of the api at once.
  static const _apiPageSize = 100;

  /// The reports a page of the list holds.
  static const _listPageSize = 25;

  FormCursorPager<CvFormReport>? _pager;
  LazyListController<CvFormReport>? _controller;
  Object? _error;
  var _loading = false;
  var _showHandled = false;

  /// The reports marked since the list was read, by id: they stay where
  /// they are until the next refresh. Each card listens to it: the lazy
  /// list rebuilds its items only when its controller changes.
  final _marked = ValueNotifier<Map<String, CvFormReport>>(const {});

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _controller?.dispose();
    _marked.dispose();
    super.dispose();
  }

  Future<FormCursorPage<CvFormReport>> _getPage(
    String? cursor,
    int limit,
  ) async {
    var reports = await widget.apiClient.getReports(
      limit: limit,
      before: cursor,
    );
    return (
      items: reports,
      next: reports.isEmpty ? null : reports.last.created.v,
    );
  }

  /// Reads the first reports again, then lists them from a new pager.
  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      var pager = FormCursorPager<CvFormReport>(
        getPage: _getPage,
        apiPageSize: _apiPageSize,
        keep: _showHandled ? null : (report) => report.handled.v != true,
      );
      await pager.getItems(0, _listPageSize);
      if (mounted) {
        var previous = _controller;
        setState(() {
          _marked.value = const {};
          _pager = pager;
          _controller = LazyListController<CvFormReport>.future(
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

  Future<void> _mark(CvFormReport report, bool handled) async {
    var id = report.id.v;
    if (id == null) {
      return;
    }
    var messenger = ScaffoldMessenger.of(context);
    var strings = FormBuilderStrings.of(context);
    try {
      var marked = await widget.apiClient.setReportHandled(
        id,
        handled: handled,
      );
      if (mounted) {
        _marked.value = {..._marked.value, id: marked};
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(strings.reportSetError)));
    }
  }

  @override
  Widget build(BuildContext context) {
    var strings = FormBuilderStrings.of(context);
    var pager = _pager;
    var controller = _controller;
    if (pager == null || controller == null) {
      return Center(
        child: _error != null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(strings.reportsError),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: _load, child: Text(strings.retry)),
                ],
              )
            : const CircularProgressIndicator(),
      );
    }
    var theme = Theme.of(context);
    var empty = pager.isDone && pager.items.isEmpty;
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
                          strings.reports,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      Text(
                        strings.showHandled,
                        style: theme.textTheme.bodySmall,
                      ),
                      Switch(
                        key: const ValueKey('form_reports_handled'),
                        value: _showHandled,
                        onChanged: _loading
                            ? null
                            : (value) {
                                setState(() => _showHandled = value);
                                unawaited(_load());
                              },
                      ),
                      IconButton(
                        tooltip: strings.refresh,
                        icon: const Icon(Icons.refresh),
                        onPressed: _loading ? null : _load,
                      ),
                    ],
                  ),
                  if (empty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(strings.noReport),
                    ),
                ],
              ),
            ),
            if (!empty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                sliver: SliverLazyList<CvFormReport>(
                  controller: controller,
                  itemBuilder: (context, report, index) =>
                      ValueListenableBuilder<Map<String, CvFormReport>>(
                        key: ValueKey('form_report_${report.id.v}'),
                        valueListenable: _marked,
                        builder: (context, marked, _) {
                          var shown = marked[report.id.v] ?? report;
                          return _ReportCard(
                            report: shown,
                            onOpenForm: widget.onOpenForm == null
                                ? null
                                : () => widget.onOpenForm!(shown),
                            onMark: () => _mark(shown, shown.handled.v != true),
                          );
                        },
                      ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  final CvFormReport report;
  final VoidCallback? onOpenForm;
  final VoidCallback onMark;

  const _ReportCard({
    required this.report,
    required this.onOpenForm,
    required this.onMark,
  });

  @override
  Widget build(BuildContext context) {
    var strings = FormBuilderStrings.of(context);
    var theme = Theme.of(context);
    var handled = report.handled.v == true;
    var message = report.message.v;
    var name = report.formName.v;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    (name == null || name.isEmpty) ? strings.unnamed : name,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    handled ? strings.reportHandled : strings.reportToHandle,
                  ),
                  backgroundColor: handled
                      ? null
                      : theme.colorScheme.errorContainer,
                ),
              ],
            ),
            Text(
              formBuilderDateTimeText(context, report.created.v) ?? '',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
            Text(strings.reportReason(report.reason.v)),
            if (message != null && message.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
            Wrap(
              alignment: WrapAlignment.end,
              children: [
                if (onOpenForm != null)
                  TextButton.icon(
                    icon: const Icon(Icons.open_in_new),
                    label: Text(strings.openForm),
                    onPressed: onOpenForm,
                  ),
                TextButton.icon(
                  icon: Icon(handled ? Icons.undo : Icons.check),
                  label: Text(
                    handled ? strings.markToHandle : strings.markHandled,
                  ),
                  onPressed: onMark,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
