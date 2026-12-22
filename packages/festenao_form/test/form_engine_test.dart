import 'package:festenao_form/festenao_form.dart';
import 'package:test/test.dart';

import 'form_test_forms.dart';

List<String?> _ids(Iterable<CvFormQuestion> questions) => [
  for (var question in questions) question.id.v,
];

void main() {
  setUpAll(initFormBuilders);

  group('conditions', () {
    test('a question shows when any of its conditions holds', () {
      var form = testForm([
        testQuestion(
          'a',
          formQuestionTypeChoiceMulti,
          choices: ['x', 'y', 'z'],
        ),
        testQuestion('b', formQuestionTypeBool),
        testQuestion(
          'c',
          formQuestionTypeText,
          conditions: [
            testCondition('a', choiceIds: ['x', 'y']),
            testCondition('b', boolValue: false),
          ],
        ),
        // Any answer of b.
        testQuestion(
          'd',
          formQuestionTypeText,
          conditions: [testCondition('b')],
        ),
      ]);
      List<String?> shown(List<CvFormAnswer> answers) =>
          _ids(formShownQuestions(form, formAnswersById(answers)));
      expect(shown([]), ['a', 'b']);
      expect(
        shown([
          choicesAnswer('a', ['z']),
        ]),
        ['a', 'b'],
      );
      expect(
        shown([
          choicesAnswer('a', ['z', 'y']),
        ]),
        ['a', 'b', 'c'],
      );
      expect(shown([boolAnswer('b', true)]), ['a', 'b', 'd']);
      expect(shown([boolAnswer('b', false)]), ['a', 'b', 'c', 'd']);
      // A single choice id in the condition, a single choice answered.
      var single = testForm([
        testQuestion('a', formQuestionTypeChoice, choices: ['x', 'y']),
        testQuestion(
          'b',
          formQuestionTypeText,
          conditions: [
            CvFormQuestionCondition()
              ..questionId.v = 'a'
              ..choiceId.v = 'y',
          ],
        ),
      ]);
      expect(
        _ids(
          formShownQuestions(single, formAnswersById([choiceAnswer('a', 'x')])),
        ),
        ['a'],
      );
      expect(
        _ids(
          formShownQuestions(single, formAnswersById([choiceAnswer('a', 'y')])),
        ),
        ['a', 'b'],
      );
    });

    test('chained: hiding a question hides those that depend on it', () {
      var form = carPoolForm();
      List<String?> shown(List<CvFormAnswer> answers) =>
          _ids(formShownQuestions(form, formAnswersById(answers)));
      expect(shown([]), ['transport', 'thanks', 'note']);
      var driver = [choiceAnswer('transport', 'car'), boolAnswer('pool', true)];
      expect(shown(driver), ['transport', 'pool', 'seats', 'thanks', 'note']);
      // The earlier answer changes: pool is hidden, and seats with it even
      // though the answer to pool is still there.
      expect(
        shown([choiceAnswer('transport', 'train'), boolAnswer('pool', true)]),
        ['transport', 'thanks', 'note'],
      );
    });

    test('a condition on a later or unknown question never holds', () {
      var form = testForm([
        testQuestion(
          'a',
          formQuestionTypeText,
          conditions: [testCondition('b', boolValue: true)],
        ),
        testQuestion('b', formQuestionTypeBool),
        testQuestion(
          'c',
          formQuestionTypeText,
          conditions: [testCondition('nope')],
        ),
      ]);
      expect(
        _ids(
          formShownQuestions(form, formAnswersById([boolAnswer('b', true)])),
        ),
        ['b'],
      );
    });
  });

  group('one answer', () {
    String? code(CvFormQuestion question, CvFormAnswer? answer) =>
        formValidateAnswer(
          question,
          formNormalizeAnswer(question, answer),
        )?.code;

    test('required, and nothing asked of an information', () {
      var optional = testQuestion('q', formQuestionTypeText);
      var required = testQuestion('q', formQuestionTypeText, required: true);
      expect(code(optional, null), isNull);
      expect(code(required, null), formAnswerErrorRequired);
      expect(code(required, textAnswer('q', '   ')), formAnswerErrorRequired);
      expect(code(required, textAnswer('q', ' ok ')), isNull);
      expect(
        formNormalizeAnswer(required, textAnswer('q', ' ok '))!.text.v,
        'ok',
      );
      var information = testQuestion(
        'i',
        formQuestionTypeInformation,
        required: true,
      );
      expect(code(information, null), isNull);
      expect(formNormalizeAnswer(information, textAnswer('i', 'x')), isNull);
    });

    test('text: length, email', () {
      var text = testQuestion('q', formQuestionTypeText);
      expect(code(text, textAnswer('q', 'a' * formTextMaxLength)), isNull);
      var tooLong = formValidateAnswer(
        text,
        textAnswer('q', 'a' * (formTextMaxLength + 1)),
      )!;
      expect(tooLong.code, formAnswerErrorTooLong);
      expect(tooLong.limit, formTextMaxLength);
      var email = testQuestion('q', formQuestionTypeText)
        ..textFormat.v = formTextFormatEmail;
      expect(code(email, textAnswer('q', 'someone@example.com')), isNull);
      expect(code(email, textAnswer('q', 'someone')), formAnswerErrorFormat);
      expect(
        code(email, textAnswer('q', 'a b@example.com')),
        formAnswerErrorFormat,
      );
    });

    test('int: bounds', () {
      var question = testQuestion('q', formQuestionTypeInt)
        ..intMin.v = 1
        ..intMax.v = 8;
      expect(code(question, intAnswer('q', 1)), isNull);
      expect(code(question, intAnswer('q', 8)), isNull);
      var low = formValidateAnswer(question, intAnswer('q', 0))!;
      expect([low.code, low.limit], [formAnswerErrorTooLow, 1]);
      var high = formValidateAnswer(question, intAnswer('q', 9))!;
      expect([high.code, high.limit], [formAnswerErrorTooHigh, 8]);
      // A text for an integer question: nothing of its type.
      expect(formNormalizeAnswer(question, textAnswer('q', '4')), isNull);
      expect(
        formValidateAnswer(question, textAnswer('q', '4'))!.code,
        formAnswerErrorType,
      );
    });

    test('int: never larger than what a sum can hold', () {
      expect(formIntMaxValue, 9007199254740991);
      var question = testQuestion('q', formQuestionTypeInt);
      expect(code(question, intAnswer('q', formIntMaxValue)), isNull);
      expect(code(question, intAnswer('q', -formIntMaxValue)), isNull);
      var high = formValidateAnswer(
        question,
        intAnswer('q', formIntMaxValue + 1),
      )!;
      expect(
        [high.code, high.limit],
        [formAnswerErrorTooHigh, formIntMaxValue],
      );
      var low = formValidateAnswer(
        question,
        intAnswer('q', -formIntMaxValue - 1),
      )!;
      expect([low.code, low.limit], [formAnswerErrorTooLow, -formIntMaxValue]);

      // The bound of the question that is within it stays the limit.
      question.intMin.v = 0;
      expect(
        formValidateAnswer(
          question,
          intAnswer('q', -formIntMaxValue - 1),
        )!.limit,
        0,
      );

      // The integer of an other choice too.
      var choice = testQuestion(
        'q',
        formQuestionTypeChoice,
        choices: ['a', 'other'],
        otherChoice: 'other',
      );
      choice.choice('other')!.otherType.v = formOtherTypeInt;
      expect(
        code(
          choice,
          CvFormAnswer()
            ..choiceId.v = 'other'
            ..intValue.v = formIntMaxValue + 1,
        ),
        formAnswerErrorTooHigh,
      );
    });

    test('bool: no is an answer', () {
      var question = testQuestion('q', formQuestionTypeBool, required: true);
      expect(code(question, boolAnswer('q', false)), isNull);
      expect(code(question, boolAnswer('q', true)), isNull);
      expect(code(question, null), formAnswerErrorRequired);
    });

    test('date: a real day, within its bounds', () {
      CvFormAnswer day(String value) => CvFormAnswer()
        ..id.v = 'q'
        ..date.v = value;
      var question = testQuestion('q', formQuestionTypeDate)
        ..dateMin.v = '2026-07-01'
        ..dateMax.v = '2026-07-31';
      expect(code(question, day('2026-07-01')), isNull);
      expect(code(question, day('2026-07-31')), isNull);
      expect(code(question, day('14/07/2026')), formAnswerErrorFormat);
      expect(code(question, day('2026-02-30')), formAnswerErrorFormat);
      var early = formValidateAnswer(question, day('2026-06-30'))!;
      expect(
        [early.code, early.dateLimit],
        [formAnswerErrorTooEarly, '2026-07-01'],
      );
      var late = formValidateAnswer(question, day('2026-08-01'))!;
      expect(
        [late.code, late.dateLimit],
        [formAnswerErrorTooLate, '2026-07-31'],
      );
      expect(formIsDay('2024-02-29'), isTrue);
      expect(formIsDay('2026-02-29'), isFalse);
    });

    test('choice: a known choice, the value of an other choice', () {
      var question = testQuestion(
        'q',
        formQuestionTypeChoice,
        choices: ['a', 'b', 'other'],
        otherChoice: 'other',
      );
      expect(code(question, choiceAnswer('q', 'a')), isNull);
      expect(code(question, choiceAnswer('q', 'zzz')), formAnswerErrorChoice);
      expect(
        code(question, choiceAnswer('q', 'other')),
        formAnswerErrorOtherRequired,
      );
      expect(code(question, choiceAnswer('q', 'other', other: 'vélo')), isNull);
      // The free text of an other choice is dropped with a plain choice.
      var plain = formNormalizeAnswer(
        question,
        choiceAnswer('q', 'a', other: 'ignored'),
      )!;
      expect(plain.toMap(), {'id': 'q', 'choiceId': 'a'});
      var other = formNormalizeAnswer(
        question,
        choiceAnswer('q', 'other', other: ' vélo '),
      )!;
      expect(other.toMap(), {'id': 'q', 'choiceId': 'other', 'text': 'vélo'});
      // An other choice whose value is an integer.
      question.choice('other')!.otherType.v = formOtherTypeInt;
      expect(
        code(question, choiceAnswer('q', 'other', other: 'vélo')),
        formAnswerErrorOtherRequired,
      );
      expect(
        code(
          question,
          CvFormAnswer()
            ..choiceId.v = 'other'
            ..intValue.v = 3,
        ),
        isNull,
      );
    });

    test('several choices: known, in the order of the question, once', () {
      var question = testQuestion(
        'q',
        formQuestionTypeChoiceMulti,
        required: true,
        choices: ['a', 'b', 'c'],
      );
      expect(code(question, choicesAnswer('q', [])), formAnswerErrorRequired);
      expect(code(question, choicesAnswer('q', ['c', 'a'])), isNull);
      expect(
        formNormalizeAnswer(
          question,
          choicesAnswer('q', ['c', 'a', 'c']),
        )!.choiceIds.v,
        ['a', 'c'],
      );
      expect(
        code(question, choicesAnswer('q', ['a', 'zzz'])),
        formAnswerErrorChoice,
      );
    });

    test('a type this version does not know is refused once answered', () {
      var question = testQuestion('q', 'signature');
      expect(code(question, null), isNull);
      expect(
        formValidateAnswer(question, textAnswer('q', 'x'))!.code,
        formAnswerErrorType,
      );
    });
  });

  group('the answers of a form', () {
    test('kept in order, normalized, the hidden and unknown ones dropped', () {
      var form = carPoolForm();
      var validation = formValidateAnswers(form, [
        textAnswer('note', ' à bientôt '),
        // Hidden: transport is not the car.
        boolAnswer('pool', true),
        intAnswer('seats', 3),
        choiceAnswer('transport', 'train'),
        textAnswer('nope', 'unknown question'),
        textAnswer('thanks', 'an information has no answer'),
      ]);
      expect(validation.isValid, isTrue);
      expect(
        [for (var answer in validation.answers) answer.toMap()],
        [
          {'id': 'transport', 'choiceId': 'train'},
          {'id': 'note', 'text': 'à bientôt'},
        ],
      );
    });

    test('errors by question, only on the questions that show', () {
      var form = carPoolForm();
      var empty = formValidateAnswers(form, []);
      expect(empty.isValid, isFalse);
      expect(empty.errors.keys, ['transport']);
      expect(empty.errors['transport']!.code, formAnswerErrorRequired);

      var driver = formValidateAnswers(form, [
        choiceAnswer('transport', 'car'),
        boolAnswer('pool', true),
        intAnswer('seats', 12),
      ]);
      expect(driver.errors.keys, ['seats']);
      expect(driver.errors['seats']!.code, formAnswerErrorTooHigh);
      // The refused answer is not kept.
      expect(
        [for (var answer in driver.answers) answer.id.v],
        ['transport', 'pool'],
      );

      // A value of another type is an error, even on an optional question.
      var wrong = formValidateAnswers(form, [
        choiceAnswer('transport', 'train'),
        intAnswer('note', 4),
      ]);
      expect(wrong.errors.keys, ['note']);
      expect(wrong.errors['note']!.code, formAnswerErrorType);
    });
  });

  group('the definition', () {
    List<String> codes(CvFormDefinition form) => [
      for (var issue in formDefinitionIssues(form)) issue.code,
    ];

    test('a sound form has no issue', () {
      expect(formDefinitionIssues(carPoolForm()), isEmpty);
      expect(formDefinitionIssues(CvFormDefinition()), isEmpty);
    });

    test('ids: missing, invalid, twice', () {
      expect(
        codes(
          testForm([
            CvFormQuestion()..type.v = formQuestionTypeText,
            testQuestion('with space', formQuestionTypeText),
            testQuestion('a', formQuestionTypeText),
            testQuestion('a', formQuestionTypeText),
          ]),
        ),
        [
          formIssueQuestionIdMissing,
          formIssueQuestionIdInvalid,
          formIssueQuestionIdDuplicate,
        ],
      );
      expect(formIsValidId('age'), isTrue);
      expect(formIsValidId('q_2-b'), isTrue);
      expect(formIsValidId('_a'), isFalse);
      expect(formIsValidId('a/b'), isFalse);
      expect(formIsValidId('a' * 41), isFalse);
    });

    test('types, choices, conditions, bounds', () {
      var issues = formDefinitionIssues(
        testForm([
          testQuestion('a', 'signature'),
          testQuestion('b', formQuestionTypeChoice),
          testQuestion('c', formQuestionTypeChoice, choices: ['x', 'x']),
          testQuestion(
            'd',
            formQuestionTypeText,
            conditions: [
              testCondition('c', choiceIds: ['x', 'zzz']),
              testCondition('e'),
            ],
          ),
          testQuestion('e', formQuestionTypeInt)
            ..intMin.v = 5
            ..intMax.v = 2,
          testQuestion('f', formQuestionTypeDate)..dateMin.v = 'soon',
        ]),
      );
      expect(
        [for (var issue in issues) '${issue.questionId} ${issue.code}'],
        [
          'a $formIssueTypeUnknown',
          'b $formIssueChoicesMissing',
          'c $formIssueChoiceIdDuplicate',
          'd $formIssueConditionChoice',
          'd $formIssueConditionQuestion',
          'e $formIssueRange',
          'f $formIssueRange',
        ],
      );
      expect(issues[3].choiceId, 'zzz');
      expect(issues[3].questionIndex, 3);
    });
  });
}
