/// Renders the screens of the form builder as pngs, through the flutter
/// test pipeline (no display): the list, a form read (questions, settings,
/// answers, its Google sheet), the editor, the question editor, the
/// preview.
///
/// ```sh
/// flutter test tool/screenshot_test.dart \
///   --dart-define=FORM_SCREENSHOT_DIR=/some/folder
/// ```
///
/// `.local/<yyyy-MM-dd>-screenshots` of the package without the define;
/// `FORM_SCREENSHOT_ONLY=list,read` keeps some shots.
library;

import 'package:festenao_common/festenao_sdb.dart';
import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:festenao_form_flutter/festenao_form_flutter.dart';
import 'package:festenao_screenshot/festenao_screenshot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../test/src/form_builder_fixtures.dart';

const _dir = String.fromEnvironment('FORM_SCREENSHOT_DIR');
const _only = String.fromEnvironment('FORM_SCREENSHOT_ONLY');

/// A form with every kind of question, as a festival would ask them.
SdbForm _volunteerForm() => SdbForm()
  ..name.v = 'Inscription bénévoles'
  ..welcome.v = 'Merci de votre aide pour le festival !'
  ..status.v = formStatusOpen
  ..questions.v = [
    CvFormQuestion()
      ..id.v = 'intro'
      ..type.v = formQuestionTypeInformation
      ..text.v = 'Quelques questions pour organiser les équipes.',
    CvFormQuestion()
      ..id.v = 'name'
      ..type.v = formQuestionTypeText
      ..text.v = 'Votre nom'
      ..required.v = true,
    CvFormQuestion()
      ..id.v = 'email'
      ..type.v = formQuestionTypeText
      ..textFormat.v = formTextFormatEmail
      ..text.v = 'Votre email',
    CvFormQuestion()
      ..id.v = 'transport'
      ..type.v = formQuestionTypeChoice
      ..text.v = 'Comment venez-vous ?'
      ..required.v = true
      ..choices.v = [
        CvFormQuestionChoice()
          ..id.v = 'car'
          ..text.v = 'Voiture',
        CvFormQuestionChoice()
          ..id.v = 'bike'
          ..text.v = 'Vélo',
        CvFormQuestionChoice()
          ..id.v = 'other'
          ..text.v = 'Autre'
          ..otherType.v = formOtherTypeText,
      ],
    CvFormQuestion()
      ..id.v = 'seats'
      ..type.v = formQuestionTypeInt
      ..text.v = 'Places libres dans la voiture'
      ..intMin.v = 0
      ..intMax.v = 8
      ..intPresets.v = [1, 2, 3, 4]
      ..conditions.v = [
        CvFormQuestionCondition()
          ..questionId.v = 'transport'
          ..choiceIds.v = ['car'],
      ],
    CvFormQuestion()
      ..id.v = 'days'
      ..type.v = formQuestionTypeChoiceMulti
      ..text.v = 'Vos jours'
      ..choices.v = [
        CvFormQuestionChoice()
          ..id.v = 'fri'
          ..text.v = 'Vendredi',
        CvFormQuestionChoice()
          ..id.v = 'sat'
          ..text.v = 'Samedi',
        CvFormQuestionChoice()
          ..id.v = 'sun'
          ..text.v = 'Dimanche',
      ],
    CvFormQuestion()
      ..id.v = 'first'
      ..type.v = formQuestionTypeBool
      ..text.v = 'Première fois au festival ?',
    CvFormQuestion()
      ..id.v = 'arrival'
      ..type.v = formQuestionTypeDate
      ..text.v = "Jour d'arrivée"
      ..dateMin.v = '2027-07-01'
      ..dateMax.v = '2027-07-10',
  ];

void main() {
  initFormSdbBuilders();
  runScreenshots(
    'form builder',
    only: screenshotNames(_only),
    directory: screenshotDatedDirectory(path: _dir),
    (session) async {
      var tester = session.tester;
      var db = await sdbFactoryMemory.openDatabase(
        'screenshot_forms.db',
        options: formOpenDatabaseOptions,
      );
      var catalog = FormCatalogSdb(db: db);
      await catalog.addForm(formBuilderTestRidesForm());
      var formId = (await catalog.addForm(_volunteerForm())).id;
      await catalog.addForm(
        SdbForm()
          ..name.v = 'Sondage 2026'
          ..status.v = formStatusClosed,
      );
      // A server with the sheet export.
      var api = FormBuilderTestApiClient()..sheetAvailable = true;
      // French texts, as the festivals read them.
      Widget app(Widget home) => MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(colorSchemeSeed: Colors.teal),
        home: home,
      );

      await session.open(
        app(
          FormsScreen(
            catalog: catalog,
            onOpen: (context, id) => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (context) =>
                    FormScreen(catalog: catalog, formId: id, apiClient: api),
              ),
            ),
          ),
        ),
        size: screenshotPhoneSize,
      );
      await session.shot('list');

      await session.tap(find.byKey(ValueKey('form_row_$formId')));
      await session.shot('read_questions');
      await session.tapText('Paramètres');
      await session.shot('read_settings');
      await session.tapText('Réponses');
      await session.shot('read_answers');
      await session.tap(find.byKey(const ValueKey('form_sheet_link')));
      await session.shot('answers_sheet_link');
      await session.tester.enterText(
        find.byKey(const ValueKey('form_sheet_url')),
        'https://docs.google.com/spreadsheets/d/spreadsheet_0123456789/edit',
      );
      await session.tap(find.byKey(const ValueKey('form_sheet_save')));
      await session.shot('answers_sheet_linked');
      await session.tapText('Questions');

      await session.tap(find.byKey(const ValueKey('form_edit')));
      await session.shot('edit_questions');
      await session.tap(find.byKey(const ValueKey('form_question_row_4')));
      await session.shot('edit_question_int');
      await session.back();
      await session.tap(find.byKey(const ValueKey('form_question_row_3')));
      await session.shot('edit_question_choice');
      await session.back();
      await session.tap(find.byKey(const ValueKey('form_question_add')));
      await session.shot('edit_type_picker');
      await session.tap(find.byKey(const ValueKey('form_type_text')));
      await session.tap(find.byKey(const ValueKey('form_condition_add')));
      await session.shot('edit_question_new_condition');
      await session.back();
      await session.tapText('Abandonner');
      await session.tapText('Paramètres');
      await session.shot('edit_settings');
      await session.back();

      await session.tap(find.byKey(const ValueKey('form_preview')));
      await session.shot('preview_start');
      await session.tapText('Commencer');
      await session.tapText('Suivant');
      await session.shot('preview_question');

      await session.setSize(screenshotDesktopSize);
      await session.tap(find.byKey(const ValueKey('form_preview_close')));
      await session.shot('read_questions_desktop', prefix: 'desktop');
      await tester.pumpWidget(const SizedBox());
      await db.close();
    },
  );
}
