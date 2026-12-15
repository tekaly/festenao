import 'package:festenao_form/festenao_form.dart';

/// A Google spreadsheet as [FormSheetService.getSpreadsheet] reads it.
class FormSpreadsheetInfo {
  /// Its title.
  final String? title;

  /// Its time zone (`Europe/Paris`): the times of the entries are written
  /// in it.
  final String? timeZone;

  /// The titles of its tabs, in order.
  final List<String> tabs;

  /// A spreadsheet [title] in [timeZone] with [tabs].
  const FormSpreadsheetInfo({this.title, this.timeZone, this.tabs = const []});
}

/// Why [FormSheetService] failed: [code] is an api error code.
class FormSheetException implements Exception {
  /// The spreadsheet is not shared with the server
  /// ([FormSheetService.shareWith]) as an editor.
  static const permissionDenied = 'permission-denied';

  /// No such spreadsheet.
  static const notFound = 'not-found';

  /// Google Sheets could not be reached, or refused for another reason.
  static const unavailable = 'unavailable';

  /// One of [permissionDenied], [notFound], [unavailable].
  final String code;

  /// What happened.
  final String message;

  /// A failure [code] and its [message].
  FormSheetException(this.code, this.message);

  @override
  String toString() => 'FormSheetException($code, $message)';
}

/// What the form server needs of Google Sheets to keep the answers of a
/// form in a spreadsheet its organizer created and shared with the server
/// ([shareWith]). A server without one has no sheet export.
///
/// The Google implementation is `FormSheetServiceGoogle`
/// (`package:festenao_form_common/festenao_form_gsheet.dart`);
/// [FormSheetServiceMemory] is the one of the tests and demos.
abstract class FormSheetService {
  /// The address an organizer shares a spreadsheet with, as an editor, so
  /// that the server writes it (the service account of the server); null
  /// when unknown.
  Future<String?> get shareWith;

  /// The title, time zone and tabs of the spreadsheet [spreadsheetId].
  ///
  /// Throws a [FormSheetException]: [FormSheetException.permissionDenied]
  /// when it is not shared with [shareWith], [FormSheetException.notFound]
  /// when there is none.
  Future<FormSpreadsheetInfo> getSpreadsheet(String spreadsheetId);

  /// Replaces what the tab [tab] of [spreadsheetId] holds by [values] (a
  /// row per list), creating the tab when it is missing. The other tabs are
  /// left as they are. Throws a [FormSheetException].
  Future<void> writeTab(
    String spreadsheetId,
    String tab,
    List<List<Object?>> values,
  );

  /// Adds [rows] after the last row of the tab [tab] of [spreadsheetId].
  /// Throws a [FormSheetException].
  Future<void> appendRows(
    String spreadsheetId,
    String tab,
    List<List<Object?>> rows,
  );

  /// [time] as written in a spreadsheet of [timeZone] (an IANA name, the
  /// one of [FormSpreadsheetInfo.timeZone]): `yyyy-MM-dd HH:mm:ss`.
  String formatTime(DateTime time, {String? timeZone});
}

/// A spreadsheet of [FormSheetServiceMemory].
class FormSheetMemorySpreadsheet {
  /// Its title.
  String? title;

  /// Its time zone.
  String? timeZone;

  /// Whether it is shared with the server: when false, any call fails with
  /// [FormSheetException.permissionDenied].
  bool shared;

  /// Its tabs: their rows, by title, in order.
  final tabs = <String, List<List<Object?>>>{};

  /// A spreadsheet [title], [shared] or not.
  FormSheetMemorySpreadsheet({this.title, this.timeZone, this.shared = true});
}

/// A [FormSheetService] in memory: the spreadsheets are [spreadsheets],
/// added by [addSpreadsheet]; the times are written in UTC.
class FormSheetServiceMemory implements FormSheetService {
  /// What [shareWith] answers.
  final String? shareWithAddress;

  /// The spreadsheets, by id.
  final spreadsheets = <String, FormSheetMemorySpreadsheet>{};

  /// When set, every call fails with [FormSheetException.unavailable] (Google
  /// out of reach).
  var unavailable = false;

  /// The calls that wrote: `write <id> <tab>`, `append <id> <tab>`.
  final writes = <String>[];

  /// A service whose address is [shareWithAddress].
  FormSheetServiceMemory({
    this.shareWithAddress = 'forms@server.iam.gserviceaccount.com',
  });

  /// Adds the spreadsheet [id], [shared] with the server unless false; it
  /// has one tab, [tab].
  FormSheetMemorySpreadsheet addSpreadsheet(
    String id, {
    String? title,
    String? timeZone = 'Europe/Paris',
    bool shared = true,
    String tab = 'Feuille 1',
  }) {
    var spreadsheet = FormSheetMemorySpreadsheet(
      title: title ?? id,
      timeZone: timeZone,
      shared: shared,
    );
    spreadsheet.tabs[tab] = [];
    return spreadsheets[id] = spreadsheet;
  }

  FormSheetMemorySpreadsheet _spreadsheet(String spreadsheetId) {
    if (unavailable) {
      throw FormSheetException(
        FormSheetException.unavailable,
        'Google Sheets unavailable',
      );
    }
    var spreadsheet = spreadsheets[spreadsheetId];
    if (spreadsheet == null) {
      throw FormSheetException(
        FormSheetException.notFound,
        'Spreadsheet $spreadsheetId not found',
      );
    }
    if (!spreadsheet.shared) {
      throw FormSheetException(
        FormSheetException.permissionDenied,
        'Spreadsheet $spreadsheetId not shared with $shareWithAddress',
      );
    }
    return spreadsheet;
  }

  @override
  Future<String?> get shareWith async => shareWithAddress;

  @override
  Future<FormSpreadsheetInfo> getSpreadsheet(String spreadsheetId) async {
    var spreadsheet = _spreadsheet(spreadsheetId);
    return FormSpreadsheetInfo(
      title: spreadsheet.title,
      timeZone: spreadsheet.timeZone,
      tabs: spreadsheet.tabs.keys.toList(),
    );
  }

  @override
  Future<void> writeTab(
    String spreadsheetId,
    String tab,
    List<List<Object?>> values,
  ) async {
    var spreadsheet = _spreadsheet(spreadsheetId);
    spreadsheet.tabs[tab] = [for (var row in values) row.toList()];
    writes.add('write $spreadsheetId $tab');
  }

  @override
  Future<void> appendRows(
    String spreadsheetId,
    String tab,
    List<List<Object?>> rows,
  ) async {
    var spreadsheet = _spreadsheet(spreadsheetId);
    (spreadsheet.tabs[tab] ??= []).addAll([for (var row in rows) row.toList()]);
    writes.add('append $spreadsheetId $tab');
  }

  @override
  String formatTime(DateTime time, {String? timeZone}) =>
      formExportTimeText(time.toUtc());
}

final _spreadsheetIdRegExp = RegExp(r'^[A-Za-z0-9_-]{10,200}$');

/// Whether [spreadsheetId] looks like the id of a Google spreadsheet.
bool formIsValidSpreadsheetId(String spreadsheetId) =>
    _spreadsheetIdRegExp.hasMatch(spreadsheetId);

/// The id of the spreadsheet of [text]: its address
/// (`https://docs.google.com/spreadsheets/d/<id>/edit...`) or its id; null
/// when it is neither.
String? formSpreadsheetIdFromText(String text) {
  var trimmed = text.trim();
  if (formIsValidSpreadsheetId(trimmed)) {
    return trimmed;
  }
  var uri = Uri.tryParse(trimmed);
  if (uri == null) {
    return null;
  }
  var segments = uri.pathSegments;
  var index = segments.indexOf('d');
  if (index >= 0 && index + 1 < segments.length) {
    var id = segments[index + 1];
    if (formIsValidSpreadsheetId(id)) {
      return id;
    }
  }
  return null;
}

/// The address of the spreadsheet [spreadsheetId].
Uri formSpreadsheetUri(String spreadsheetId) => Uri.parse(
  'https://docs.google.com/spreadsheets/d/${Uri.encodeComponent(spreadsheetId)}/edit',
);

/// The longest title of a tab.
const formSheetTabMaxLength = 100;

/// The tab the answers of a form in [language] are written to when its
/// organizer names none: `Réponses`, `Answers` in English.
String formSheetTabDefault(String? language) =>
    (language ?? formLanguageDefault).startsWith('en') ? 'Answers' : 'Réponses';
