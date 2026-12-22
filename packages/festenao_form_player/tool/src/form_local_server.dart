/// A form server on this machine: the festenao projects server with the
/// form api, its Firestore in memory, on a real http port. The page of the
/// forms (Flutter or jaspr) runs against it as against a deployed one, its
/// api url and app given the same way. Dart VM only (a tool, a test).
library;

import 'package:festenao_common/festenao_firestore.dart';
import 'package:festenao_common/festenao_sdb.dart';
import 'package:festenao_common/server/festenao_projects_server_app.dart';
import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:festenao_form_common/test/form_server_test_runner.dart';
import 'package:festenao_form_funi/demo.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:tkcms_common/tkcms_firebase.dart';
import 'package:tkcms_common/tkcms_flavor.dart';
import 'package:tkcms_common/tkcms_server.dart';

/// The project of the forms of the local server.
const formLocalProjectId = 'local';

/// The demo form, one question per screen.
const formLocalDemoFormId = 'demo';

/// The demo form on one page.
const formLocalPageFormId = 'page';

/// The demo form, closed.
const formLocalClosedFormId = 'closed';

/// The demo form, open in a week.
const formLocalSoonFormId = 'soon';

/// The demo form, a draft: not found by the page.
const formLocalDraftFormId = 'draft';

/// The forms of the local server, by id.
Map<String, CvFormDefinition> formLocalForms({DateTime? now}) {
  now ??= DateTime.now();
  return {
    formLocalDemoFormId: formPlayerDemoForm(),
    formLocalPageFormId: formPlayerDemoForm(layout: formLayoutPage),
    formLocalClosedFormId: formPlayerDemoForm()..status.v = formStatusClosed,
    formLocalSoonFormId: formPlayerDemoForm()
      ..openAt.v = now.add(const Duration(days: 7)).toUtc().toIso8601String(),
    formLocalDraftFormId: formPlayerDemoForm()..status.v = formStatusDraft,
  };
}

/// The question [FormLocalServer.changeForm] adds first.
const formLocalAddedQuestionId = 'added';

/// The local form server: [start] it, give [apiUri] and [app] to the page.
class FormLocalServer {
  final FestenaoProjectsServerApp _serverApp;
  final FirebaseContext _context;
  final Future<void> Function() _closeServer;
  final FormTestCatalog _forms;

  /// The url of the api (the http command function).
  final Uri apiUri;

  /// The app id the server serves.
  String get app => _serverApp.app;

  /// The project of the forms.
  String get projectId => formLocalProjectId;

  FormLocalServer._(
    this._serverApp,
    this._context,
    this._closeServer,
    this._forms,
    this.apiUri,
  );

  /// Starts the server on [port] (any free one when 0) with the forms of
  /// [formLocalForms].
  static Future<FormLocalServer> start({int port = 0}) async {
    var services = initFirebaseServicesLocalSembast(
      databaseFactory: newDatabaseFactoryMemory(),
      projectId: 'festenao-form-local',
      useHttpFunctions: true,
    );
    var context = await services.initServer();
    var serverApp = FestenaoProjectsServerApp(
      context: TkCmsServerAppContext(
        firebaseContext: context,
        flavorContext: FlavorContext.dev,
      ),
    );
    serverApp.moduleApiHandlers.add(
      FormServerHandler.forProjectsServerApp(serverApp),
    );
    serverApp.initFunctions();
    var ffServer = await context.functions.serve(port: port);
    // The forms of a project that does not exist are not found.
    await context.firestore
        .doc('app/${serverApp.app}/project/$formLocalProjectId')
        .set({'name': 'Local'});
    var forms = await FormTestCatalog.open(
      firestore: context.firestore,
      app: serverApp.app,
      projectId: formLocalProjectId,
    );
    var server = FormLocalServer._(
      serverApp,
      context,
      ffServer.close,
      forms,
      ffServer.uri.replace(path: serverApp.command),
    );
    for (var MapEntry(key: formId, value: form) in formLocalForms().entries) {
      await server.putForm(formId, form);
    }
    return server;
  }

  /// Writes [definition] as the form [formId] at version 1, replacing it.
  Future<void> putForm(String formId, CvFormDefinition definition) async {
    var now = SdbTimestamp.now();
    var form = SdbForm()
      ..fromMap(definition.toMap())
      ..version.v = 1
      ..created.v = now
      ..updated.v = now;
    await formStore.record(formId).put(_forms.catalog.db, form);
    await _forms.synchronize();
  }

  /// The definition of the form [formId], null when none.
  Future<CvFormDefinition?> getForm(String formId) async =>
      (await _forms.catalog.getForm(formId))?.toFormDefinition();

  /// Changes the form [formId] while it is answered: a required question
  /// added first, its version bumped. A page that read it before sees its
  /// answers refused, reads it again and asks to check them.
  Future<CvFormDefinition?> changeForm(String formId) async {
    var form = await _forms.catalog.updateForm(formId, (form) {
      var questions = form.questions.v ?? <CvFormQuestion>[];
      if (questions.any((q) => q.id.v == formLocalAddedQuestionId)) {
        return;
      }
      form.questions.v = [
        CvFormQuestion()
          ..id.v = formLocalAddedQuestionId
          ..type.v = formQuestionTypeText
          ..text.v = 'Votre nom de famille'
          ..required.v = true,
        ...questions,
      ];
    });
    await _forms.synchronize();
    return form?.toFormDefinition();
  }

  /// Sets the status of the form [formId] ([formStatusOpen],
  /// [formStatusClosed], [formStatusDraft]).
  Future<CvFormDefinition?> setStatus(String formId, String status) async {
    var form = await _forms.catalog.updateForm(formId, (form) {
      form.status.v = status;
    });
    await _forms.synchronize();
    return form?.toFormDefinition();
  }

  /// The entries of the form [formId], in the order they were stored.
  Future<List<FsFormEntry>> entries(String formId) async {
    var database = FormFirestoreDatabase(
      firestore: _context.firestore,
      app: app,
    );
    var entries = await database
        .entryCollection(
          FormRef(
            projectId: projectId,
            dataId: formDataIdDefault,
            formId: formId,
          ),
        )
        .get(_context.firestore);
    return [...entries]..sort((a, b) => a.created.v!.compareTo(b.created.v!));
  }

  /// Stops the server.
  Future<void> close() async {
    await _forms.close();
    await _closeServer();
  }
}
