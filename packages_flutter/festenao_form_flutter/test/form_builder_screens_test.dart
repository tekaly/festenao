import 'dart:convert';

import 'package:festenao_common/festenao_sdb.dart';
import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:festenao_form_flutter/festenao_form_flutter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'src/form_builder_fixtures.dart';

/// Gives the memory database real time, then pumps, until [finder] finds
/// something.
Future<void> _pumpUntil(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 10));
  }
  expect(finder, findsWidgets);
}

/// Lets the screens and the database settle a few rounds.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<FormCatalogSdb> _openCatalog(WidgetTester tester, String name) async {
  late FormCatalogSdb catalog;
  await tester.runAsync(() async {
    var db = await sdbFactoryMemory.openDatabase(
      name,
      options: formOpenDatabaseOptions,
    );
    catalog = FormCatalogSdb(db: db);
  });
  return catalog;
}

Future<void> _closeCatalog(WidgetTester tester, FormCatalogSdb catalog) async {
  // The screens unsubscribe first.
  await tester.pumpWidget(const SizedBox());
  await tester.runAsync(catalog.db.close);
}

Widget _app(Widget home) => MaterialApp(home: home);

void main() {
  setUpAll(initFormSdbBuilders);

  testWidgets('create a form: its name, a question, saved at version 1', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var catalog = await _openCatalog(tester, 'create.db');
    var opened = <String>[];
    await tester.pumpWidget(
      _app(
        FormsScreen(
          catalog: catalog,
          onOpen: (context, formId) => opened.add(formId),
        ),
      ),
    );
    await _pumpUntil(tester, find.text(const FormBuilderStrings('en').noForm));

    // A new form opens on its settings: its name first.
    await tester.tap(find.byKey(const ValueKey('form_create')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('form_save')));
    await tester.pumpAndSettle();
    expect(find.text('Give it a name.'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('form_name')), ' Rides ');

    // A choice question, its id read from its text.
    await tester.tap(find.text('Questions'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('form_question_add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('form_type_choice')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('form_question_ok')));
    await tester.pumpAndSettle();
    // Refused: no text, no choice.
    expect(find.text('Write the question.'), findsOneWidget);
    expect(find.text('Add at least one choice with a text.'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('form_question_text')),
      'How do you come?',
    );
    for (var (index, text) in ['Car', 'Bike'].indexed) {
      await tester.tap(find.byKey(const ValueKey('form_choice_add')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(ValueKey('form_choice_text_$index')),
        text,
      );
    }
    await tester.tap(find.byKey(const ValueKey('form_choice_other_1')));
    await tester.tap(find.byKey(const ValueKey('form_question_required')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('form_question_ok')));
    await tester.pumpAndSettle();
    expect(find.text('How do you come? *'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('form_save')));
    await _pumpUntil(tester, find.byKey(const ValueKey('form_create')));
    await _settle(tester);
    expect(opened, hasLength(1));

    late List<SdbForm> forms;
    await tester.runAsync(() async => forms = await catalog.getForms());
    expect(forms.single.id, opened.single);
    expect(forms.single.toFormDefinition().toMap(), {
      'name': 'Rides',
      'questions': [
        {
          'id': 'how_do_you_come',
          'type': 'choice',
          'text': 'How do you come?',
          'required': true,
          'choices': [
            {'id': 'car', 'text': 'Car'},
            {'id': 'bike', 'text': 'Bike', 'otherType': 'text'},
          ],
        },
      ],
      'version': 1,
    });
    // The list follows the database.
    expect(find.text('Rides'), findsOneWidget);
    expect(find.text('Draft'), findsOneWidget);
    await _closeCatalog(tester, catalog);
  });

  testWidgets('routed by the app: create, edit, saved', (tester) async {
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var catalog = await _openCatalog(tester, 'routed.db');
    late String formId;
    await tester.runAsync(
      () async =>
          formId = (await catalog.addForm(SdbForm()..name.v = 'Rides')).id,
    );
    var calls = <String>[];
    await tester.pumpWidget(
      _app(
        FormsScreen(
          catalog: catalog,
          onOpen: (context, id) => calls.add('open $id'),
          onCreate: (context) => calls.add('create'),
          onEdit: (context, id) => calls.add('edit $id'),
        ),
      ),
    );
    await _pumpUntil(tester, find.text('Rides'));
    await tester.tap(find.byKey(const ValueKey('form_create')));
    await tester.tap(find.byKey(ValueKey('form_row_edit_$formId')));
    await tester.pumpAndSettle();
    // Nothing pushed: the app routes.
    expect(find.byKey(const ValueKey('form_save')), findsNothing);
    expect(calls, ['create', 'edit $formId']);

    calls.clear();
    await tester.pumpWidget(
      _app(
        FormScreen(
          catalog: catalog,
          formId: formId,
          onEdit: (context, tab) => calls.add('edit tab $tab'),
        ),
      ),
    );
    await _pumpUntil(tester, find.byKey(const ValueKey('form_edit')));
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('form_edit')));
    await tester.pumpAndSettle();
    expect(calls, ['edit tab 1']);

    calls.clear();
    await tester.pumpWidget(
      _app(
        FormEditScreen(
          catalog: catalog,
          formId: formId,
          onSaved: (context, id) => calls.add('saved $id'),
        ),
      ),
    );
    await _pumpUntil(tester, find.byKey(const ValueKey('form_save')));
    await tester.tap(find.byKey(const ValueKey('form_save')));
    await _settle(tester);
    expect(calls, ['saved $formId']);
    // Still there: the app leaves it.
    expect(find.byKey(const ValueKey('form_save')), findsOneWidget);
    await _closeCatalog(tester, catalog);
  });

  testWidgets('read first: open it, then edit a question, a new version', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var catalog = await _openCatalog(tester, 'read.db');
    late String formId;
    await tester.runAsync(() async {
      formId = (await catalog.addForm(
        formBuilderTestRidesForm()
          ..questions.v!.add(
            CvFormQuestion()
              ..id.v = 'broken'
              ..type.v = formQuestionTypeChoice,
          ),
      )).id;
    });
    await tester.pumpWidget(_app(FormScreen(catalog: catalog, formId: formId)));
    await _pumpUntil(tester, find.text('1. How do you come? *'));
    // What each question asks, when it shows.
    expect(find.text('Car · Bike'), findsOneWidget);
    expect(find.text('Show if How do you come?: Car'), findsOneWidget);
    // A question without choice: the form cannot be opened.
    expect(find.text('3. The question has no choice.'), findsWidgets);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('form_open')))
          .onPressed,
      isNull,
    );

    // Fixed elsewhere (another device): the screen follows.
    await tester.runAsync(
      () =>
          catalog.updateForm(formId, (form) => form.questions.v!.removeLast()),
    );
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('form_open')));
    await _pumpUntil(tester, find.text('Open'));
    late SdbForm? stored;
    await tester.runAsync(() async => stored = await catalog.getForm(formId));
    expect(stored!.status.v, formStatusOpen);
    expect(stored!.version.v, 3);

    // Edit, on the questions: the id of an existing question is locked.
    await tester.tap(find.text('Questions'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('form_edit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('form_question_row_1')));
    await tester.pumpAndSettle();
    expect(find.text(const FormBuilderStrings('en').locked), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('form_question_text')),
      'Free seats in your car',
    );
    await tester.tap(find.byKey(const ValueKey('form_question_ok')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('form_save')));
    await _pumpUntil(tester, find.text('2. Free seats in your car'));
    await tester.runAsync(() async => stored = await catalog.getForm(formId));
    expect(stored!.version.v, 4);
    expect(stored!.question('seats')!.text.v, 'Free seats in your car');
    await _closeCatalog(tester, catalog);
  });

  testWidgets('its link: a note until open, copied, its QR code', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    var catalog = await _openCatalog(tester, 'link.db');
    late String formId;
    await tester.runAsync(() async {
      formId = (await catalog.addForm(formBuilderTestRidesForm())).id;
    });
    var link = Uri.parse('https://forms.test/f/p1/$formId');
    await tester.pumpWidget(
      _app(FormScreen(catalog: catalog, formId: formId, publicUri: link)),
    );
    await _pumpUntil(tester, find.text('Settings'));
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    var strings = const FormBuilderStrings('en');
    expect(find.text(link.toString()), findsOneWidget);
    // A draft: the link answers once open.
    expect(find.text(strings.formLinkNotOpen), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('form_open')));
    await _pumpUntil(tester, find.byKey(const ValueKey('form_close')));
    expect(find.text(strings.formLinkNotOpen), findsNothing);

    await tester.tap(find.byKey(const ValueKey('form_link_copy')));
    await tester.pump();
    expect(copied, link.toString());
    expect(find.text(strings.formLinkCopied), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('form_link_qr')));
    await tester.pumpAndSettle();
    expect(find.byType(QrImageView), findsOneWidget);
    await tester.tap(find.text(strings.close));
    await tester.pumpAndSettle();
    expect(find.byType(QrImageView), findsNothing);

    // Without page: no link.
    await tester.pumpWidget(_app(FormScreen(catalog: catalog, formId: formId)));
    await _pumpUntil(tester, find.text('Settings'));
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('form_link')), findsNothing);
    await _closeCatalog(tester, catalog);
  });

  testWidgets('leaving the editor with changes asks first', (tester) async {
    var catalog = await _openCatalog(tester, 'leave.db');
    late String formId;
    await tester.runAsync(
      () async =>
          formId = (await catalog.addForm(formBuilderTestRidesForm())).id,
    );
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showFormEditor(
              context,
              catalog: catalog,
              formId: formId,
              initialTab: 1,
            ),
            child: const Text('edit'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('edit'));
    await _pumpUntil(tester, find.byKey(const ValueKey('form_name')));
    // Nothing changed: leaves at once.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('edit'), findsOneWidget);

    await tester.tap(find.text('edit'));
    await _pumpUntil(tester, find.byKey(const ValueKey('form_name')));
    await tester.enterText(find.byKey(const ValueKey('form_name')), 'Other');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Leave without saving?'), findsOneWidget);
    await tester.tap(find.text('Stay'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('form_name')), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('edit'), findsOneWidget);
    late SdbForm? stored;
    await tester.runAsync(() async => stored = await catalog.getForm(formId));
    expect(stored!.name.v, 'Rides');
    await _closeCatalog(tester, catalog);
  });

  testWidgets('a condition on an earlier choice', (tester) async {
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var form = formBuilderTestRidesForm();
    CvFormQuestion? result;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await Navigator.push<CvFormQuestion>(
                context,
                MaterialPageRoute(
                  builder: (context) => FormQuestionEditScreen(
                    question: CvFormQuestion()
                      ..type.v = formQuestionTypeText
                      ..text.v = 'Which bike?',
                    sources: formBuilderConditionSources(form.questionList, 2),
                    takenIds: const {'transport', 'seats'},
                    isNew: true,
                  ),
                ),
              );
            },
            child: const Text('add'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('add'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('form_condition_add')));
    await tester.pumpAndSettle();
    // On the last question with an answer by default: the integer.
    expect(find.text('has an answer'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('form_condition_question_0')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('How do you come?').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('form_condition_0_bike')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('form_question_ok')));
    await tester.pumpAndSettle();
    expect(result!.toMap(), {
      'id': 'which_bike',
      'type': 'text',
      'text': 'Which bike?',
      'conditions': [
        {
          'questionId': 'transport',
          'choiceIds': ['bike'],
        },
      ],
    });
  });

  testWidgets('a broken condition: said, not repaired, refused', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var strings = const FormBuilderStrings('en');
    var sources = [
      ...formBuilderTestRidesForm().questionList,
      CvFormQuestion()
        ..id.v = 'ok'
        ..type.v = formQuestionTypeBool
        ..text.v = 'Sure?',
    ];
    CvFormQuestionCondition condition(String questionId, String? choiceId) =>
        CvFormQuestionCondition()
          ..questionId.v = questionId
          ..choiceIds.setValue(choiceId == null ? null : [choiceId]);

    /// Opens the editor of a question with [conditions]; what it gave.
    Future<List<CvFormQuestion?>> open(
      List<CvFormQuestionCondition> conditions,
    ) async {
      var results = <CvFormQuestion?>[];
      await tester.pumpWidget(
        _app(
          Builder(
            key: UniqueKey(),
            builder: (context) => TextButton(
              onPressed: () async => results.add(
                await Navigator.push<CvFormQuestion>(
                  context,
                  MaterialPageRoute(
                    builder: (context) => FormQuestionEditScreen(
                      question: CvFormQuestion()
                        ..id.v = 'plate'
                        ..type.v = formQuestionTypeText
                        ..text.v = 'Plate'
                        ..conditions.v = conditions,
                      sources: sources,
                    ),
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return results;
    }

    Future<void> ok() async {
      await tester.tap(find.byKey(const ValueKey('form_question_ok')));
      await tester.pumpAndSettle();
    }

    // Its choice was deleted: said at once, OK refused, then another choice
    // picked.
    var results = await open([condition('transport', 'boat')]);
    expect(find.text(strings.issue(formIssueConditionChoice)), findsOneWidget);
    expect(find.text(strings.anyAnswer), findsNothing);
    await ok();
    expect(results, isEmpty);
    expect(find.text(strings.issue(formIssueConditionChoice)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('form_condition_0_car')));
    await tester.pumpAndSettle();
    expect(find.text(strings.issue(formIssueConditionChoice)), findsNothing);
    await ok();
    expect(results.single!.conditions.v!.single.toMap(), {
      'questionId': 'transport',
      'choiceIds': ['car'],
    });

    // Its question was deleted: removed by the organizer only.
    results = await open([
      condition('gone', 'car'),
      condition('transport', 'bike'),
    ]);
    await ok();
    expect(results, isEmpty);
    expect(
      find.text(strings.issue(formIssueConditionQuestion)),
      findsOneWidget,
    );
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();
    await ok();
    expect(results.single!.conditions.v!.single.toMap(), {
      'questionId': 'transport',
      'choiceIds': ['bike'],
    });

    // Its question became a yes or no.
    results = await open([condition('ok', 'car')]);
    await ok();
    expect(results, isEmpty);
    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();
    await ok();
    expect(results.single!.conditions.v!.single.toMap(), {
      'questionId': 'ok',
      'bool': true,
    });

    // One of its choices deleted: the other still holds as before.
    results = await open([
      condition('transport', 'boat')..choiceIds.v = ['boat', 'car'],
    ]);
    expect(find.text(strings.issue(formIssueConditionChoice)), findsNothing);
    await ok();
    expect(results.single!.conditions.v!.single.choiceIds.v, ['car']);
  });

  testWidgets('the player in a Flutter app: the questions that show', (
    tester,
  ) async {
    var controller = FormPlayerController(form: formBuilderTestRidesForm());
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: SingleChildScrollView(
            child: FormQuestionsWidget(controller: controller),
          ),
        ),
      ),
    );
    expect(find.text('How do you come? *'), findsOneWidget);
    expect(find.text('Free seats'), findsNothing);
    await tester.tap(find.text('Car'));
    await tester.pumpAndSettle();
    expect(controller.answerOf('transport')!.choiceId.v, 'car');
    expect(find.text('Free seats'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '9');
    await tester.pump();
    expect(controller.validate().keys, ['seats']);
    await tester.pump();
    expect(find.text('At most 8.'), findsOneWidget);
    await tester.tap(find.text('Bike'));
    await tester.pumpAndSettle();
    expect(find.text('Free seats'), findsNothing);
    expect(controller.validate(), isEmpty);
    expect(
      [for (var answer in controller.entryAnswers) answer.toMap()],
      [
        {'id': 'transport', 'choiceId': 'bike'},
      ],
    );
  });

  testWidgets('the preview plays the form, nothing sent', (tester) async {
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                showFormPreview(context, formBuilderTestRidesForm()),
            child: const Text('preview'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('preview'));
    await tester.pumpAndSettle();
    expect(find.text('A preview: nothing is sent.'), findsOneWidget);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bike'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Thank you, your answers are saved.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('form_preview_close')));
    await tester.pumpAndSettle();
    expect(find.text('preview'), findsOneWidget);
  });

  testWidgets('the answers: the summary, each answer, a delete', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var api = FormBuilderTestApiClient();
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: FormResultsView(
            apiClient: api,
            formId: 'f1',
            form: formBuilderTestRidesForm(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2 answers'), findsOneWidget);
    expect(find.text('1 · 50 %'), findsNWidgets(2));
    expect(
      find.text('Average 3.0 · Minimum 3 · Maximum 3 · Total 3'),
      findsOneWidget,
    );
    // The test entry is hidden until asked.
    expect(find.textContaining('Test'), findsNothing);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.textContaining('Test'), findsOneWidget);

    // The cards, the last first: the test one, then e2.
    expect(find.byType(ExpansionTile), findsNWidgets(3));
    await tester.tap(find.byType(ExpansionTile).at(1));
    await tester.pumpAndSettle();
    // Its answers, in words, under the text of their question.
    expect(find.text('Free seats'), findsNWidgets(2));
    expect(find.text('3'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(api.deleted, ['e2']);
  });
  testWidgets('a delete: the row its sheet keeps', (tester) async {
    tester.view.physicalSize = const Size(1000, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var strings = const FormBuilderStrings('en');
    var api = FormBuilderTestApiClient()..sheetAvailable = true;

    /// The text of the dialog deleting the answer at [index].
    Future<String> deleteText({
      required bool? auto,
      required int index,
      bool showTests = false,
    }) async {
      api.sheet = auto == null
          ? null
          : (CvFormSheet()
              ..spreadsheetId.v = 'spreadsheet_0123456789'
              ..tab.v = 'Rides'
              ..auto.setValue(auto ? true : null));
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: FormResultsView(
              key: UniqueKey(),
              apiClient: api,
              formId: 'f1',
              form: formBuilderTestRidesForm(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (showTests) {
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byType(ExpansionTile).at(index));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      var text = tester
          .widget<Text>(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.textContaining(strings.deleteEntryConfirm),
            ),
          )
          .data!;
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      return text;
    }

    // Written on demand: it says so, but for a test answer.
    expect(
      await deleteText(auto: false, index: 0),
      '${strings.deleteEntryConfirm}\n\n'
      'Its row stays in the linked spreadsheet until you press '
      '"Write again".',
    );
    expect(
      await deleteText(auto: false, index: 0, showTests: true),
      strings.deleteEntryConfirm,
    );
    // The server removes it, or there is no sheet.
    expect(await deleteText(auto: true, index: 0), strings.deleteEntryConfirm);
    expect(await deleteText(auto: null, index: 0), strings.deleteEntryConfirm);
    expect(
      const FormBuilderStrings('fr').deleteEntrySheet,
      'Sa ligne reste dans la feuille liée tant que vous ne touchez pas '
      '« Synchroniser ».',
    );
  });

  testWidgets('a form deleted: its spreadsheet unlinked first', (tester) async {
    var catalog = await _openCatalog(tester, 'delete.db');
    try {
      for (var offline in [false, true]) {
        late String formId;
        await tester.runAsync(
          () async =>
              formId = (await catalog.addForm(formBuilderTestRidesForm())).id,
        );
        Future<SdbForm?> getForm() async => (await tester.runAsync(
          () async => (form: await catalog.getForm(formId)),
        ))!.form;
        var api = FormBuilderTestApiClient();
        bool? thereWhenUnlinked;
        api.onSetSheet = () async {
          thereWhenUnlinked = (await catalog.getForm(formId)) != null;
          if (offline) {
            throw StateError('offline');
          }
        };
        var deleted = 0;
        await tester.pumpWidget(
          _app(
            FormScreen(
              key: UniqueKey(),
              catalog: catalog,
              formId: formId,
              apiClient: api,
              onDeleted: () => deleted++,
            ),
          ),
        );
        await _pumpUntil(tester, find.byKey(const ValueKey('form_menu')));
        await tester.tap(find.byKey(const ValueKey('form_menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
        await _settle(tester);
        expect(api.sheetCalls, ['set null null false']);
        expect(thereWhenUnlinked, isTrue);
        // Deleted even when the server is out of reach.
        expect(await getForm(), isNull, reason: 'offline $offline');
        expect(deleted, 1);
      }
    } finally {
      await _closeCatalog(tester, catalog);
    }
  });

  testWidgets('many answers: read page by page as it scrolls, to the last', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var api = FormBuilderTestApiClient()..manyEntries = 450;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: FormResultsView(
            apiClient: api,
            formId: 'f1',
            form: formBuilderTestRidesForm(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('450 answers'), findsOneWidget);
    expect(find.byKey(const ValueKey('form_entry_e450')), findsOneWidget);
    // Only the first page asked so far.
    expect(api.entryListBefores, [null]);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('form_entry_e1')),
      2000,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 100,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('form_entry_e1')), findsOneWidget);
    // Each next page after the last answer of the previous one.
    expect(api.entryListBefores, hasLength(5));
    // e351, the last of the first 100.
    expect(api.entryListBefores[1], '2026-12-06T15:51:00.000Z');
  });
  testWidgets('the reports: to handle first, marked, handled too, opened', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var api = FormBuilderTestReportApiClient(5);
    var opened = <String>[];
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: FormReportsView(
            apiClient: api,
            onOpenForm: (report) => opened.add(report.formId.v!),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // The handled ones (r4, r2) hidden.
    expect(find.byKey(const ValueKey('form_report_r5')), findsOneWidget);
    expect(find.byKey(const ValueKey('form_report_r3')), findsOneWidget);
    expect(find.byKey(const ValueKey('form_report_r4')), findsNothing);
    expect(find.text('Asks for a card number'), findsOneWidget);
    expect(find.text('Scam or phishing (password, payment…)'), findsOneWidget);
    expect(find.text('To handle'), findsNWidgets(3));

    var r5 = find.byKey(const ValueKey('form_report_r5'));
    await tester.tap(
      find.descendant(of: r5, matching: find.text('Open the form')),
    );
    expect(opened, ['f5']);
    await tester.tap(
      find.descendant(of: r5, matching: find.text('Mark handled')),
    );
    await tester.pumpAndSettle();
    expect(api.marks, ['r5 true']);
    // Kept in place until the next refresh, handled.
    expect(
      find.descendant(of: r5, matching: find.text('Handled')),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(of: r5, matching: find.text('To handle again')),
    );
    await tester.pumpAndSettle();
    expect(api.marks, ['r5 true', 'r5 false']);

    await tester.tap(find.byKey(const ValueKey('form_reports_handled')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('form_report_r4')), findsOneWidget);
    expect(find.text('Handled'), findsNWidgets(2));
  });
  testWidgets('many reports: read page by page, to the last', (tester) async {
    tester.view.physicalSize = const Size(1000, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var api = FormBuilderTestReportApiClient(601);
    await tester.pumpWidget(
      _app(Scaffold(body: FormReportsView(apiClient: api))),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('form_report_r1')),
      2000,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 100,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('form_report_r1')), findsOneWidget);
    expect(find.text('No report to handle.'), findsNothing);
  });
  testWidgets('no report to handle', (tester) async {
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: FormReportsView(apiClient: FormBuilderTestReportApiClient(0)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No report to handle.'), findsOneWidget);
  });
  testWidgets('the answers as csv: the tests left out', (tester) async {
    tester.view.physicalSize = const Size(1000, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var saved = <String, Uint8List>{};
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: FormResultsView(
            apiClient: FormBuilderTestApiClient(),
            formId: 'f1',
            form: formBuilderTestRidesForm(),
            saveFile: (filename, bytes) async => saved[filename] = bytes,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // No sheet export on this server.
    expect(find.text('Google Sheets'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('form_results_csv')));
    await tester.pumpAndSettle();
    var filename = saved.keys.single;
    expect(filename, matches(RegExp(r'^rides_\d{4}-\d{2}-\d{2}\.csv$')));
    var lines = utf8.decode(saved[filename]!.sublist(3)).split('\r\n');
    expect(lines.first, 'Date,How do you come?,Free seats');
    expect(lines.skip(1).map((line) => line.split(',').skip(1).join(',')), [
      'Bike,',
      'Car,3',
    ]);
    expect(find.text('Exported: $filename'), findsOneWidget);
  });

  testWidgets('a Google sheet: linked, written again, unlinked', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var api = FormBuilderTestApiClient()..sheetAvailable = true;
    var opened = <Uri>[];
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: FormResultsView(
            apiClient: api,
            formId: 'f1',
            form: formBuilderTestRidesForm(),
            openUri: opened.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Google Sheets'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('form_sheet_link')));
    await tester.pumpAndSettle();
    // The steps, the address to share with.
    expect(find.text('forms@server.test'), findsOneWidget);
    expect(find.textContaining('"Answers" when empty'), findsOneWidget);

    // Not a link of a spreadsheet.
    await tester.enterText(
      find.byKey(const ValueKey('form_sheet_url')),
      'https://example.com',
    );
    await tester.tap(find.byKey(const ValueKey('form_sheet_save')));
    await tester.pumpAndSettle();
    expect(find.text('Not the link of a Google spreadsheet.'), findsOneWidget);
    expect(api.sheetCalls, isEmpty);

    // Not shared with the server: said, the dialog stays.
    await tester.enterText(
      find.byKey(const ValueKey('form_sheet_url')),
      'https://docs.google.com/spreadsheets/d/not_shared_spreadsheet/edit',
    );
    await tester.tap(find.byKey(const ValueKey('form_sheet_save')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'The spreadsheet is not shared with forms@server.test as an editor.',
      ),
      findsOneWidget,
    );

    const id = 'spreadsheet_0123456789';
    await tester.enterText(
      find.byKey(const ValueKey('form_sheet_url')),
      'https://docs.google.com/spreadsheets/d/$id/edit#gid=0',
    );
    await tester.enterText(
      find.byKey(const ValueKey('form_sheet_tab')),
      'Rides',
    );
    await tester.tap(find.byKey(const ValueKey('form_sheet_save')));
    await tester.pumpAndSettle();
    expect(api.sheetCalls.last, 'set $id Rides true');
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Rides sheet, tab "Rides"'), findsOneWidget);
    expect(find.text('Each new answer is added.'), findsOneWidget);
    expect(find.textContaining('2 answers'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('form_sheet_open')));
    expect(
      opened.single.toString(),
      'https://docs.google.com/spreadsheets/d/$id/edit',
    );

    await tester.tap(find.byKey(const ValueKey('form_sheet_sync')));
    await tester.pumpAndSettle();
    expect(api.sheetCalls.last, 'sync');

    // The settings: the link and the tab as they are, auto turned off.
    await tester.tap(find.byKey(const ValueKey('form_sheet_settings')));
    await tester.pumpAndSettle();
    expect(find.text('Rides'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('form_sheet_auto')));
    await tester.tap(find.byKey(const ValueKey('form_sheet_save')));
    await tester.pumpAndSettle();
    expect(api.sheetCalls.last, 'set $id Rides false');
    expect(find.text('Written when you sync.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('form_sheet_unlink')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Unlink'));
    await tester.pumpAndSettle();
    expect(api.sheetCalls.last, 'set null null false');
    expect(find.byKey(const ValueKey('form_sheet_link')), findsOneWidget);
  });
}
