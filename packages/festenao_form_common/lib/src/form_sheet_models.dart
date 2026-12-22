import 'package:festenao_form/festenao_form.dart';
import 'package:tekartik_app_cv_firestore/app_cv_firestore.dart';

/// A column of the tab of a sheet: its title and the question it shows
/// (none for the time of the entry), as last written.
class CvFormSheetColumn extends CvModelBase {
  /// Its title.
  final title = CvField<String>('title');

  /// The question it shows, null for the time of the entry.
  final questionId = CvField<String>('questionId');

  @override
  CvFields get fields => [title, questionId];
}

/// The columns of an export, as stored.
List<CvFormSheetColumn> formSheetColumnsFromExport(
  Iterable<FormExportColumn> columns,
) => [
  for (var column in columns)
    CvFormSheetColumn()
      ..title.v = column.title
      ..questionId.setValue(column.questionId),
];

/// What the sheet of a form is, shared by its Firestore document and the
/// api: the spreadsheet an organizer linked, the tab the answers are
/// written to, whether each new entry is added at once, and how the last
/// write went.
mixin FormSheetMixin implements CvModel {
  /// The spreadsheet.
  final spreadsheetId = CvField<String>('spreadsheetId');

  /// The tab the answers are written to (rewritten at each sync).
  final tab = CvField<String>('tab');

  /// Whether each new entry is added to the tab when it is stored.
  final auto = CvField<bool>('auto');

  /// The title of the spreadsheet, as last read.
  final title = CvField<String>('title');

  /// The time zone of the spreadsheet, as last read: the times of the
  /// entries are written in it.
  final timeZone = CvField<String>('timeZone');

  /// The columns of the tab, as last written.
  final columns = CvModelListField<CvFormSheetColumn>('columns');

  /// The rows of entries in the tab, as last written (the header aside).
  final rowCount = CvField<int>('rowCount');

  /// The user who linked the spreadsheet.
  final linkedBy = CvField<String>('linkedBy');

  /// The last write that failed, cleared by the next one that works: the
  /// next entry then rewrites the whole tab.
  final error = CvField<String>('error');

  /// The fields of the mixin.
  CvFields get formSheetFields => [
    spreadsheetId,
    tab,
    auto,
    title,
    timeZone,
    columns,
    rowCount,
    linkedBy,
    error,
  ];
}

/// Helpers on a sheet.
extension FormSheetMixinExt on FormSheetMixin {
  /// Whether a new entry is added to the tab when it is stored.
  bool get isAuto => auto.v ?? false;

  /// The columns, an empty list when none was written.
  List<CvFormSheetColumn> get columnList =>
      columns.v ?? const <CvFormSheetColumn>[];
}

/// The sheet of a form,
/// `app/<app>/form_result/<projectId>/<dataId>/<formId>/export/sheet`, read
/// and written by the server only.
class FsFormSheet extends CvFirestoreDocumentBase with FormSheetMixin {
  /// When the spreadsheet was linked.
  final linked = CvField<Timestamp>('linked');

  /// When the tab was last written.
  final synced = CvField<Timestamp>('synced');

  /// When [error] happened.
  final errorTime = CvField<Timestamp>('errorTime');

  /// How many times the whole tab was written: an entry whose row was added
  /// while it was may have lost it, or have it twice.
  final writeCount = CvField<int>('writeCount');

  /// When the entries of the last write of the whole tab were read: an entry
  /// stored before is in it.
  final read = CvField<Timestamp>('read');

  @override
  CvFields get fields => [
    ...formSheetFields,
    linked,
    synced,
    errorTime,
    writeCount,
    read,
  ];
}

/// A sheet in the api: [FsFormSheet], its times as ISO 8601.
class CvFormSheet extends CvModelBase with FormSheetMixin {
  /// When the spreadsheet was linked.
  final linked = CvField<String>('linked');

  /// When the tab was last written.
  final synced = CvField<String>('synced');

  /// When [error] happened.
  final errorTime = CvField<String>('errorTime');

  @override
  CvFields get fields => [...formSheetFields, linked, synced, errorTime];
}

/// The api form of a sheet document.
CvFormSheet formSheetToApi(FsFormSheet sheet) {
  var result = CvFormSheet();
  for (var field in sheet.formSheetFields) {
    result.field(field.name)!.fromCvField(field);
  }
  return result
    ..linked.setValue(sheet.linked.v?.toIso8601String())
    ..synced.setValue(sheet.synced.v?.toIso8601String())
    ..errorTime.setValue(sheet.errorTime.v?.toIso8601String());
}

/// The form a spreadsheet is linked to, `app/<app>/form_sheet/<spreadsheetId>`
/// (server only): a spreadsheet takes the answers of one form, so that a
/// writer of a project cannot point the server at the spreadsheet of
/// another one.
class FsFormSpreadsheetLink extends CvFirestoreDocumentBase {
  /// The project.
  final projectId = CvField<String>('projectId');

  /// The data id of the forms in the project.
  final dataId = CvField<String>('dataId');

  /// The form.
  final formId = CvField<String>('formId');

  @override
  CvFields get fields => [projectId, dataId, formId];
}

var _buildersInitialized = false;

/// Registers the sheet models (idempotent).
void initFormSheetBuilders() {
  if (_buildersInitialized) {
    return;
  }
  _buildersInitialized = true;
  cvAddConstructors([
    CvFormSheetColumn.new,
    FsFormSheet.new,
    CvFormSheet.new,
    FsFormSpreadsheetLink.new,
  ]);
}
