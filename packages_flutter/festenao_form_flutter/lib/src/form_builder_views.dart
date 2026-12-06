import 'package:festenao_form/festenao_form.dart';
import 'package:material_ui/material_ui.dart';

import 'form_builder_strings.dart';

/// The widest the content of a form screen gets.
const formBuilderContentWidth = 760.0;

/// The icon of the question [type].
IconData formQuestionTypeIcon(String? type) => switch (type) {
  formQuestionTypeText => Icons.short_text,
  formQuestionTypeInt => Icons.pin_outlined,
  formQuestionTypeBool => Icons.toggle_on_outlined,
  formQuestionTypeChoice => Icons.radio_button_checked,
  formQuestionTypeChoiceMulti => Icons.check_box_outlined,
  formQuestionTypeDate => Icons.event_outlined,
  formQuestionTypeInformation => Icons.info_outline,
  _ => Icons.help_outline,
};

/// [child] centered, [formBuilderContentWidth] wide at most.
class FormBuilderContent extends StatelessWidget {
  /// The content.
  final Widget child;

  /// Centers [child] in the screen.
  const FormBuilderContent({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: formBuilderContentWidth),
      child: child,
    ),
  );
}

/// The status of a form as a small label.
class FormStatusChip extends StatelessWidget {
  /// One of the `formStatus*` values, null for a draft.
  final String? status;

  /// The label of [status].
  const FormStatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    var strings = FormBuilderStrings.of(context);
    var scheme = Theme.of(context).colorScheme;
    var (background, foreground) = switch (status) {
      formStatusOpen => (scheme.primaryContainer, scheme.onPrimaryContainer),
      formStatusClosed => (scheme.errorContainer, scheme.onErrorContainer),
      _ => (scheme.surfaceContainerHighest, scheme.onSurfaceVariant),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        strings.statusName(status),
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: foreground),
      ),
    );
  }
}

/// The text naming [question] in a list: its text, its heading, its id.
String formQuestionLabel(CvFormQuestion question) {
  for (var text in [question.text.v, question.title.v, question.id.v]) {
    if (text != null && text.trim().isNotEmpty) {
      return text.trim();
    }
  }
  return '?';
}

/// What a question asks beyond its text, on one line: its choices, its
/// bounds, its format.
String formQuestionDetail(CvFormQuestion question, FormBuilderStrings strings) {
  switch (question.type.v) {
    case formQuestionTypeChoice || formQuestionTypeChoiceMulti:
      return [
        for (var choice in question.choices.v ?? const <CvFormQuestionChoice>[])
          '${choice.text.v ?? choice.id.v ?? ''}${choice.allowsOther ? '…' : ''}',
      ].join(' · ');
    case formQuestionTypeInt:
      var min = question.intMin.v;
      var max = question.intMax.v;
      return [
        if (min != null) '${strings.intMin} $min',
        if (max != null) '${strings.intMax} $max',
      ].join(' · ');
    case formQuestionTypeDate:
      var min = question.dateMin.v;
      var max = question.dateMax.v;
      return [
        if (min != null) '${strings.dateMin} $min',
        if (max != null) '${strings.dateMax} $max',
      ].join(' · ');
    case formQuestionTypeText:
      var format = question.textFormat.v;
      return format == null ? '' : strings.textFormatName(format);
    default:
      return '';
  }
}

/// When [question] shows, as a sentence (`Transport: Voiture, Vélo`), null
/// when it always does. [questions] are the questions of its form.
String? formQuestionConditionsText(
  CvFormQuestion question,
  List<CvFormQuestion> questions,
  FormBuilderStrings strings,
) {
  var conditions = question.conditions.v ?? const <CvFormQuestionCondition>[];
  if (conditions.isEmpty) {
    return null;
  }
  var parts = <String>[];
  for (var condition in conditions) {
    CvFormQuestion? source;
    for (var other in questions) {
      if (other.id.v == condition.questionId.v) {
        source = other;
        break;
      }
    }
    var label = source == null
        ? (condition.questionId.v ?? '?')
        : formQuestionLabel(source);
    var choiceIds = condition.allChoiceIds;
    var boolValue = condition.boolValue.v;
    if (choiceIds.isNotEmpty) {
      var texts = [
        for (var choiceId in choiceIds)
          source?.choice(choiceId)?.text.v ?? choiceId,
      ];
      parts.add('$label: ${texts.join(', ')}');
    } else if (boolValue != null) {
      parts.add('$label: ${boolValue ? strings.yes : strings.no}');
    } else {
      parts.add('$label ${strings.anyAnswer}');
    }
  }
  return '${strings.showIf} ${parts.join(' / ')}';
}

/// What is wrong in the questions of a form, one line per issue with the
/// number of its question; nothing when [issues] is empty.
class FormIssuesView extends StatelessWidget {
  /// The issues (`formDefinitionIssues`).
  final List<FormDefinitionIssue> issues;

  /// The list of [issues].
  const FormIssuesView({super.key, required this.issues});

  @override
  Widget build(BuildContext context) {
    if (issues.isEmpty) {
      return const SizedBox.shrink();
    }
    var strings = FormBuilderStrings.of(context);
    var scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var issue in issues)
            Text(
              '${issue.questionIndex + 1}. '
              '${strings.issue(issue.code, choiceId: issue.choiceId)}',
              style: TextStyle(color: scheme.onErrorContainer),
            ),
        ],
      ),
    );
  }
}

/// Asks to confirm with [text]; true when confirmed with the button
/// [action].
Future<bool> formBuilderConfirm(
  BuildContext context, {
  required String text,
  required String action,
}) async {
  var strings = FormBuilderStrings.of(context);
  var result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(text),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Leaves an edit screen: asks first when [hasChanges] says there are
/// unsaved ones. Wrap the screen in it.
class FormUnsavedGuard extends StatelessWidget {
  /// Whether the screen holds changes not saved, read when leaving.
  final bool Function() hasChanges;

  /// The screen.
  final Widget child;

  /// Guards [child].
  const FormUnsavedGuard({
    super.key,
    required this.hasChanges,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => PopScope(
    // Always intercepted: the fields do not rebuild this widget.
    canPop: false,
    onPopInvokedWithResult: (didPop, Object? result) async {
      if (didPop) {
        return;
      }
      var navigator = Navigator.of(context);
      if (hasChanges()) {
        var strings = FormBuilderStrings.of(context);
        var leave = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(strings.unsavedTitle),
            content: Text(strings.unsavedText),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(strings.stay),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(strings.discard),
              ),
            ],
          ),
        );
        if (leave != true) {
          return;
        }
      }
      navigator.pop(result);
    },
    child: child,
  );
}

/// The date and time [iso] (ISO 8601) in the words of the app, in local
/// time; null when [iso] is null or not a date.
String? formBuilderDateTimeText(BuildContext context, String? iso) {
  var date = DateTime.tryParse(iso ?? '')?.toLocal();
  if (date == null) {
    return null;
  }
  var localizations = MaterialLocalizations.of(context);
  var time = localizations.formatTimeOfDay(
    TimeOfDay.fromDateTime(date),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  return '${localizations.formatMediumDate(date)} $time';
}

/// [answer] in words: the text of its choices rather than their ids, yes
/// or no, the free value of an "other" choice after it. [question] is the
/// question it answers, null when the form no longer has it (the ids of
/// the choices then show).
String formAnswerText(
  CvFormQuestion? question,
  CvFormAnswer answer,
  FormBuilderStrings strings,
) {
  var parts = <String>[];
  var choiceIds = [?answer.choiceId.v, ...?answer.choiceIds.v];
  if (choiceIds.isNotEmpty) {
    parts.add(
      [
        for (var choiceId in choiceIds)
          question?.choice(choiceId)?.text.v ?? choiceId,
      ].join(', '),
    );
  }
  var boolValue = answer.boolValue.v;
  if (boolValue != null) {
    parts.add(boolValue ? strings.yes : strings.no);
  }
  var intValue = answer.intValue.v;
  var text = answer.text.v;
  if (intValue != null) {
    parts.add('$intValue');
  } else if (text != null && text.isNotEmpty) {
    parts.add(text);
  }
  var date = answer.date.v;
  if (date != null) {
    parts.add(date);
  }
  return parts.join(' — ');
}
