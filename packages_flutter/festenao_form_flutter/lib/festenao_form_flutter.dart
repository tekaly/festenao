/// The Flutter side of the festenao forms (tkform): the forms of a project
/// ([FormsScreen]), a form read ([FormScreen]) then edited
/// ([FormEditScreen], [FormQuestionEditScreen]), its answers
/// ([FormResultsView], their csv export, their Google sheet
/// [FormSheetView]), the reports of the forms of an app for its admins
/// ([FormReportsView]), and the player hosted in a Flutter app
/// ([FormPlayerWidget], [FormQuestionsWidget]). Built with
/// `package:material_ui/material_ui.dart`.
library;

import 'src/form_edit_screen.dart';
import 'src/form_player_widget.dart';
import 'src/form_question_edit_screen.dart';
import 'src/form_reports_view.dart';
import 'src/form_results_view.dart';
import 'src/form_screen.dart';
import 'src/forms_screen.dart';

export 'src/form_builder_logic.dart'
    show
        formBuilderCleanQuestion,
        formBuilderConditionSources,
        formBuilderCopyQuestion,
        formBuilderDuplicateQuestion,
        formBuilderFillChoiceIds,
        formBuilderIdTextLength,
        formBuilderIsoDay,
        formBuilderNewId,
        formBuilderParseInts,
        formBuilderParseWords;
export 'src/form_builder_strings.dart' show FormBuilderStrings;
export 'src/form_builder_views.dart'
    show
        FormBuilderContent,
        FormIssuesView,
        FormStatusChip,
        FormUnsavedGuard,
        formAnswerText,
        formBuilderConfirm,
        formBuilderContentWidth,
        formBuilderDateTimeText,
        formQuestionConditionsText,
        formQuestionDetail,
        formQuestionLabel,
        formQuestionTypeIcon;
export 'src/form_edit_screen.dart' show FormEditScreen, showFormEditor;
export 'src/form_player_widget.dart' show FormPlayerWidget, FormQuestionsWidget;
export 'src/form_question_edit_screen.dart' show FormQuestionEditScreen;
export 'src/form_reports_view.dart' show FormReportsView;
export 'src/form_results_export.dart'
    show formCsvBytes, formCsvCell, formResultsCsv, formResultsCsvFilename;
export 'src/form_results_view.dart' show FormResultsView;
export 'src/form_screen.dart' show FormScreen, showFormPreview;
export 'src/form_sheet_view.dart' show FormSheetView;
export 'src/forms_screen.dart' show FormsScreen;
