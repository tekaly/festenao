import 'package:festenao_common/festenao_firestore.dart';
import 'package:festenao_common/festenao_quizz.dart';
import 'package:test/test.dart';

// Restart each time
CvFillOptions get fillOptions => cvFirestoreFillOptions1;

void main() {
  initQuizzBuilders();
  group('quizz fs_models', () {
    test('FsQuestion', () {
      expect((FsQuestion()..fillModel(fillOptions)).toMap(), {
        'text': {'en': 'text_1', 'fr': 'text_2'},
        'answers': [
          {
            'id': 'text_3',
            'text': {'en': 'text_4', 'fr': 'text_5'},
          },
        ],
        'tags': ['text_6'],
        'explanation': {'en': 'text_7', 'fr': 'text_8'},
        'correctAnswerId': 'text_9',
        'lastPlayedTimestamp': Timestamp(10, 0),
        'disabled': false,
      });
    });
    test('FsQuestion explanation', () {
      var question = FsQuestion()
        ..ref = CvDocumentReference<FsQuestion>('questions/q1')
        ..text.v = (CvLocalizedText()..en.v = 'Question')
        ..correctAnswerId.v = 'a1';
      // None: no field, a stored question does not change.
      expect(question.toMap().keys, isNot(contains('explanation')));
      expect(question.toEncoded().explanation.v, isNull);
      expect(question.toEncoded().toMap().keys, isNot(contains('explanation')));
      // Copied in the quiz, plain.
      question.explanation.v = CvLocalizedText()..en.v = 'Because';
      expect(question.toEncoded().toMap()['explanation'], {'en': 'Because'});
    });
    test('FsSession', () {
      expect((newModel().cv<FsSession>()..fillModel(fillOptions)).toMap(), {
        'name': 'text_1',
        'activeQuizId': 'text_2',
      });
    });
    test('FsQuiz', () {
      expect((newModel().cv<FsQuiz>()..fillModel(fillOptions)).toMap(), {
        'uid': 'text_1',
        'questions': [
          {
            'id': 'text_2',
            'text': {'en': 'text_3', 'fr': 'text_4'},
            'answers': [
              {
                'id': 'text_5',
                'text': {'en': 'text_6', 'fr': 'text_7'},
              },
            ],
            'tags': ['text_8'],
            'explanation': {'en': 'text_9', 'fr': 'text_10'},
            'correctAnswerIdEnc': 'text_11',
            'type': 'text_12',
            'subtitle': {'en': 'text_13', 'fr': 'text_14'},
            'image': {
              'url': 'text_15',
              'width': 16,
              'height': 17,
              'credit': 'text_18',
            },
            'answerDelayMs': 19,
            'points': 20,
          },
        ],
        'createdTimestamp': Timestamp(21, 0),
        'preDelayMs': 22,
        'answerDelayMs': 23,
        'pauseDelayMs': 24,
        'validationDelayMs': 25,
        'questionCount': 26,
        'questionWinningCount': 27,
        'tags': ['text_28'],
        'sessionId': 'text_29',
        'type': 'text_30',
        'subtitle': {'en': 'text_31', 'fr': 'text_32'},
        'image': {
          'url': 'text_33',
          'width': 34,
          'height': 35,
          'credit': 'text_36',
        },
      });
      var quiz = FsQuiz()
        ..uid.v = '1'
        ..questions.v = [CvQuizEncodedQuestion()..correctAnswerId.v = '2']
        ..createdTimestamp.v = Timestamp(1, 2);
      expect(quiz.questions.v!.first.correctAnswerId.v, '2');
      var map = quiz.toMap();
      var encoded =
          ((map['questions'] as List).first as Map)['correctAnswerIdEnc']
              as String;
      expect(encoded, isNot('2'));
      expect(map, {
        'uid': '1',
        'questions': [
          {'correctAnswerIdEnc': encoded},
        ],
        'createdTimestamp': Timestamp(1, 2),
      });
      quiz = FsQuiz()..fromMap(map);
      expect(quiz.questions.v!.first.correctAnswerId.v, '2');
      expect(quiz.toMap(), map);

      // Another uid cannot decode
      quiz = FsQuiz()..fromMap({...map, 'uid': '3'});
      expect(quiz.questions.v!.first.correctAnswerId.v, isNull);

      var fsQuizConfig = FsQuizConfig()..preDelayMs.v = 1;
      var fsQuiz = FsQuiz();
      fsQuiz.preDelayMs.fromCvField(fsQuizConfig.preDelayMs);
      expect(fsQuiz.preDelayMs.v, 1);
      fsQuiz = FsQuiz()..copyConfigFrom(fsQuizConfig);
      expect(fsQuiz.preDelayMs.v, 1);
      expect(fsQuiz.answerDelayMs.v, isNull);
    });
    test('FsQuiz subtitles and images', () {
      var quiz = FsQuiz()
        ..uid.v = '1'
        ..subtitle.v = (CvLocalizedText()..en.v = 'Under the title')
        ..image.v = (CvQuizImage()..url.v = 'https://example.com/quiz.jpg')
        ..questions.v = [
          CvQuizEncodedQuestion()
            ..questionId.v = 'q1'
            ..correctAnswerId.v = 'A'
            ..subtitle.v = (CvLocalizedText()..en.v = 'Look closely')
            ..image.v = (CvQuizImage()
              ..url.v = 'https://example.com/q1.jpg'
              ..width.v = 1200
              ..height.v = 800
              ..credit.v = 'Jane Doe'),
          CvQuizEncodedQuestion()
            ..questionId.v = 'q2'
            ..correctAnswerId.v = 'B',
        ]
        ..createdTimestamp.v = Timestamp(1, 2);
      var map = quiz.toMap();
      expect(map['subtitle'], {'en': 'Under the title'});
      expect(map['image'], {'url': 'https://example.com/quiz.jpg'});
      var [first as Map, second as Map] = map['questions'] as List;
      expect(first['subtitle'], {'en': 'Look closely'});
      expect(first['image'], {
        'url': 'https://example.com/q1.jpg',
        'width': 1200,
        'height': 800,
        'credit': 'Jane Doe',
      });
      // Nothing more in a question without them.
      expect(second.keys, unorderedEquals(['id', 'correctAnswerIdEnc']));

      quiz = FsQuiz()..fromMap(map);
      expect(quiz.toMap(), map);
      expect(quiz.image.v!.url.v, 'https://example.com/quiz.jpg');
      expect(quiz.questions.v!.first.image.v!.credit.v, 'Jane Doe');
      expect(quiz.questions.v!.last.image.v, isNull);
    });
    test('FsQuiz several correct answers', () {
      var quiz = FsQuiz()
        ..uid.v = '1'
        ..questions.v = [
          CvQuizEncodedQuestion()
            ..questionId.v = 'several'
            ..type.v = quizQuestionTypeMultiple
            ..correctAnswerIds.v = ['A', 'C'],
          CvQuizEncodedQuestion()
            ..questionId.v = 'one'
            ..correctAnswerId.v = 'B',
          CvQuizEncodedQuestion()..questionId.v = 'none',
        ]
        ..createdTimestamp.v = Timestamp(1, 2);
      var map = quiz.toMap();
      var first = (map['questions'] as List).first as Map;
      // Encrypted together, nothing in clear.
      expect(first.keys, unorderedEquals(['id', 'type', 'correctAnswerIdEnc']));
      expect(first['correctAnswerIdEnc'], isNot(anyOf('A', 'A,C')));

      quiz = FsQuiz()..fromMap(map);
      expect(quiz.toMap(), map);
      var [several, one, none] = quiz.questions.v!;
      expect((several.isMultiple, one.isMultiple), (true, false));
      expect(several.correctAnswerIds.v, ['A', 'C']);
      expect(several.correctAnswerId.v, 'A');
      expect(several.allCorrectAnswerIds, {'A', 'C'});
      expect(one.correctAnswerIds.v, isNull);
      expect(one.allCorrectAnswerIds, {'B'});

      // Exactly the correct ones.
      expect(several.isCorrectAnswer(['C', 'A']), isTrue);
      expect(several.isCorrectAnswer(['A']), isFalse);
      expect(several.isCorrectAnswer(['A', 'B', 'C']), isFalse);
      expect(several.isCorrectAnswer([]), isFalse);
      expect(none.isCorrectAnswer([]), isFalse);
      expect(quiz.isQuestionCorrectAnswer('one', ['B']), isTrue);
      expect(quiz.isQuestionCorrectAnswer('other', ['B']), isFalse);
    });
    test('FsQuizPlayer', () {
      expect((FsQuizPlayer()..fillModel(fillOptions)).toMap(), {
        'username': 'text_1',
        'avatar': 'text_2',
        'score': 3,
        'elapsedMs': 4,
        'rank': 5,
        'timestamp': Timestamp(6, 0),
        'validity': 7,
        'localTimestamp': Timestamp(8, 0),
        'correctCount': 9,
      });
    });
    test('FsGdQuizPlayer', () {
      expect(
        (cvBuildModel<FsGdQuizPlayer>({})..fillModel(fillOptions)).toMap(),
        {
          'localDeviceId': 'text_1',
          'score': 2,
          'elapsedMs': 3,
          'quizId': 'text_4',
          'localTimestamp': Timestamp(5, 0),
          'won': 'text_6',
          'day': 'text_7',
          'timestamp': Timestamp(8, 0),
        },
      );
    });
    test('FsQuizConfig', () {
      expect((newModel().cv<FsQuizConfig>()..fillModel(fillOptions)).toMap(), {
        'preDelayMs': 1,
        'answerDelayMs': 2,
        'pauseDelayMs': 3,
        'validationDelayMs': 4,
        'questionCount': 5,
        'questionWinningCount': 6,
        'tags': ['text_7'],
      });
    });
    test('FsQuizStatus', () {
      expect((newModel().cv<FsQuizStatus>()..fillModel(fillOptions)).toMap(), {
        'controllerId': 'text_1',
        'startTimestamp': Timestamp(2, 0),
        'pausedStartTimestamp': Timestamp(3, 0),
        'status': 'text_4',
        'playersCount': 5,
        'doneTimestamp': Timestamp(6, 0),
      });
    });
    test('LocalCopy', () {
      var quiz = FsQuiz()
        ..uid.v = '1'
        ..questions.v = [CvQuizEncodedQuestion()..correctAnswerId.v = '2'];
      var encoded =
          ((quiz.toMap()['questions'] as List).first
                  as Map)['correctAnswerIdEnc']
              as String;
      var localCopy = PrefsQuizLocalCopy()
        ..uid.v = '1'
        ..questions.v = [CvQuizEncodedQuestion()..correctAnswerId.v = '2'];
      localCopy.toMap();
      expect(localCopy.questions.v!.first.toMap(), {
        'correctAnswerIdEnc': encoded,
      });
    });
    test('CvLocalizedText', () {
      var text = CvLocalizedText()
        ..fr.v = ' fr '
        ..en.v = '';
      expect(text.frText, 'fr');
      expect(text.enText, isNull);
      expect(text.defaultText, 'fr');
      expect(text.textForLanguageCode('en'), 'fr');
      expect(text.isValid(), isTrue);
    });
  });
}
