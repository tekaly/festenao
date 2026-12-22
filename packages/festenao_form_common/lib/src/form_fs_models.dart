import 'package:festenao_form/festenao_form.dart';
import 'package:tekartik_app_cv_firestore/app_cv_firestore.dart';

import 'form_constants.dart';

/// A form of a project: where its definition and its results are.
class FormRef {
  /// The project.
  final String projectId;

  /// The data id of the forms in the project, [formDataIdDefault] unless an
  /// app keeps them with its own data.
  final String dataId;

  /// The form, the id of its record.
  final String formId;

  /// The form [formId] of [projectId], in [dataId] ([formDataIdDefault]
  /// when null).
  const FormRef({required this.projectId, String? dataId, required this.formId})
    : dataId = dataId ?? formDataIdDefault;

  @override
  String toString() => 'FormRef($projectId, $dataId, $formId)';
}

/// What an entry holds, shared by its Firestore document and the api.
mixin FormEntryMixin implements CvModel {
  /// The project.
  final projectId = CvField<String>('projectId');

  /// The data id of the forms in the project.
  final dataId = CvField<String>('dataId');

  /// The form.
  final formId = CvField<String>('formId');

  /// The version of the form the answers were checked against.
  final formVersion = CvField<int>('formVersion');

  /// When it was answered, on the device (ISO 8601): with the respondent id,
  /// what makes the same entry sent twice one entry.
  final userTimestamp = CvField<String>('userTimestamp');

  /// The account of the respondent when signed in, from the request (never
  /// from the query).
  final userId = CvField<String>('userId');

  /// The answers kept, normalized, in the order of the questions.
  final answers = CvModelListField<CvFormAnswer>('answers');

  /// An entry sent from the preview of an editor: out of the summary and of
  /// the exports.
  final test = CvField<bool>('test');

  /// The fields of the mixin.
  CvFields get formEntryFields => [
    projectId,
    dataId,
    formId,
    formVersion,
    userTimestamp,
    userId,
    answers,
    test,
  ];
}

/// Helpers on an entry.
extension FormEntryMixinExt on FormEntryMixin {
  /// Whether it comes from a preview.
  bool get isTest => test.v ?? false;
}

/// An entry, `app/<app>/form_result/<projectId>/<dataId>/<formId>/entry/<id>`,
/// read and written by the server only.
class FsFormEntry extends CvFirestoreDocumentBase with FormEntryMixin {
  /// The respondent id (a device id): whoever holds it may withdraw the
  /// entry for a day. Never sent back by the api.
  final uid = CvField<String>('uid');

  /// When the server stored it.
  final created = CvField<Timestamp>('created');

  @override
  CvFields get fields => [...formEntryFields, uid, created];
}

/// A report of a form, `app/<app>/form_report/<id>`: someone told the app
/// the form is a scam, offensive... Written by the server only, for the
/// admins of the app.
class FsFormReport extends CvFirestoreDocumentBase {
  /// The project of the form.
  final projectId = CvField<String>('projectId');

  /// The data id of the forms of the project.
  final dataId = CvField<String>('dataId');

  /// The form.
  final formId = CvField<String>('formId');

  /// The name of the form when reported.
  final formName = CvField<String>('formName');

  /// One of [formReportReasons].
  final reason = CvField<String>('reason');

  /// What the reporter added, null when nothing.
  final message = CvField<String>('message');

  /// The respondent id of the device reporting.
  final uid = CvField<String>('uid');

  /// When the server stored it.
  final created = CvField<Timestamp>('created');

  /// Whether an admin of the app handled it (checked the form, acted).
  final handled = CvField<bool>('handled');

  /// When it was last marked handled or not.
  final handledAt = CvField<Timestamp>('handledAt');

  /// The admin who marked it.
  final handledBy = CvField<String>('handledBy');

  @override
  CvFields get fields => [
    projectId,
    dataId,
    formId,
    formName,
    reason,
    message,
    uid,
    created,
    handled,
    handledAt,
    handledBy,
  ];
}

/// A report of a form, as an admin of the app reads it
/// ([apiCommandFormReportList]).
class CvFormReport extends CvModelBase {
  /// The report id.
  final id = CvField<String>('id');

  /// The project (workspace) of the form.
  final projectId = CvField<String>('projectId');

  /// The data id of the forms of the project.
  final dataId = CvField<String>('dataId');

  /// The form.
  final formId = CvField<String>('formId');

  /// The name of the form when reported.
  final formName = CvField<String>('formName');

  /// One of [formReportReasons].
  final reason = CvField<String>('reason');

  /// What the reporter added, null when nothing.
  final message = CvField<String>('message');

  /// The respondent id of the device reporting.
  final uid = CvField<String>('uid');

  /// When the server stored it (ISO 8601): the `before` of the next page.
  final created = CvField<String>('created');

  /// True once an admin marked it handled, null otherwise.
  final handled = CvField<bool>('handled');

  /// When it was last marked (ISO 8601).
  final handledAt = CvField<String>('handledAt');

  @override
  CvFields get fields => [
    id,
    projectId,
    dataId,
    formId,
    formName,
    reason,
    message,
    uid,
    created,
    handled,
    handledAt,
  ];
}

/// The api form of a report document.
CvFormReport formReportToApi(FsFormReport report) => CvFormReport()
  ..id.v = report.id
  ..projectId.v = report.projectId.v
  ..dataId.v = report.dataId.v
  ..formId.v = report.formId.v
  ..formName.v = report.formName.v
  ..reason.v = report.reason.v
  ..message.v = report.message.v
  ..uid.v = report.uid.v
  ..created.setValue(report.created.v?.toIso8601String())
  ..handled.setValue(report.handled.v == true ? true : null)
  ..handledAt.setValue(report.handledAt.v?.toIso8601String());

/// An entry in the api: [FsFormEntry] without its respondent id, its time as
/// ISO 8601.
class CvFormEntry extends CvModelBase with FormEntryMixin {
  /// Its id.
  final id = CvField<String>('id');

  /// When the server stored it.
  final created = CvField<String>('created');

  @override
  CvFields get fields => [id, ...formEntryFields, created];
}

/// The api form of an entry document.
CvFormEntry formEntryToApi(FsFormEntry entry) {
  var result = CvFormEntry()..id.v = entry.id;
  for (var field in entry.formEntryFields) {
    result.field(field.name)!.fromCvField(field);
  }
  return result..created.setValue(entry.created.v?.toIso8601String());
}

/// The answers of a form to one question, counted.
class CvFormQuestionSummary extends CvModelBase {
  /// The entries that answered it.
  final answeredCount = CvField<int>('answeredCount');

  /// The entries per choice id (`choice` and `choice_multi`).
  final choiceCounts = CvField<Map>('choiceCounts');

  /// The sum of the numbers answered (`int`), their average being
  /// `intSum / answeredCount`.
  final intSum = CvField<int>('intSum');

  /// The lowest number answered; null after the entry that held it was
  /// deleted, until the summary is rebuilt.
  final intMin = CvField<int>('intMin');

  /// The highest number answered; null as [intMin].
  final intMax = CvField<int>('intMax');

  /// The entries that answered yes (`bool`).
  final boolTrue = CvField<int>('boolTrue');

  /// The entries that answered no (`bool`).
  final boolFalse = CvField<int>('boolFalse');

  @override
  CvFields get fields => [
    answeredCount,
    choiceCounts,
    intSum,
    intMin,
    intMax,
    boolTrue,
    boolFalse,
  ];
}

/// Helpers on a question summary.
extension CvFormQuestionSummaryExt on CvFormQuestionSummary {
  /// The entries that picked [choiceId].
  int choiceCount(String choiceId) =>
      (choiceCounts.v?[choiceId] as num?)?.toInt() ?? 0;

  /// The average of the numbers answered, null when none.
  double? get intAverage {
    var count = answeredCount.v ?? 0;
    var sum = intSum.v;
    return (count > 0 && sum != null) ? sum / count : null;
  }
}

/// What a summary holds, shared by its Firestore document and the api.
mixin FormSummaryMixin implements CvModel {
  /// The project.
  final projectId = CvField<String>('projectId');

  /// The data id of the forms in the project.
  final dataId = CvField<String>('dataId');

  /// The form.
  final formId = CvField<String>('formId');

  /// The entries, the test ones left out.
  final entryCount = CvField<int>('entryCount');

  /// The answers counted, by question id.
  final questions = CvModelMapField<CvFormQuestionSummary>('questions');

  /// The fields of the mixin.
  CvFields get formSummaryFields => [
    projectId,
    dataId,
    formId,
    entryCount,
    questions,
  ];
}

/// The summary of a form, `app/<app>/form_result/<projectId>/<dataId>/<formId>`,
/// read and written by the server only; its entries are below it.
class FsFormSummary extends CvFirestoreDocumentBase with FormSummaryMixin {
  /// When the last entry was stored.
  final lastEntry = CvField<Timestamp>('lastEntry');

  @override
  CvFields get fields => [...formSummaryFields, lastEntry];
}

/// A summary in the api: [FsFormSummary], its time as ISO 8601.
class CvFormSummary extends CvModelBase with FormSummaryMixin {
  /// When the last entry was stored.
  final lastEntry = CvField<String>('lastEntry');

  @override
  CvFields get fields => [...formSummaryFields, lastEntry];
}

/// The api form of a summary document.
CvFormSummary formSummaryToApi(FsFormSummary summary) {
  var result = CvFormSummary();
  for (var field in summary.formSummaryFields) {
    result.field(field.name)!.fromCvField(field);
  }
  return result..lastEntry.setValue(summary.lastEntry.v?.toIso8601String());
}

/// Counts the [answers] of one entry in [summary], or takes them out with a
/// [sign] of -1.
///
/// The counts and the sums go both ways; taking out the lowest or the
/// highest number of a question leaves its bound unknown (null).
void formSummaryApply(
  FormSummaryMixin summary,
  Iterable<CvFormAnswer> answers, {
  int sign = 1,
}) {
  assert(sign == 1 || sign == -1);
  summary.entryCount.v = _atLeastZero((summary.entryCount.v ?? 0) + sign);
  var questions = Map<String, CvFormQuestionSummary>.of(
    summary.questions.v ?? const {},
  );
  for (var answer in answers) {
    var questionId = answer.id.v;
    if (questionId == null || formAnswerIsEmpty(answer)) {
      continue;
    }
    var question = questions[questionId] ??= CvFormQuestionSummary();
    question.answeredCount.v = _atLeastZero(
      (question.answeredCount.v ?? 0) + sign,
    );
    var choiceIds = {?answer.choiceId.v, ...?answer.choiceIds.v};
    if (choiceIds.isNotEmpty) {
      var counts = Map<String, Object?>.of(
        question.choiceCounts.v?.cast<String, Object?>() ?? const {},
      );
      for (var choiceId in choiceIds) {
        var count = ((counts[choiceId] as num?)?.toInt() ?? 0) + sign;
        if (count > 0) {
          counts[choiceId] = count;
        } else {
          counts.remove(choiceId);
        }
      }
      question.choiceCounts.v = counts;
    } else if (answer.intValue.v case var value?) {
      question.intSum.v = (question.intSum.v ?? 0) + sign * value;
      if (sign > 0) {
        var min = question.intMin.v;
        var max = question.intMax.v;
        // The first number, or a bound known: an unknown bound (after a
        // delete) stays unknown.
        var first = question.answeredCount.v == 1;
        if (first || (min != null && value < min)) {
          question.intMin.v = value;
        }
        if (first || (max != null && value > max)) {
          question.intMax.v = value;
        }
      } else {
        if (question.intMin.v == value) {
          question.intMin.clear();
        }
        if (question.intMax.v == value) {
          question.intMax.clear();
        }
      }
    } else if (answer.boolValue.v case var value?) {
      var field = value ? question.boolTrue : question.boolFalse;
      field.v = _atLeastZero((field.v ?? 0) + sign);
    }
    if (question.answeredCount.v == 0) {
      questions.remove(questionId);
    }
  }
  summary.questions.v = questions;
}

/// Corrects [summary] for one entry counted in it, whose answers [before]
/// became [after]: the entry stays counted once, only the answers that
/// changed are taken out and counted, so that a bound held by an answer that
/// did not change is kept.
void formSummaryReplace(
  FormSummaryMixin summary, {
  required Iterable<CvFormAnswer> before,
  required Iterable<CvFormAnswer> after,
}) {
  var beforeById = formAnswersById(before);
  var afterById = formAnswersById(after);
  var removed = [
    for (var MapEntry(key: id, value: answer) in beforeById.entries)
      if (answer != afterById[id]) answer,
  ];
  var added = [
    for (var MapEntry(key: id, value: answer) in afterById.entries)
      if (answer != beforeById[id]) answer,
  ];
  // The only answer to a question goes out first (the new number is then
  // both bounds), the others last (a new bound is seen before one is lost).
  bool isOnlyOne(CvFormAnswer answer) =>
      (summary.questions.v?[answer.id.v]?.answeredCount.v ?? 0) <= 1;
  var first = removed.where(isOnlyOne).toList();
  var last = removed.where((answer) => !first.contains(answer)).toList();
  var entryCount = summary.entryCount.v;
  formSummaryApply(summary, first, sign: -1);
  formSummaryApply(summary, added);
  formSummaryApply(summary, last, sign: -1);
  summary.entryCount.v = entryCount;
}

int _atLeastZero(int value) => value < 0 ? 0 : value;

/// The summary of [entries] from scratch (the test ones left out), for a
/// form whose summary lost a bound or was never kept.
void formSummaryRebuild(
  FormSummaryMixin summary,
  Iterable<FormEntryMixin> entries,
) {
  summary
    ..entryCount.v = 0
    ..questions.v = {};
  for (var entry in entries) {
    if (!entry.isTest) {
      formSummaryApply(summary, entry.answers.v ?? const []);
    }
  }
}

var _buildersInitialized = false;

/// Registers the entry and summary models (idempotent).
void initFormFsBuilders() {
  if (_buildersInitialized) {
    return;
  }
  _buildersInitialized = true;
  initFormBuilders();
  cvAddConstructors([
    FsFormEntry.new,
    FsFormReport.new,
    CvFormEntry.new,
    CvFormQuestionSummary.new,
    FsFormSummary.new,
    CvFormSummary.new,
  ]);
}
