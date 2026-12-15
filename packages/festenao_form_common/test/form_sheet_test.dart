import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:test/test.dart';

void main() {
  group('sheet', () {
    test('the spreadsheet of a link', () {
      const id = '1AbCdEfGhIjKlMnOpQrStUvWxYz0123456789_-abcd';
      for (var text in [
        id,
        ' $id ',
        'https://docs.google.com/spreadsheets/d/$id/edit#gid=0',
        'https://docs.google.com/spreadsheets/d/$id',
        'https://docs.google.com/spreadsheets/u/1/d/$id/edit?usp=sharing',
      ]) {
        expect(formSpreadsheetIdFromText(text), id, reason: text);
      }
      for (var text in [
        '',
        'short',
        'https://docs.google.com/spreadsheets/',
        'https://example.com/d/a/b',
        'a/b',
      ]) {
        expect(formSpreadsheetIdFromText(text), isNull, reason: text);
      }
      expect(
        formSpreadsheetUri(id).toString(),
        'https://docs.google.com/spreadsheets/d/$id/edit',
      );
    });

    test('the default tab', () {
      expect(formSheetTabDefault(null), 'Réponses');
      expect(formSheetTabDefault('fr'), 'Réponses');
      expect(formSheetTabDefault('en'), 'Answers');
    });

    test('memory sheets', () async {
      var sheets = FormSheetServiceMemory();
      sheets.addSpreadsheet('spreadsheet_one', title: 'One');
      sheets.addSpreadsheet('spreadsheet_two', shared: false);
      var info = await sheets.getSpreadsheet('spreadsheet_one');
      expect(info.title, 'One');
      expect(info.tabs, ['Feuille 1']);
      await sheets.writeTab('spreadsheet_one', 'Réponses', [
        ['a'],
      ]);
      await sheets.appendRows('spreadsheet_one', 'Réponses', [
        [1],
      ]);
      expect(sheets.spreadsheets['spreadsheet_one']!.tabs['Réponses'], [
        ['a'],
        [1],
      ]);
      expect((await sheets.getSpreadsheet('spreadsheet_one')).tabs, [
        'Feuille 1',
        'Réponses',
      ]);
      Future<void> expectCode(Future<void> Function() call, String code) async {
        try {
          await call();
          fail('should fail');
        } on FormSheetException catch (e) {
          expect(e.code, code);
        }
      }

      await expectCode(
        () => sheets.getSpreadsheet('spreadsheet_two'),
        FormSheetException.permissionDenied,
      );
      await expectCode(
        () => sheets.getSpreadsheet('spreadsheet_none'),
        FormSheetException.notFound,
      );
      sheets.unavailable = true;
      await expectCode(
        () => sheets.appendRows('spreadsheet_one', 'Réponses', []),
        FormSheetException.unavailable,
      );
      expect(
        sheets.formatTime(DateTime.utc(2027, 7, 14, 9, 5)),
        '2027-07-14 09:05:00',
      );
    });
  });
}
