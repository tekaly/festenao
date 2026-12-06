import 'package:festenao_common/festenao_api.dart';
import 'package:festenao_form/festenao_form.dart';

import 'form_api_models.dart';
import 'form_constants.dart';
import 'form_fs_models.dart';

/// The form api of a project, on top of any api service
/// (`FestenaoApiService` or the one of an app built on festenao): the
/// client side of `FormServerHandler`.
class FormApiClient {
  /// The api service used.
  final TkCmsApiServiceBaseV2 apiService;

  /// The project.
  final String projectId;

  /// The data id of the forms in the project ([formDataIdDefault] by
  /// default).
  final String dataId;

  /// The form api of [projectId] through [apiService].
  FormApiClient({
    required this.apiService,
    required this.projectId,
    String? dataId,
  }) : dataId = dataId ?? formDataIdDefault {
    initFormApiBuilders();
  }

  /// The form [formId] of this project.
  FormRef formRef(String formId) =>
      FormRef(projectId: projectId, dataId: dataId, formId: formId);

  /// The definition of an open form (all of it), or of a closed one
  /// (without its questions): for anyone. A draft, or a form that does not
  /// exist, fails with `not-found`.
  Future<ApiFormGetResult> getForm(String formId) =>
      apiService.getApiResult<ApiFormGetResult>(
        ApiRequest(command: apiCommandFormGet)
          ..setQuery(ApiFormGetQuery()..setFormRef(formRef(formId))),
      );

  /// Sends the [answers] of the respondent [uid] (a random id the device
  /// keeps) to the form [formId], played at its version [formVersion] at
  /// [userTimestamp] (the device time). Sent again with the same [uid] and
  /// [userTimestamp], it stays one entry: retry at will.
  ///
  /// With [test] (a writer of the project, signed in), an entry of a
  /// preview.
  ///
  /// The result holds the entry id, or the answers refused when the form
  /// changed meanwhile. A closed form fails with `failed-precondition`.
  Future<ApiFormAddEntryResult> addEntry({
    required String formId,
    required String uid,
    required DateTime userTimestamp,
    required List<CvFormAnswer> answers,
    int? formVersion,
    bool test = false,
  }) => apiService.getApiResult<ApiFormAddEntryResult>(
    ApiRequest(command: apiCommandFormAddEntry)..setQuery(
      ApiFormAddEntryQuery()
        ..setFormRef(formRef(formId))
        ..uid.v = uid
        ..userTimestamp.v = userTimestamp.toUtc().toIso8601String()
        ..formVersion.setValue(formVersion)
        ..answers.v = answers
        ..test.setValue(test ? true : null),
    ),
  );

  /// The respondent [uid] withdraws their entry [entryId], within a day
  /// (`failed-precondition` after).
  Future<ApiFormDeleteEntryResult> withdrawEntry({
    required String formId,
    required String entryId,
    required String uid,
  }) => _deleteEntry(formId: formId, entryId: entryId, uid: uid);

  /// A writer of the project (signed in) deletes the entry [entryId].
  Future<ApiFormDeleteEntryResult> deleteEntry({
    required String formId,
    required String entryId,
  }) => _deleteEntry(formId: formId, entryId: entryId);

  Future<ApiFormDeleteEntryResult> _deleteEntry({
    required String formId,
    required String entryId,
    String? uid,
  }) => apiService.getApiResult<ApiFormDeleteEntryResult>(
    ApiRequest(command: apiCommandFormDeleteEntry)..setQuery(
      ApiFormDeleteEntryQuery()
        ..setFormRef(formRef(formId))
        ..entryId.v = entryId
        ..uid.setValue(uid),
    ),
  );

  /// The entries (the last first, [limit] at most) and the summary of the
  /// form [formId], for a writer of the project (signed in).
  Future<ApiFormEntryListResult> getEntries(String formId, {int? limit}) =>
      apiService.getApiResult<ApiFormEntryListResult>(
        ApiRequest(command: apiCommandFormEntryList)..setQuery(
          ApiFormEntryListQuery()
            ..setFormRef(formRef(formId))
            ..limit.setValue(limit),
        ),
      );
}
