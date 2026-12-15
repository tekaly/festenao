import 'package:festenao_form/festenao_form.dart';
import 'package:funi_markdown/funi_markdown.dart';
import 'package:funi_ui/funi_ui_material.dart';

import 'form_player_strings.dart';

/// Sends the answers of a form; throws when they could not be sent.
typedef FormPlayerSend = Future<void> Function(List<CvFormAnswer> answers);

/// [day] as an answer holds it: `2026-07-14`.
String _isoDay(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// A text of a form written in markdown (its welcome, its description, its
/// thank you, an information): in the body style of the player, its links
/// opening in a new tab (only `http`, `https`, `mailto` and `tel` ones),
/// html shown as text.
class FormPlayerMarkdown extends StatelessWidget {
  /// The markdown text.
  final String data;

  /// The text [data].
  const FormPlayerMarkdown(this.data, {super.key});

  @override
  Widget build(BuildContext context) {
    var theme = Theme.of(context);
    return MarkdownBody(
      data: data,
      styleSheet: MarkdownStyleSheet.fromTheme(
        theme,
      ).copyWith(p: theme.textTheme.bodyLarge),
    );
  }
}

/// The player of a form, from its start screen to its thank you: one
/// question per screen or every question on one page, as the form says
/// ([CvFormDefinitionMixin.layout]). Written with funi widgets: the same in
/// a Flutter app and in an html page.
class FormPlayerView extends StatefulWidget {
  /// The answers and the position of the respondent; the view listens to
  /// it and never disposes it.
  final FormPlayerController controller;

  /// Sends the answers when the respondent presses send; a failure shows a
  /// message and lets them try again. Without it the send button does
  /// nothing but show the thank you (a preview).
  final FormPlayerSend? onSend;

  /// The texts of the player, those of the language of the form when null.
  final FormPlayerStrings? strings;

  /// Whether to skip the start screen (the name and the description of the
  /// form) and open on the questions.
  final bool skipStart;

  /// Called when the respondent leaves the start screen for the questions:
  /// a page that shows something else meanwhile (its about screen) opens
  /// the player again with [skipStart].
  final void Function()? onStart;

  /// The player of the form of [controller], sending with [onSend].
  const FormPlayerView({
    super.key,
    required this.controller,
    this.onSend,
    this.strings,
    this.skipStart = false,
    this.onStart,
  });

  @override
  State<FormPlayerView> createState() => _FormPlayerViewState();
}

enum _Phase { start, play, sent }

class _FormPlayerViewState extends State<FormPlayerView> {
  late var _phase = widget.skipStart ? _Phase.play : _Phase.start;
  var _sending = false;
  var _sendFailed = false;
  late final _listenable = _ControllerListenable(widget.controller);

  FormPlayerController get _controller => widget.controller;

  FormPlayerStrings get _strings =>
      widget.strings ??
      FormPlayerStrings.of(_controller.form.effectiveLanguage);

  @override
  void dispose() {
    _listenable.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) {
      return;
    }
    if (_controller.validate().isNotEmpty) {
      // One per screen: back on the first question to fix.
      if (_controller.form.effectiveLayout != formLayoutPage) {
        for (var question in _controller.shownQuestions) {
          if (_controller.errorOf(question) != null) {
            _controller.goTo(question.id.v!);
            break;
          }
        }
      }
      return;
    }
    setState(() {
      _sending = true;
      _sendFailed = false;
    });
    var failed = false;
    try {
      await widget.onSend?.call(_controller.entryAnswers);
    } catch (_) {
      failed = true;
    }
    if (mounted) {
      setState(() {
        _sending = false;
        _sendFailed = failed;
        if (!failed) {
          _phase = _Phase.sent;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    var form = _controller.form;
    var strings = _strings;
    var textTheme = Theme.of(context).textTheme;
    Widget title() => Text(form.name.v ?? '', style: textTheme.headlineSmall);
    switch (_phase) {
      case _Phase.start:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title(),
            for (var text in [form.welcome.v, form.description.v])
              if (text != null && text.isNotEmpty) ...[
                const SizedBox(height: 12),
                FormPlayerMarkdown(text),
              ],
            const SizedBox(height: 24),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                onPressed: () {
                  setState(() => _phase = _Phase.play);
                  widget.onStart?.call();
                },
                child: Text(strings.start),
              ),
            ),
          ],
        );
      case _Phase.sent:
        var thankYou = form.thankYou.v;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title(),
            const SizedBox(height: 12),
            if (thankYou == null || thankYou.isEmpty)
              Text(strings.thankYou, style: textTheme.bodyLarge)
            else
              FormPlayerMarkdown(thankYou),
          ],
        );
      case _Phase.play:
        return ListenableBuilder(
          listenable: _listenable,
          builder: (context, _) => form.effectiveLayout == formLayoutPage
              ? _page(context)
              : _screens(context),
        );
    }
  }

  /// The send button and what goes with it.
  List<Widget> _sendWidgets(BuildContext context) => [
    if (_sendFailed) ...[
      Text(
        _strings.sendError,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
      const SizedBox(height: 8),
    ],
    FilledButton(
      onPressed: _sending ? null : _send,
      child: Text(_sending ? _strings.sending : _strings.send),
    ),
  ];

  Widget _page(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var question in _controller.shownQuestions) ...[
        FormQuestionView(
          key: ValueKey('question_${question.id.v}'),
          controller: _controller,
          question: question,
          strings: _strings,
        ),
        const SizedBox(height: 24),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: _sendWidgets(context),
        ),
      ),
    ],
  );

  Widget _screens(BuildContext context) {
    var question = _controller.current;
    var strings = _strings;
    var count = _controller.shownQuestions.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          question == null
              ? '$count / $count'
              : '${_controller.index + 1} / $count',
          style: Theme.of(context).textTheme.labelMedium,
        ),
        const SizedBox(height: 12),
        if (question != null)
          FormQuestionView(
            key: ValueKey('question_${question.id.v}'),
            controller: _controller,
            question: question,
            strings: strings,
            autofocus: true,
            onSubmitted: () {
              _controller.next();
            },
          )
        else
          Text(strings.ready, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 24),
        if (question == null && _sendFailed) ...[
          Text(
            strings.sendError,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          const SizedBox(height: 8),
        ],
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            if (_controller.canGoBack)
              OutlinedButton(
                onPressed: _sending ? null : _controller.back,
                child: Text(strings.back),
              ),
            if (question != null)
              FilledButton(
                onPressed: _controller.next,
                child: Text(strings.next),
              )
            else
              FilledButton(
                onPressed: _sending ? null : _send,
                child: Text(_sending ? strings.sending : strings.send),
              ),
          ],
        ),
      ],
    );
  }
}

/// [FormPlayerController] as a funi [Listenable].
class _ControllerListenable extends ChangeNotifier {
  final FormPlayerController controller;

  _ControllerListenable(this.controller) {
    controller.addListener(notifyListeners);
  }

  @override
  void dispose() {
    controller.removeListener(notifyListeners);
    super.dispose();
  }
}

/// One question of a form and its answer: its title, text and hint, the
/// input of its type, its error once the respondent tried to pass it
/// ([FormPlayerController.shownErrorOf]). Rebuilt by its parent when the
/// controller changes; give it a key per question.
class FormQuestionView extends StatefulWidget {
  /// Where the answer is read and written.
  final FormPlayerController controller;

  /// The question drawn.
  final CvFormQuestion question;

  /// The texts of the player.
  final FormPlayerStrings strings;

  /// Called by Enter in a one-line field of the question (its text, its
  /// number, the value of an "other" choice), as Typeform: the next
  /// question. Null: Enter moves the focus to the next field (every
  /// question on one page).
  final VoidCallback? onSubmitted;

  /// Whether the field of the question takes the focus when shown (one
  /// question per screen: the respondent types at once).
  final bool autofocus;

  /// The view of [question], its answer in [controller].
  const FormQuestionView({
    super.key,
    required this.controller,
    required this.question,
    required this.strings,
    this.onSubmitted,
    this.autofocus = false,
  });

  @override
  State<FormQuestionView> createState() => _FormQuestionViewState();
}

class _FormQuestionViewState extends State<FormQuestionView> {
  /// The text or the integer typed (a text or an int question).
  late final TextEditingController _text;

  /// The free value of an "other" choice.
  late final TextEditingController _other;

  CvFormQuestion get _question => widget.question;
  String get _id => _question.id.v ?? '';
  CvFormAnswer? get _answer => widget.controller.answerOf(_id);

  @override
  void initState() {
    super.initState();
    var answer = _answer;
    var isChoice = _question.isChoice;
    _text = TextEditingController(
      text: isChoice
          ? ''
          : (answer?.text.v ?? answer?.intValue.v?.toString() ?? ''),
    );
    _other = TextEditingController(
      text: isChoice
          ? (answer?.text.v ?? answer?.intValue.v?.toString() ?? '')
          : '',
    );
  }

  @override
  void dispose() {
    _text.dispose();
    _other.dispose();
    super.dispose();
  }

  void _set(CvFormAnswer? answer) => widget.controller.setAnswer(_id, answer);

  /// The picked choices with the free value typed, as an answer.
  CvFormAnswer _choiceAnswer({String? choiceId, List<String>? choiceIds}) {
    var answer = CvFormAnswer()
      ..choiceId.setValue(choiceId)
      ..choiceIds.setValue(choiceIds);
    var other = _other.text.trim();
    if (other.isNotEmpty) {
      answer
        ..text.v = other
        ..intValue.setValue(int.tryParse(other));
    }
    return answer;
  }

  /// The "other" choice among [choiceIds], null when none is picked.
  CvFormQuestionChoice? _otherChoice(Iterable<String> choiceIds) {
    for (var choiceId in choiceIds) {
      var choice = _question.choice(choiceId);
      if (choice != null && choice.allowsOther) {
        return choice;
      }
    }
    return null;
  }

  Widget _otherField(CvFormQuestionChoice choice, void Function() onChanged) =>
      Padding(
        padding: const EdgeInsets.only(left: 16, top: 4),
        child: TextField(
          controller: _other,
          autofocus: widget.autofocus,
          keyboardType: choice.otherType.v == formOtherTypeInt
              ? TextInputType.number
              : TextInputType.text,
          textInputAction: TextInputAction.next,
          onEditingComplete: widget.onSubmitted,
          decoration: InputDecoration(
            labelText: widget.strings.other,
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => onChanged(),
        ),
      );

  List<Widget> _input(BuildContext context) {
    var question = _question;
    var answer = _answer;
    var choices = question.choices.v ?? const <CvFormQuestionChoice>[];
    switch (question.type.v) {
      case formQuestionTypeText:
        var multiline = question.textFormat.v == formTextFormatMultiline;
        return [
          TextField(
            controller: _text,
            autofocus: widget.autofocus,
            maxLines: multiline ? 4 : 1,
            keyboardType: question.textFormat.v == formTextFormatEmail
                ? TextInputType.emailAddress
                : (multiline ? TextInputType.multiline : TextInputType.text),
            // Enter in a multiline text: a new line.
            textInputAction: multiline ? null : TextInputAction.next,
            onEditingComplete: multiline ? null : widget.onSubmitted,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            onChanged: (value) => _set(CvFormAnswer()..text.v = value),
          ),
        ];
      case formQuestionTypeInt:
        var presets = question.intPresets.v ?? const <int>[];
        return [
          if (presets.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var preset in presets)
                  ChoiceChip(
                    label: Text('$preset'),
                    selected: answer?.intValue.v == preset,
                    onSelected: (_) {
                      _text.text = '$preset';
                      _set(CvFormAnswer()..intValue.v = preset);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          TextField(
            controller: _text,
            autofocus: widget.autofocus,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            onEditingComplete: widget.onSubmitted,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            onChanged: (value) {
              var number = int.tryParse(value.trim());
              // Not a number: kept as a text, refused by its type.
              _set(
                value.trim().isEmpty
                    ? null
                    : (CvFormAnswer()
                        ..intValue.setValue(number)
                        ..text.setValue(number == null ? value : null)),
              );
            },
          ),
        ];
      case formQuestionTypeBool:
        return [
          RadioGroup<bool>(
            groupValue: answer?.boolValue.v,
            onChanged: (value) => _set(
              value == null ? null : (CvFormAnswer()..boolValue.v = value),
            ),
            child: Column(
              children: [
                RadioListTile<bool>(
                  value: true,
                  title: Text(widget.strings.yes),
                ),
                RadioListTile<bool>(
                  value: false,
                  title: Text(widget.strings.no),
                ),
              ],
            ),
          ),
        ];
      case formQuestionTypeChoice:
        var choiceId = answer?.choiceId.v;
        var other = _otherChoice([?choiceId]);
        return [
          RadioGroup<String>(
            groupValue: choiceId,
            onChanged: (value) => _set(_choiceAnswer(choiceId: value)),
            child: Column(
              children: [
                for (var choice in choices)
                  RadioListTile<String>(
                    value: choice.id.v ?? '',
                    title: Text(choice.text.v ?? ''),
                  ),
              ],
            ),
          ),
          if (other != null)
            _otherField(other, () => _set(_choiceAnswer(choiceId: choiceId))),
        ];
      case formQuestionTypeChoiceMulti:
        var picked = answer?.choiceIds.v ?? const <String>[];
        var other = _otherChoice(picked);
        return [
          for (var choice in choices)
            CheckboxListTile(
              value: picked.contains(choice.id.v),
              title: Text(choice.text.v ?? ''),
              onChanged: (value) {
                var choiceIds = [
                  for (var id in picked)
                    if (id != choice.id.v) id,
                  if (value ?? false) choice.id.v ?? '',
                ];
                _set(
                  choiceIds.isEmpty
                      ? null
                      : _choiceAnswer(choiceIds: choiceIds),
                );
              },
            ),
          if (other != null)
            _otherField(other, () => _set(_choiceAnswer(choiceIds: picked))),
        ];
      case formQuestionTypeDate:
        var date = answer?.date.v;
        return [
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: () async {
                var first =
                    DateTime.tryParse(question.dateMin.v ?? '') ??
                    DateTime(1900);
                var last =
                    DateTime.tryParse(question.dateMax.v ?? '') ??
                    DateTime(2100, 12, 31);
                var initial = DateTime.tryParse(date ?? '');
                if (initial != null &&
                    (initial.isBefore(first) || initial.isAfter(last))) {
                  initial = null;
                }
                var day = await showDatePicker(
                  context: context,
                  initialDate: initial,
                  firstDate: first,
                  lastDate: last,
                );
                if (day != null) {
                  _set(CvFormAnswer()..date.v = _isoDay(day));
                }
              },
              child: Text(date ?? widget.strings.pickDate),
            ),
          ),
        ];
      default:
        // An information, or a type this version does not draw.
        return const [];
    }
  }

  @override
  Widget build(BuildContext context) {
    var question = _question;
    var theme = Theme.of(context);
    var title = question.title.v;
    var text = question.text.v;
    var hint = question.hint.v;
    var error = widget.controller.shownErrorOf(question);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null && title.isNotEmpty) ...[
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
        ],
        if (text != null && text.isNotEmpty)
          if (question.hasAnswer)
            Text(
              question.isRequired ? '$text *' : text,
              style: theme.textTheme.titleMedium,
            )
          else
            // An information: markdown.
            FormPlayerMarkdown(text),
        if (hint != null && hint.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(hint, style: theme.textTheme.bodySmall),
        ],
        if (question.hasAnswer) const SizedBox(height: 12),
        ..._input(context),
        if (error != null) ...[
          const SizedBox(height: 8),
          Text(
            widget.strings.error(error),
            style: TextStyle(color: theme.colorScheme.error),
          ),
        ],
      ],
    );
  }
}
