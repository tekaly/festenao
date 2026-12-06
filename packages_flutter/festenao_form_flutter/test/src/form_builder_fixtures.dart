/// The fixtures of the builder tests and of its screenshot harness.
library;

import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_common.dart';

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
/// deleted.
class FormBuilderTestApiClient implements FormApiClient {
  /// The ids of the entries deleted.
  final deleted = <String>[];

  @override
  Future<ApiFormEntryListResult> getEntries(String formId, {int? limit}) async {
    CvFormEntry entry(String id, List<CvFormAnswer> answers, {bool? test}) =>
        CvFormEntry()
          ..id.v = id
          ..formVersion.v = 1
          ..test.setValue(test)
          ..created.v = '2026-12-06T10:00:00.000Z'
          ..answers.v = answers;
    return ApiFormEntryListResult()
      ..entries.v = [
        entry('e3', [
          CvFormAnswer()
            ..id.v = 'transport'
            ..choiceId.v = 'bike',
        ], test: true),
        entry('e2', [
          CvFormAnswer()
            ..id.v = 'transport'
            ..choiceId.v = 'car',
          CvFormAnswer()
            ..id.v = 'seats'
            ..intValue.v = 3,
        ]),
        entry('e1', [
          CvFormAnswer()
            ..id.v = 'transport'
            ..choiceId.v = 'bike',
        ]),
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
