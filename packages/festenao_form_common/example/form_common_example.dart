// The example of skills/festenao-form-common/SKILL.md.
import 'package:festenao_common/festenao_sdb.dart';
import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_common.dart';

/// An organizer creates and opens a form (db: the forms database of the
/// project).
Future<String> createForm(SdbDatabase db) async {
  var catalog = FormCatalogSdb(db: db);
  var form = await catalog.addForm(
    SdbForm()
      ..name.v = 'Trajets'
      ..questions.v = [
        CvFormQuestion()
          ..id.v = 'name'
          ..type.v = formQuestionTypeText
          ..required.v = true,
      ],
  );
  if (formDefinitionIssues(form).isEmpty) {
    await catalog.updateForm(form.id, (form) => form.status.v = formStatusOpen);
  }
  return form.id;
}

/// Someone answers it.
Future<void> answer(FormApiClient api, String formId, String deviceId) async {
  var result = await api.getForm(formId);
  if (result.open.v != true) {
    return; // Closed: result.form holds its texts.
  }
  var player = FormPlayerController(form: result.form.v!);
  player.setAnswer(
    'name',
    CvFormAnswer()
      ..id.v = 'name'
      ..text.v = 'Ada',
  );
  var sent = await api.addEntry(
    formId: formId,
    uid: deviceId,
    userTimestamp: DateTime.now(),
    formVersion: result.form.v!.version.v,
    answers: player.entryAnswers,
  );
  if (!sent.isStored) {
    // The form changed meanwhile: sent.errorsByQuestionId says where.
  }
}
