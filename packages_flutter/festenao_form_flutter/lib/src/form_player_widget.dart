import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_funi/festenao_form_funi.dart';
import 'package:funi_ui_flutter/funi_ui_flutter.dart';
import 'package:material_ui/material_ui.dart';

/// The player of a form in a Flutter app, from its start screen to its
/// thank you: the funi player (`FormPlayerView`, the one of the html page)
/// hosted with the theme of the app. The app is built with
/// `package:material_ui/material_ui.dart`.
class FormPlayerWidget extends StatelessWidget {
  /// The answers and the position of the respondent; never disposed here.
  final FormPlayerController controller;

  /// Sends the answers when the respondent presses send (a failure shows a
  /// message and lets them try again). Without it the send button shows
  /// the thank you and sends nothing: a preview.
  final FormPlayerSend? onSend;

  /// Whether to open on the questions, without the start screen.
  final bool skipStart;

  /// The player of the form of [controller].
  const FormPlayerWidget({
    super.key,
    required this.controller,
    this.onSend,
    this.skipStart = false,
  });

  @override
  Widget build(BuildContext context) => FuniWidget(
    FormPlayerView(
      controller: controller,
      onSend: onSend,
      skipStart: skipStart,
    ),
  );
}

/// The questions of a form that show for the answers so far, one under the
/// other, without start screen nor send button: the free questions of a
/// screen that has its own (a registration). Read the answers from
/// [controller] (`validate()` before sending, then `entryAnswers`).
class FormQuestionsWidget extends StatefulWidget {
  /// The answers; never disposed here.
  final FormPlayerController controller;

  /// The space between two questions.
  final double spacing;

  /// The questions of the form of [controller].
  const FormQuestionsWidget({
    super.key,
    required this.controller,
    this.spacing = 24,
  });

  @override
  State<FormQuestionsWidget> createState() => _FormQuestionsWidgetState();
}

class _FormQuestionsWidgetState extends State<FormQuestionsWidget> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(FormQuestionsWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onChanged);
      widget.controller.addListener(_onChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    var controller = widget.controller;
    var strings = FormPlayerStrings.of(controller.form.effectiveLanguage);
    var questions = controller.shownQuestions;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var (index, question) in questions.indexed)
          Padding(
            // The state of a question (what is being typed) follows its id.
            key: ValueKey('form_question_${question.id.v}'),
            padding: EdgeInsets.only(
              bottom: index == questions.length - 1 ? 0 : widget.spacing,
            ),
            child: FuniWidget(
              FormQuestionView(
                controller: controller,
                question: question,
                strings: strings,
              ),
            ),
          ),
      ],
    );
  }
}
