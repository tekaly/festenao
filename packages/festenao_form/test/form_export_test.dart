import 'package:festenao_form/festenao_form.dart';
import 'package:test/test.dart';

import 'form_test_forms.dart';

void main() {
  group('export', () {
    CvFormDefinition form() => testForm([
      testQuestion('info', formQuestionTypeInformation),
      testQuestion('name', formQuestionTypeText)..text.v = 'Nom',
      testQuestion(
        'mode',
        formQuestionTypeChoice,
        choices: ['car', 'bike', 'other'],
        otherChoice: 'other',
      )..text.v = 'Mode',
      testQuestion('days', formQuestionTypeChoiceMulti, choices: ['fri', 'sat'])
        ..text.v = 'Jours',
      testQuestion('seats', formQuestionTypeInt)..sheetColumn.v = 'Places',
      testQuestion('ok', formQuestionTypeBool)..text.v = 'Nom',
      testQuestion('day', formQuestionTypeDate),
    ]);

    test('columns', () {
      var columns = formExportColumns(
        form(),
        answers: [
          [textAnswer('gone', 'x'), textAnswer('name', 'Ada')],
        ],
      );
      expect(columns.map((column) => column.title), [
        'Date',
        'Nom',
        'Mode',
        'Jours',
        'Places',
        // Same text as `name`.
        'Nom (2)',
        'day',
        // A question no longer in the form, by its id.
        'gone',
      ]);
      expect(columns.map((column) => column.questionId), [
        null,
        'name',
        'mode',
        'days',
        'seats',
        'ok',
        'day',
        'gone',
      ]);
    });

    test('cells', () {
      var definition = form();
      var mode = definition.question('mode');
      expect(formExportCell(mode, choiceAnswer('mode', 'car')), 'CAR');
      mode!.choice('car')!.sheetValue.v = 'voiture';
      expect(formExportCell(mode, choiceAnswer('mode', 'car')), 'voiture');
      // The free value in place of the choice.
      expect(
        formExportCell(mode, choiceAnswer('mode', 'other', other: 'roller')),
        'roller',
      );
      // An unknown choice by its id.
      expect(formExportCell(mode, choiceAnswer('mode', 'boat')), 'boat');
      expect(
        formExportCell(
          definition.question('days'),
          choicesAnswer('days', ['fri', 'sat']),
        ),
        'FRI, SAT',
      );
      expect(
        formExportCell(
          definition.question('seats'),
          CvFormAnswer()
            ..id.v = 'seats'
            ..intValue.v = 3,
        ),
        3,
      );
      var yes = CvFormAnswer()
        ..id.v = 'ok'
        ..boolValue.v = true;
      expect(formExportCell(definition.question('ok'), yes), 'Oui');
      expect(
        formExportCell(
          definition.question('ok'),
          yes,
          texts: FormExportTexts.en,
        ),
        'Yes',
      );
      expect(
        formExportCell(
          definition.question('day'),
          CvFormAnswer()
            ..id.v = 'day'
            ..date.v = '2027-07-14',
        ),
        '2027-07-14',
      );
      expect(formExportCell(definition.question('name'), null), isNull);
      expect(
        formExportCell(definition.question('name'), textAnswer('name', ' ')),
        isNull,
      );
      // A question no longer in the form.
      expect(formExportCell(null, choiceAnswer('mode', 'car')), 'car');
    });

    test('table', () {
      var table = formExportTable(form()..language.v = 'en', [
        FormExportEntry(
          time: DateTime.utc(2027, 7, 14, 9, 5, 3),
          answers: [
            textAnswer('name', 'Ada'),
            CvFormAnswer()
              ..id.v = 'ok'
              ..boolValue.v = false,
          ],
        ),
        FormExportEntry(time: null, answers: [choiceAnswer('mode', 'bike')]),
      ], formatTime: formExportTimeText);
      expect(table.header, [
        'Date',
        'Nom',
        'Mode',
        'Jours',
        'Places',
        'Nom (2)',
        'day',
      ]);
      expect(table.rows, [
        ['2027-07-14 09:05:03', 'Ada', null, null, null, 'No', null],
        [null, null, 'BIKE', null, null, null, null],
      ]);
      expect(table.values.length, 3);
    });

    test('time text', () {
      expect(
        formExportTimeText(DateTime(2027, 1, 2, 3, 4, 5)),
        '2027-01-02 03:04:05',
      );
    });
  });
}
