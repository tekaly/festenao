import 'form_engine.dart';
import 'form_model.dart';

/// The state of someone answering a form, whatever draws it (Flutter, a
/// web page): the answers so far, the questions that show for them, where
/// the respondent is, what is wrong. Without any ui dependency:
/// [addListener] has the shape of a `Listenable`, to wrap in the one of the
/// ui library.
///
/// One question per screen ([formLayoutScreens]): draw [current], call
/// [setAnswer], then [next] and [back]; the end is reached when [isAtEnd].
/// One page ([formLayoutPage]): draw [shownQuestions], call [setAnswer],
/// then [validate] before sending. In both, [entryAnswers] is what to send.
class FormPlayerController {
  /// The form answered.
  final CvFormDefinitionMixin form;

  final _answers = <String, CvFormAnswer>{};
  final _listeners = <void Function()>[];
  late List<CvFormQuestion> _shown;

  /// The id of the question the respondent is on, null at the end.
  String? _currentId;
  var _atEnd = false;
  var _showErrors = <String>{};

  /// A player of [form], starting on its first question with [answers]
  /// already given (a draft restored, an entry edited), none by default.
  FormPlayerController({required this.form, Iterable<CvFormAnswer>? answers}) {
    if (answers != null) {
      _answers.addAll(formAnswersById(answers));
    }
    _shown = formShownQuestions(form, _answers);
    if (_shown.isEmpty) {
      _atEnd = true;
    } else {
      _currentId = _shown.first.id.v;
    }
  }

  /// Calls [listener] after each change (an answer, a move). Adding it
  /// twice calls it twice.
  void addListener(void Function() listener) => _listeners.add(listener);

  /// Stops calling [listener] (its first registration when added twice).
  void removeListener(void Function() listener) => _listeners.remove(listener);

  /// Forgets the listeners; the controller is no longer used.
  void dispose() => _listeners.clear();

  void _notify() {
    for (var listener in List.of(_listeners)) {
      listener();
    }
  }

  /// The questions that show for the answers so far, in order (the
  /// informations included).
  List<CvFormQuestion> get shownQuestions => List.unmodifiable(_shown);

  /// The position of [current] in [shownQuestions]; their count at the end.
  int get index {
    if (_atEnd) {
      return _shown.length;
    }
    var index = _shown.indexWhere((question) => question.id.v == _currentId);
    return index < 0 ? 0 : index;
  }

  /// The question the respondent is on, null at the end.
  CvFormQuestion? get current =>
      _atEnd || _shown.isEmpty ? null : _shown[index];

  /// Whether every question was passed: time to review and send.
  bool get isAtEnd => _atEnd;

  /// Whether [back] can move (not on the first question).
  bool get canGoBack => index > 0;

  /// How far the respondent is, from 0 (first question) to 1 (the end).
  double get progress => _shown.isEmpty ? 1 : index / _shown.length;

  /// The answer given to the question [questionId], null when none; kept
  /// while its question is hidden by a condition, and back when it shows
  /// again.
  CvFormAnswer? answerOf(String? questionId) => _answers[questionId];

  /// Every answer given so far, as given: those of the hidden questions and
  /// the refused ones included (what a draft keeps, to give back to a new
  /// controller), in the order they were first given. [entryAnswers] are
  /// the ones to send.
  List<CvFormAnswer> get givenAnswers => _answers.values.toList();

  /// Sets the answer of the question [questionId] ([answer] null or empty
  /// removes it), then works out again the questions that show. Listeners
  /// are called.
  void setAnswer(String questionId, CvFormAnswer? answer) {
    if (formAnswerIsEmpty(answer)) {
      _answers.remove(questionId);
    } else {
      _answers[questionId] = answer!..id.v = questionId;
    }
    _refreshShown();
    _notify();
  }

  void _refreshShown() {
    _shown = formShownQuestions(form, _answers);
    if (_atEnd || _shown.any((question) => question.id.v == _currentId)) {
      return;
    }
    // The current question no longer shows: the next one that does, in the
    // order of the form.
    var questions = form.questionList;
    var from = questions.indexWhere((question) => question.id.v == _currentId);
    for (var i = from + 1; i < questions.length; i++) {
      if (_shown.contains(questions[i])) {
        _currentId = questions[i].id.v;
        return;
      }
    }
    _atEnd = true;
    _currentId = null;
  }

  /// Why the answer of [question] is refused as it stands, null when it is
  /// fine (or [question] has no answer to give). Something given that is
  /// not of the type of the question (letters for an integer) is refused
  /// ([formAnswerErrorType]), not taken as no answer.
  FormAnswerError? errorOf(CvFormQuestion question) =>
      formGivenAnswerError(question, _answers[question.id.v]);

  /// The error of [question] to show now: [errorOf] once the respondent
  /// tried to pass it ([next] refused, [validate]), null before, so that an
  /// untouched required question is not red at first sight.
  FormAnswerError? shownErrorOf(CvFormQuestion question) =>
      _showErrors.contains(question.id.v) ? errorOf(question) : null;

  /// Whether [next] would move: the current answer is accepted (or the
  /// question optional and unanswered, or an information).
  bool get canGoNext {
    var question = current;
    return question != null && errorOf(question) == null;
  }

  /// Moves to the next question that shows, to the end after the last one.
  /// Returns false without moving when the current answer is refused (its
  /// error then shows, [shownErrorOf]) or at the end. Listeners are called.
  bool next() {
    var question = current;
    if (question == null) {
      return false;
    }
    var id = question.id.v;
    if (errorOf(question) != null) {
      if (id != null) {
        _showErrors.add(id);
      }
      _notify();
      return false;
    }
    _showErrors.remove(id);
    var position = index;
    if (position + 1 >= _shown.length) {
      _atEnd = true;
      _currentId = null;
    } else {
      _currentId = _shown[position + 1].id.v;
    }
    _notify();
    return true;
  }

  /// Moves to the previous question that shows (from the end: to the last
  /// one). Returns false on the first question. Listeners are called.
  bool back() {
    var position = index;
    if (position <= 0 || _shown.isEmpty) {
      return false;
    }
    _atEnd = false;
    _currentId = _shown[position - 1].id.v;
    _notify();
    return true;
  }

  /// Goes to the question [questionId] when it shows (a tap on a line of
  /// the review, the first error of a page). Returns false otherwise.
  /// Listeners are called.
  bool goTo(String questionId) {
    if (!_shown.any((question) => question.id.v == questionId)) {
      return false;
    }
    _atEnd = false;
    _currentId = questionId;
    _notify();
    return true;
  }

  /// Checks every question that shows and makes their errors show
  /// ([shownErrorOf]): what a page does before sending. Returns the errors
  /// by question id, empty when the answers can be sent. Listeners are
  /// called.
  Map<String, FormAnswerError> validate() {
    var validation = formValidateAnswers(form, _answers.values);
    _showErrors = {
      for (var question in _shown)
        if (question.id.v != null) question.id.v!,
    };
    _notify();
    return validation.errors;
  }

  /// The answers to send: normalized, in the order of the form, those of
  /// the hidden questions left out. Check [validate] (or reach [isAtEnd])
  /// first: refused answers are left out too.
  List<CvFormAnswer> get entryAnswers =>
      formValidateAnswers(form, _answers.values).answers;
}
