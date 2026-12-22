import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_api.dart'
    show
        ApiFormAddEntryResult,
        ApiFormGetResult,
        FormApiClient,
        initFormApiBuilders;
import 'package:festenao_form_funi/demo.dart';
import 'package:tekartik_http/http.dart' show HttpClientFactory;
import 'package:tkcms_common/tkcms_api.dart'
    show ApiException, TkCmsApiServiceBaseV2, apiVersion2;

import 'form_player_config.dart';

/// The form a page asks for does not exist, or is a draft (the server
/// answers both the same way).
class FormPlayerNotFoundException implements Exception {
  /// The project asked for.
  final String projectId;

  /// The form asked for.
  final String formId;

  /// No form [formId] in the project [projectId].
  FormPlayerNotFoundException({required this.projectId, required this.formId});

  @override
  String toString() => 'FormPlayerNotFoundException($projectId, $formId)';
}

/// The form takes no answers (any more): closed, out of its schedule, or
/// not ready (an editor is changing it). Answers sent to it are lost.
class FormPlayerClosedException implements Exception {
  /// The project of the form.
  final String projectId;

  /// The form.
  final String formId;

  /// The form [formId] of the project [projectId] takes no answers.
  FormPlayerClosedException({required this.projectId, required this.formId});

  @override
  String toString() => 'FormPlayerClosedException($projectId, $formId)';
}

/// The answers were stored more than a day ago, others are sent for the
/// same entry: the ones stored no longer change.
class FormPlayerTooLateException implements Exception {
  /// The project of the form.
  final String projectId;

  /// The form.
  final String formId;

  /// The entry sent to the form [formId] of the project [projectId] no
  /// longer changes.
  FormPlayerTooLateException({required this.projectId, required this.formId});

  @override
  String toString() => 'FormPlayerTooLateException($projectId, $formId)';
}

/// The server of the page: reads a form, takes its answers. Any other
/// failure (the network, the server) is thrown as is: the page offers to
/// try again.
abstract class FormPlayerApi {
  /// The form [formId] of the project [projectId]: whether it takes answers
  /// and its definition (without its questions when closed). Throws a
  /// [FormPlayerNotFoundException] when there is none.
  Future<ApiFormGetResult> getForm({
    required String projectId,
    required String formId,
  });

  /// Sends [answers] to the form [formId] of the project [projectId], played
  /// at its version [formVersion], by the respondent [uid] (an id the device
  /// keeps) at [userTimestamp]. Sent again with the same [uid] and
  /// [userTimestamp], it stays one entry, holding the last [answers].
  ///
  /// The result holds the entry id, or the answers refused when the form
  /// changed meanwhile (`ApiFormAddEntryResultExt.isStored` false). Throws
  /// a [FormPlayerNotFoundException] when the form is gone, a
  /// [FormPlayerClosedException] when it takes no answers, a
  /// [FormPlayerTooLateException] when the entry holds other answers since
  /// more than a day.
  Future<ApiFormAddEntryResult> addEntry({
    required String projectId,
    required String formId,
    required String uid,
    required DateTime userTimestamp,
    required List<CvFormAnswer> answers,
    int? formVersion,
  });
}

/// A server that takes the reports of its forms (someone tells the app a
/// form is a scam, offensive...): the about screen of the page offers to
/// report a form when its [FormPlayerApi] is one (the client of a server,
/// the demo).
abstract class FormPlayerReportApi implements FormPlayerApi {
  /// Reports the form [formId] of the project [projectId] for [reason]
  /// (one of `formReportReasons`), with an optional [message], as the
  /// respondent [uid]. Throws a [FormPlayerNotFoundException] when there
  /// is no such form; any other failure as is.
  Future<void> report({
    required String projectId,
    required String formId,
    required String uid,
    required String reason,
    String? message,
  });
}

/// The form api of a festenao server ([FormApiClient] over the http
/// `command` function of [FormPlayerConfig.apiUri]): no user, no Firebase,
/// what an anonymous respondent needs.
class FormPlayerApiClient implements FormPlayerReportApi {
  /// The api service, plain http.
  final TkCmsApiServiceBaseV2 apiService;

  /// The data id of the forms in a project, `form` when null.
  final String? dataId;

  /// The api of the server of [config], through [httpClientFactory] (the
  /// browser's in a page).
  FormPlayerApiClient({
    required FormPlayerConfig config,
    required HttpClientFactory httpClientFactory,
  }) : this.service(
         apiService: TkCmsApiServiceBaseV2(
           httpClientFactory: httpClientFactory,
           apiVersion: apiVersion2,
           httpsApiUri: config.apiUri,
           app: config.app,
         ),
         dataId: config.dataId,
       );

  /// The form api through [apiService] (its app is the one of the
  /// requests), the forms in [dataId].
  FormPlayerApiClient.service({required this.apiService, this.dataId}) {
    initFormApiBuilders();
  }

  FormApiClient _client(String projectId) => FormApiClient(
    apiService: apiService,
    projectId: projectId,
    dataId: dataId,
  );

  @override
  Future<ApiFormGetResult> getForm({
    required String projectId,
    required String formId,
  }) async {
    try {
      return await _client(projectId).getForm(formId);
    } on ApiException catch (e) {
      if (e.error?.code.v == 'not-found') {
        throw FormPlayerNotFoundException(projectId: projectId, formId: formId);
      }
      rethrow;
    }
  }

  @override
  Future<ApiFormAddEntryResult> addEntry({
    required String projectId,
    required String formId,
    required String uid,
    required DateTime userTimestamp,
    required List<CvFormAnswer> answers,
    int? formVersion,
  }) async {
    try {
      return await _client(projectId).addEntry(
        formId: formId,
        uid: uid,
        userTimestamp: userTimestamp,
        answers: answers,
        formVersion: formVersion,
      );
    } on ApiException catch (e) {
      switch (e.error?.code.v) {
        case 'not-found':
          throw FormPlayerNotFoundException(
            projectId: projectId,
            formId: formId,
          );
        case 'failed-precondition':
          throw FormPlayerClosedException(projectId: projectId, formId: formId);
        case 'already-exists':
          throw FormPlayerTooLateException(
            projectId: projectId,
            formId: formId,
          );
      }
      rethrow;
    }
  }

  @override
  Future<void> report({
    required String projectId,
    required String formId,
    required String uid,
    required String reason,
    String? message,
  }) async {
    try {
      await _client(
        projectId,
      ).report(formId: formId, uid: uid, reason: reason, message: message);
    } on ApiException catch (e) {
      if (e.error?.code.v == 'not-found') {
        throw FormPlayerNotFoundException(projectId: projectId, formId: formId);
      }
      rethrow;
    }
  }
}

/// The project of the demo forms ([FormPlayerApiDemo]).
const formPlayerDemoProjectId = 'demo';

/// The demo form, one question per screen: `/f/demo/demo`.
const formPlayerDemoFormId = 'demo';

/// The demo form on one page: `/f/demo/page`.
const formPlayerDemoPageFormId = 'page';

/// The demo form, closed: `/f/demo/closed`.
const formPlayerDemoClosedFormId = 'closed';

/// The ids of the demo forms, in the order the page lists them.
const formPlayerDemoFormIds = [
  formPlayerDemoFormId,
  formPlayerDemoPageFormId,
  formPlayerDemoClosedFormId,
];

/// A server in memory holding the demo forms of the project
/// [formPlayerDemoProjectId] ([formPlayerDemoFormIds]): the page without a
/// server, to try it or debug it. It checks the answers as a server does
/// and keeps them ([entries]), and the reports ([reports]).
class FormPlayerApiDemo implements FormPlayerReportApi {
  /// How long each call waits, as a network would.
  final Duration delay;

  /// The answers taken, in order.
  final entries = <List<CvFormAnswer>>[];

  /// The reports taken, in order.
  final reports = <({String formId, String reason, String? message})>[];

  /// The demo server, answering after [delay].
  FormPlayerApiDemo({this.delay = const Duration(milliseconds: 300)}) {
    initFormBuilders();
    initFormApiBuilders();
  }

  /// The demo form [formId], at version 1; null when there is none.
  CvFormDefinition? _form(String formId) {
    var form = switch (formId) {
      formPlayerDemoFormId => formPlayerDemoForm(),
      formPlayerDemoPageFormId => formPlayerDemoForm(layout: formLayoutPage),
      formPlayerDemoClosedFormId =>
        formPlayerDemoForm()..status.v = formStatusClosed,
      _ => null,
    };
    return form
      ?..status.v ??= formStatusOpen
      ..version.v = 1;
  }

  Future<void> _wait() =>
      delay == Duration.zero ? Future<void>.value() : Future.delayed(delay);

  @override
  Future<ApiFormGetResult> getForm({
    required String projectId,
    required String formId,
  }) async {
    await _wait();
    var form = projectId == formPlayerDemoProjectId ? _form(formId) : null;
    if (form == null) {
      throw FormPlayerNotFoundException(projectId: projectId, formId: formId);
    }
    var open = form.effectiveStatus == formStatusOpen;
    if (!open) {
      // As the server: the texts of a closed form, not its questions.
      form.questions.clear();
    }
    return ApiFormGetResult()
      ..open.v = open
      ..form.v = form;
  }

  @override
  Future<ApiFormAddEntryResult> addEntry({
    required String projectId,
    required String formId,
    required String uid,
    required DateTime userTimestamp,
    required List<CvFormAnswer> answers,
    int? formVersion,
  }) async {
    await _wait();
    var form = projectId == formPlayerDemoProjectId ? _form(formId) : null;
    if (form == null) {
      throw FormPlayerNotFoundException(projectId: projectId, formId: formId);
    }
    if (form.effectiveStatus != formStatusOpen) {
      throw FormPlayerClosedException(projectId: projectId, formId: formId);
    }
    var checked = formValidateAnswers(form, answers);
    if (checked.errors.isNotEmpty) {
      throw StateError('Refused answers ${checked.errors}');
    }
    entries.add(checked.answers);
    return ApiFormAddEntryResult()
      ..entryId.v = 'demo_${entries.length}'
      ..formVersion.v = form.version.v;
  }

  @override
  Future<void> report({
    required String projectId,
    required String formId,
    required String uid,
    required String reason,
    String? message,
  }) async {
    await _wait();
    var form = projectId == formPlayerDemoProjectId ? _form(formId) : null;
    if (form == null) {
      throw FormPlayerNotFoundException(projectId: projectId, formId: formId);
    }
    reports.add((formId: formId, reason: reason, message: message));
  }
}
