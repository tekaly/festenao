import 'dart:convert';
import 'dart:typed_data';

import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_api.dart';
import 'package:tekartik_app_csv/app_csv.dart';

/// What a spreadsheet app may read as a formula in a text that is not at its
/// start: a formula character after a `;` or a tab (the separators of other
/// apps and languages) or a line break, quotes in between or not.
final _csvInnerFormulaRegExp = RegExp(r'([;\t\r\n]"*)([=+\-@])');

/// [cell] as written in a csv file: a text a spreadsheet app would read as
/// a formula (starting with `=`, `+`, `-`, `@`, a tab or a carriage return)
/// gets a `'` first, as anyone may answer a public form; a null is empty.
///
/// So does each of these characters after a `;`, a tab or a line break: an
/// app that splits the columns there (a French Excel, at each `;`) would
/// read a cell of its own.
Object formCsvCell(Object? cell) {
  if (cell is String && cell.isNotEmpty) {
    var text = cell.replaceAllMapped(
      _csvInnerFormulaRegExp,
      (match) => "${match[1]}'${match[2]}",
    );
    return const {'=', '+', '-', '@', '\t', '\r'}.contains(cell[0])
        ? "'$text"
        : text;
  }
  return cell ?? '';
}

/// The answers of [entries] (the test ones left out, the oldest first) to
/// [form] as a csv text: a row per entry, the time of the entry (its local
/// time) then a column per question ([formExportTable]).
String formResultsCsv(
  CvFormDefinitionMixin form,
  Iterable<CvFormEntry> entries,
) {
  var kept = [
    for (var entry in entries)
      if (!entry.isTest) entry,
  ]..sort((a, b) => (a.created.v ?? '').compareTo(b.created.v ?? ''));
  var table = formExportTable(form, [
    for (var entry in kept)
      FormExportEntry(
        time: DateTime.tryParse(entry.created.v ?? ''),
        answers: entry.answers.v ?? const [],
      ),
  ]);
  return const ListToCsvConverter().convert([
    for (var row in table.values) [for (var cell in row) formCsvCell(cell)],
  ]);
}

/// [csv] as the bytes of a file spreadsheet apps read (UTF-8 with a byte
/// order mark, for the accents).
Uint8List formCsvBytes(String csv) =>
    Uint8List.fromList([...csvExcelCompatibilityBom, ...utf8.encode(csv)]);

/// The name of the csv file of the answers of a form named [name] ([formId]
/// when none): `trajets_2027-07-14.csv`.
String formResultsCsvFilename(String? name, String formId, DateTime now) {
  var base = (name ?? '').toLowerCase().replaceAll(
    RegExp(r'[^a-z0-9àâäçéèêëîïôöùûüÿœæ]+'),
    '_',
  );
  base = base.replaceAll(RegExp(r'^_+|_+$'), '');
  if (base.isEmpty) {
    base = formId;
  }
  var day =
      '${now.year.toString().padLeft(4, '0')}-'
      '${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}';
  return '${base}_$day.csv';
}
