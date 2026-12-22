import 'package:festenao_form/festenao_form.dart';
import 'package:googleapis/sheets/v4.dart' show DetailedApiRequestError;
import 'package:http/http.dart' as http;
import 'package:tekartik_gsheet_api_utils/gsheet.dart';
// Every zone: the shorter lists lack those that are links to another one
// (Europe/Luxembourg, Indian/Reunion), whose times would be in UTC.
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'form_sheet.dart';

var _timeZonesInitialized = false;

/// [time] in the time zone [timeZone] (an IANA name) as
/// `yyyy-MM-dd HH:mm:ss`, in UTC when the zone is null or unknown.
String formSheetTimeText(DateTime time, {String? timeZone}) {
  if (timeZone != null) {
    if (!_timeZonesInitialized) {
      tz_data.initializeTimeZones();
      _timeZonesInitialized = true;
    }
    try {
      return formExportTimeText(
        tz.TZDateTime.from(time, tz.getLocation(timeZone)),
      );
    } on tz.LocationNotFoundException catch (_) {
      // UTC below.
    }
  }
  return formExportTimeText(time.toUtc());
}

/// The [FormSheetService] of a server on Google Sheets: [client] writes the
/// spreadsheets shared with the account it is authenticated as, whose
/// address [shareWith] gives. The times are written in the time zone of
/// each spreadsheet.
///
/// On Google Cloud (a Cloud Run function), [FormSheetServiceGoogle.metadataServer]:
/// the service account of the function, no key; the Sheets API enabled in
/// its project.
class FormSheetServiceGoogle implements FormSheetService {
  /// The Sheets client.
  final GSheetClient client;

  final Future<String?> Function() _shareWith;

  /// A service writing through [client], [shareWith] giving the address of
  /// its account.
  FormSheetServiceGoogle({required this.client, required this._shareWith});

  /// A service authenticated as the service account the code runs as on
  /// Google Cloud (its tokens from the metadata server), through
  /// [baseClient] when set. Outside Google Cloud, every call fails with
  /// [FormSheetException.unavailable] and [shareWith] is null.
  factory FormSheetServiceGoogle.metadataServer({http.Client? baseClient}) {
    var auth = GoogleMetadataAuthClient(
      scopes: gsheetScopes,
      baseClient: baseClient,
    );
    return FormSheetServiceGoogle(
      client: GSheetClient(client: auth),
      shareWith: () async {
        try {
          return await auth.serviceAccountEmail();
        } catch (_) {
          return null;
        }
      },
    );
  }

  @override
  Future<String?> get shareWith => _shareWith();

  /// Runs [action], its failures as [FormSheetException].
  Future<T> _call<T>(String spreadsheetId, Future<T> Function() action) async {
    try {
      return await action();
    } on DetailedApiRequestError catch (e) {
      var code = switch (e.status) {
        403 => FormSheetException.permissionDenied,
        404 => FormSheetException.notFound,
        _ => FormSheetException.unavailable,
      };
      throw FormSheetException(
        code,
        'Spreadsheet $spreadsheetId: ${e.status} ${e.message}',
      );
    } on FormSheetException {
      rethrow;
    } catch (e) {
      throw FormSheetException(
        FormSheetException.unavailable,
        'Spreadsheet $spreadsheetId: $e',
      );
    }
  }

  @override
  Future<FormSpreadsheetInfo> getSpreadsheet(String spreadsheetId) =>
      _call(spreadsheetId, () async {
        var info = await client.getSpreadsheet(spreadsheetId);
        return FormSpreadsheetInfo(
          title: info.title,
          timeZone: info.timeZone,
          tabs: [for (var tab in info.tabs) tab.title],
        );
      });

  @override
  Future<void> writeTab(
    String spreadsheetId,
    String tab,
    List<List<Object?>> values,
  ) => _call(spreadsheetId, () => client.writeTab(spreadsheetId, tab, values));

  @override
  Future<void> appendRows(
    String spreadsheetId,
    String tab,
    List<List<Object?>> rows,
  ) => _call(spreadsheetId, () => client.appendRows(spreadsheetId, tab, rows));

  @override
  String formatTime(DateTime time, {String? timeZone}) =>
      formSheetTimeText(time, timeZone: timeZone);
}
