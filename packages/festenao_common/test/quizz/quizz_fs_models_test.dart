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
          },
        ],
        'createdTimestamp': Timestamp(12, 0),
        'preDelayMs': 13,
        'answerDelayMs': 14,
        'pauseDelayMs': 15,
        'validationDelayMs': 16,
        'questionCount': 17,
        'questionWinningCount': 18,
        'tags': ['text_19'],
        'sessionId': 'text_20',
        'type': 'text_21',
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
