import 'package:festenao_form/festenao_form.dart';
import 'package:test/test.dart';

import 'form_test_forms.dart';

void main() {
  setUpAll(initFormBuilders);

  test('one question per screen: answered, skipped, back, the end', () {
    var player = FormPlayerController(form: carPoolForm());
    var changes = 0;
    void listener() => changes++;
    player.addListener(listener);

    expect(player.current!.id.v, 'transport');
    expect(player.index, 0);
    expect(player.progress, 0);
    expect(player.canGoBack, isFalse);
    expect(player.back(), isFalse);
    expect(player.isAtEnd, isFalse);
    // Required and untouched: no error shown before trying to pass it.
    expect(player.canGoNext, isFalse);
    expect(player.shownErrorOf(player.current!), isNull);
    expect(player.next(), isFalse);
    expect(changes, 1);
    expect(player.current!.id.v, 'transport');
    expect(player.shownErrorOf(player.current!)!.code, formAnswerErrorRequired);

    // The train: the car questions are skipped.
    player.setAnswer('transport', CvFormAnswer()..choiceId.v = 'train');
    expect(changes, 2);
    expect(player.answerOf('transport')!.id.v, 'transport');
    expect(player.shownErrorOf(player.current!), isNull);
    expect(
      [for (var question in player.shownQuestions) question.id.v],
      ['transport', 'thanks', 'note'],
    );
    expect(player.next(), isTrue);
    expect(player.current!.id.v, 'thanks');
    // An information: nothing to answer.
    expect(player.canGoNext, isTrue);

    // Back to the first question, now the car.
    expect(player.back(), isTrue);
    player.setAnswer('transport', choiceAnswer('transport', 'car'));
    expect(player.next(), isTrue);
    expect(player.current!.id.v, 'pool');
    player.setAnswer('pool', boolAnswer('pool', true));
    expect(player.next(), isTrue);
    expect(player.current!.id.v, 'seats');
    player.setAnswer('seats', intAnswer('seats', 12));
    expect(player.next(), isFalse);
    var error = player.shownErrorOf(player.current!)!;
    expect([error.code, error.limit], [formAnswerErrorTooHigh, 8]);
    // Letters typed for a number: refused, not taken as no answer.
    player.setAnswer('seats', textAnswer('seats', 'trois'));
    expect(player.next(), isFalse);
    expect(player.shownErrorOf(player.current!)!.code, formAnswerErrorType);
    player.setAnswer('seats', intAnswer('seats', 3));
    expect(player.next(), isTrue);
    expect(player.current!.id.v, 'thanks');
    expect(player.next(), isTrue);
    // Optional and unanswered.
    expect(player.current!.id.v, 'note');
    expect(player.progress, 4 / 5);
    expect(player.next(), isTrue);
    expect(player.isAtEnd, isTrue);
    expect(player.current, isNull);
    expect(player.progress, 1);
    expect(player.next(), isFalse);
    expect(
      [for (var answer in player.entryAnswers) answer.toMap()],
      [
        {'id': 'transport', 'choiceId': 'car'},
        {'id': 'pool', 'bool': true},
        {'id': 'seats', 'int': 3},
      ],
    );

    // From the end back to a question of the review, then no pooling: the
    // seats are remembered but not sent.
    expect(player.goTo('pool'), isTrue);
    expect(player.isAtEnd, isFalse);
    player.setAnswer('pool', boolAnswer('pool', false));
    expect(player.goTo('seats'), isFalse);
    expect(player.answerOf('seats')!.intValue.v, 3);
    expect(
      [for (var answer in player.entryAnswers) answer.id.v],
      ['transport', 'pool'],
    );
    expect(player.back(), isTrue);
    expect(player.current!.id.v, 'transport');

    var before = changes;
    player.removeListener(listener);
    player.setAnswer('note', textAnswer('note', 'merci'));
    expect(changes, before);
    player.dispose();
  });

  test('the current question hidden by an earlier answer: the next one', () {
    // A page shows every question: an earlier answer can change while the
    // respondent is further.
    var player = FormPlayerController(
      form: carPoolForm(),
      answers: [choiceAnswer('transport', 'car'), boolAnswer('pool', true)],
    );
    expect(player.goTo('seats'), isTrue);
    player.setAnswer('transport', choiceAnswer('transport', 'train'));
    expect(player.current!.id.v, 'thanks');
    expect(player.index, 1);
  });

  test('the answers given, the hidden and refused ones kept', () {
    var player = FormPlayerController(
      form: carPoolForm(),
      answers: [choiceAnswer('transport', 'car'), boolAnswer('pool', true)],
    );
    // Hidden by the next answer, refused (no free text for "other").
    player.setAnswer('transport', choiceAnswer('transport', 'other'));
    expect(
      [for (var answer in player.givenAnswers) answer.toMap()],
      [
        {'id': 'transport', 'choiceId': 'other'},
        {'id': 'pool', 'bool': true},
      ],
    );
    expect(player.entryAnswers, isEmpty);
    // A new controller takes them back.
    var again = FormPlayerController(
      form: carPoolForm(),
      answers: player.givenAnswers,
    );
    expect(again.answerOf('pool')!.boolValue.v, isTrue);
  });

  test('a page: every error at once, then what to send', () {
    var player = FormPlayerController(form: carPoolForm());
    expect(player.shownErrorOf(player.shownQuestions.first), isNull);
    var errors = player.validate();
    expect(errors.keys, ['transport']);
    expect(
      player.shownErrorOf(player.shownQuestions.first)!.code,
      formAnswerErrorRequired,
    );
    player.setAnswer('transport', choiceAnswer('transport', 'other'));
    expect(player.validate()['transport']!.code, formAnswerErrorOtherRequired);
    player.setAnswer(
      'transport',
      choiceAnswer('transport', 'other', other: 'à vélo'),
    );
    // Emptied: no answer.
    player.setAnswer('note', textAnswer('note', '  '));
    expect(player.answerOf('note'), isNull);
    expect(player.validate(), isEmpty);
    expect(
      [for (var answer in player.entryAnswers) answer.toMap()],
      [
        {'id': 'transport', 'choiceId': 'other', 'text': 'à vélo'},
      ],
    );
  });

  test('a form without questions is at its end', () {
    var player = FormPlayerController(form: CvFormDefinition());
    expect(player.isAtEnd, isTrue);
    expect(player.current, isNull);
    expect(player.progress, 1);
    expect(player.entryAnswers, isEmpty);
  });
}
