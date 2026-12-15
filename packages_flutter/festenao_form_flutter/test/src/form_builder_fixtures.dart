/// The fixtures of the builder tests and of its screenshot harness.
library;

import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:tkcms_common/tkcms_api.dart' show ApiError, ApiErrorExt;

/// A valid draft: a choice and an integer shown for one of its choices.
SdbForm formBuilderTestRidesForm({String status = formStatusDraft}) => SdbForm()
  ..name.v = 'Rides'
  ..status.v = status
  ..language.v = 'en'
  ..questions.v = [
    CvFormQuestion()
      ..id.v = 'transport'
      ..type.v = formQuestionTypeChoice
      ..text.v = 'How do you come?'
      ..required.v = true
      ..choices.v = [
        CvFormQuestionChoice()
          ..id.v = 'car'
          ..text.v = 'Car',
        CvFormQuestionChoice()
          ..id.v = 'bike'
          ..text.v = 'Bike',
      ],
    CvFormQuestion()
      ..id.v = 'seats'
      ..type.v = formQuestionTypeInt
      ..text.v = 'Free seats'
      ..intMin.v = 0
      ..intMax.v = 8
      ..conditions.v = [
        CvFormQuestionCondition()
          ..questionId.v = 'transport'
          ..choiceIds.v = ['car'],
      ],
  ];

/// Entries as the server lists them, the last first: a test answer
/// (bike), a car with 3 seats, a bike; [deleted] lists the entries
/// deleted. A sheet when [sheetAvailable], [sheetCalls] what was asked
/// of it.
class FormBuilderTestApiClient implements FormApiClient {
  /// The ids of the entries deleted.
  final deleted = <String>[];

  /// Whether the server has the sheet export.
  var sheetAvailable = false;

  /// The sheet of the form, null when none is linked.
  CvFormSheet? sheet;

  /// The sheet commands received: `set <id> <tab> <auto>`, `sync`.
  final sheetCalls = <String>[];

  ApiFormSheetResult _sheetResult() => ApiFormSheetResult()
    ..available.v = sheetAvailable
    ..shareWith.v = 'forms@server.test'
    ..sheet.setValue(sheet);

  @override
  Future<ApiFormSheetResult> getSheet(String formId) async => _sheetResult();

  @override
  Future<ApiFormSheetResult> setSheet(
    String formId, {
    required String? spreadsheetId,
    String? tab,
    bool auto = false,
  }) async {
    sheetCalls.add('set $spreadsheetId $tab $auto');
    if (spreadsheetId == 'not_shared_spreadsheet') {
      throw (ApiError()
            ..code.v = 'permission-denied'
            ..message.v = 'Not shared')
          .exception();
    }
    sheet = spreadsheetId == null
        ? null
        : (CvFormSheet()
            ..spreadsheetId.v = spreadsheetId
            ..title.v = 'Rides sheet'
            ..tab.v = tab ?? 'Answers'
            ..auto.setValue(auto ? true : null)
            ..rowCount.v = 2
            ..synced.v = '2026-12-06T11:00:00.000Z');
    return _sheetResult();
  }

  @override
  Future<ApiFormSheetResult> syncSheet(String formId) async {
    sheetCalls.add('sync');
    return _sheetResult();
  }

  @override
  Future<List<CvFormEntry>> getAllEntries(String formId) async =>
      (await getEntries(formId)).entries.v!;

  @override
  Future<ApiFormEntryListResult> getEntries(
    String formId, {
    int? limit,
    String? before,
  }) async {
    CvFormEntry entry(
      String id,
      List<CvFormAnswer> answers, {
      bool? test,
      required String created,
    }) => CvFormEntry()
      ..id.v = id
      ..formVersion.v = 1
      ..test.setValue(test)
      ..created.v = created
      ..answers.v = answers;
    if (before != null) {
      return ApiFormEntryListResult()..entries.v = [];
    }
    return ApiFormEntryListResult()
      ..entries.v = [
        entry(
          'e3',
          [
            CvFormAnswer()
              ..id.v = 'transport'
              ..choiceId.v = 'bike',
          ],
          test: true,
          created: '2026-12-06T10:02:00.000Z',
        ),
        entry('e2', [
          CvFormAnswer()
            ..id.v = 'transport'
            ..choiceId.v = 'car',
          CvFormAnswer()
            ..id.v = 'seats'
            ..intValue.v = 3,
        ], created: '2026-12-06T10:01:00.000Z'),
        entry('e1', [
          CvFormAnswer()
            ..id.v = 'transport'
            ..choiceId.v = 'bike',
        ], created: '2026-12-06T10:00:00.000Z'),
      ]
      ..summary.v = (CvFormSummary()
        ..entryCount.v = 2
        ..questions.v = {
          'transport': CvFormQuestionSummary()
            ..answeredCount.v = 2
            ..choiceCounts.v = {'car': 1, 'bike': 1},
          'seats': CvFormQuestionSummary()
            ..answeredCount.v = 1
            ..intSum.v = 3
            ..intMin.v = 3
            ..intMax.v = 3,
        });
  }

  @override
  Future<ApiFormDeleteEntryResult> deleteEntry({
    required String formId,
    required String entryId,
  }) async {
    deleted.add(entryId);
    return ApiFormDeleteEntryResult()..entryId.v = entryId;
  }

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}
