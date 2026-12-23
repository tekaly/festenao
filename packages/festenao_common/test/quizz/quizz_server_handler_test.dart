import 'package:festenao_common/festenao_api.dart';
import 'package:festenao_common/festenao_firestore.dart';
import 'package:festenao_common/festenao_quizz.dart';
import 'package:festenao_common/firebase/firebase_memory.dart';
import 'package:festenao_common/test/quizz_test_fixtures.dart';
import 'package:test/test.dart';

/// The send result command, called on the handler directly (the api round
/// trip is in quizz_server_memory_test.dart).
Future<void> main() async {
  var firebaseContext = await festenaoInitFirebaseMemory();
  var firestore = firebaseContext.firestore;
  var database = QuizzFirestoreDatabase(
    firestore: firestore,
    rootDocument: festenaoProjectQuizzRootDocument(
      app: 'test',
      projectId: 'p1',
    ),
  );
  var handler = QuizzServerHandler(
    options: QuizzServerHandlerOptions(
      firestore: firestore,
      rootDocumentResolver: festenaoQuizzRootDocumentResolver(app: 'test'),
    ),
  );
  Future<String> send(ApiQuizzSendResultQuery query) async {
    var request = ApiRequest(command: apiCommandQuizzSendResult)
      ..setQuery(query);
    var result = await handler.onSendResultCommand(request);
    return result.playerId.v!;
  }

  /// A one question answer (q1, correct).
  List<CvQuizPlayerAnswer> correctAnswers({int elapsedMs = 100}) => [
    CvQuizPlayerAnswer()
      ..questionId.v = 'q1'
      ..answerId.v = 'A'
      ..elapsedMs.v = elapsedMs,
  ];

  ApiQuizzSendResultQuery tvQuery(String quizId) => ApiQuizzSendResultQuery()
    ..projectId.v = 'p1'
    ..quizId.v = quizId
    ..username.v = 'u1'
    ..localTimestamp.v = Timestamp.now().toIso8601String()
    ..answers.v = correctAnswers();

  ApiQuizzSendResultQuery gdQuery(String quizId, String sessionId) =>
      ApiQuizzSendResultQuery()
        ..projectId.v = 'p1'
        ..quizType.v = quizTypeGd
        ..quizId.v = quizId
        ..sessionId.v = sessionId
        ..localDeviceId.v = 'd1'
        ..localTimestamp.v = Timestamp.now().toIso8601String()
        ..answers.v = correctAnswers();

  Matcher throwsInvalidArgument() => throwsA(
    isA<ApiException>()
        .having((e) => e.error?.code.v, 'code', 'invalid-argument')
        .having((e) => e.error?.noRetry.v, 'noRetry', isTrue),
  );

  setUpAll(() async {
    await database.fsQuestion('q1').set(firestore, newQuizzTestQuestion1());
    await database.createTvQuiz(now: DateTime.now(), quizId: 'tv1');
    await database.createGdQuiz(
      now: DateTime.now(),
      tags: [quizzTestTag],
      quizId: 'gd1',
      sessionId: 'sessionA',
    );
    // An existing player document, that a quizId with a / would name.
    await database
        .fsQuizPlayer('tv1', 'victim')
        .set(firestore, FsQuizPlayer()..username.v = 'v');
    // Session B has goodies, always won.
    await firestore.cvSet(
      database.fsSessionGoodiesConfig('sessionB').cv()
        ..copyFrom(newQuizzTestGoodiesConfig()),
    );
  });

  group('ids', () {
    test('quizId with a /', () async {
      await expectLater(
        send(tvQuery('tv1/players/victim')),
        throwsInvalidArgument(),
      );
    }, timeout: const Timeout(Duration(seconds: 30)));
    test('projectId with a /', () async {
      await expectLater(
        send(tvQuery('tv1')..projectId.v = 'p1/data/quizz/quizzes/tv1'),
        throwsInvalidArgument(),
      );
    }, timeout: const Timeout(Duration(seconds: 30)));
    test('dataId with a /', () async {
      await expectLater(
        send(tvQuery('tv1')..dataId.v = 'quizz/x/y'),
        throwsInvalidArgument(),
      );
    }, timeout: const Timeout(Duration(seconds: 30)));
    test('sessionId with a /', () async {
      await expectLater(
        send(gdQuery('gd1', 'sessionA/players/x/y')),
        throwsInvalidArgument(),
      );
    }, timeout: const Timeout(Duration(seconds: 30)));
  });

  group('gd', () {
    test('the session of the quiz, not the client one', () async {
      await expectLater(
        send(gdQuery('gd1', 'sessionB')),
        throwsInvalidArgument(),
      );
      expect(
        await database.fsGdQuizPlayerCollection('sessionB').count(firestore),
        0,
      );
    }, timeout: const Timeout(Duration(seconds: 30)));
    test('a tv quiz sent as gd', () async {
      await expectLater(
        send(gdQuery('tv1', 'sessionB')),
        throwsInvalidArgument(),
      );
    }, timeout: const Timeout(Duration(seconds: 30)));
    test('a gd quiz sent as tv', () async {
      await expectLater(send(tvQuery('gd1')), throwsInvalidArgument());
    }, timeout: const Timeout(Duration(seconds: 30)));
    test('the quiz session', () async {
      var playerId = await send(gdQuery('gd1', 'sessionA'));
      var player = await database
          .fsGdQuizPlayer('sessionA', playerId)
          .get(firestore);
      expect(player.score.v, 1);
    }, timeout: const Timeout(Duration(seconds: 30)));
  });

  test('several correct answers: exactly those', () async {
    await database
        .fsQuiz('several')
        .set(
          firestore,
          FsQuiz()
            ..uid.v = 'u'
            ..type.v = quizTypeTv
            ..questions.v = [
              CvQuizEncodedQuestion()
                ..questionId.v = 'q1'
                ..type.v = quizQuestionTypeMultiple
                ..correctAnswerIds.v = ['A', 'C'],
              CvQuizEncodedQuestion()
                ..questionId.v = 'q2'
                ..correctAnswerId.v = 'B',
            ],
        );
    Future<int?> score(String username, List<String> answerIds) async {
      var playerId = await send(
        tvQuery('several')
          ..username.v = username
          ..answers.v = [
            CvQuizPlayerAnswer()
              ..questionId.v = 'q1'
              ..answerIds.v = answerIds
              ..elapsedMs.v = 100,
            CvQuizPlayerAnswer()
              ..questionId.v = 'q2'
              ..answerId.v = 'B'
              ..elapsedMs.v = 100,
          ],
      );
      var player = await database
          .fsQuizPlayer('several', playerId)
          .get(firestore);
      return player.score.v;
    }

    expect(await score('all', ['C', 'A']), 2);
    expect(await score('one missing', ['A']), 1);
    expect(await score('one too many', ['A', 'B', 'C']), 1);
    expect(await score('none', []), 1);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('the points of the questions', () async {
    await database
        .fsQuiz('points')
        .set(
          firestore,
          FsQuiz()
            ..uid.v = 'u'
            ..type.v = quizTypeTv
            ..questions.v = [
              for (var (index, points) in [null, 3, 0, -2].indexed)
                CvQuizEncodedQuestion()
                  ..questionId.v = 'q${index + 1}'
                  ..correctAnswerId.v = 'A'
                  ..points.setValue(points),
            ],
        );
    Future<FsQuizPlayer> player(String username, String answers) async {
      var playerId = await send(
        tvQuery('points')
          ..username.v = username
          ..answers.v = [
            for (var (index, answerId) in answers.split('').indexed)
              CvQuizPlayerAnswer()
                ..questionId.v = 'q${index + 1}'
                ..answerId.v = answerId
                ..elapsedMs.v = 100,
          ],
      );
      return await database.fsQuizPlayer('points', playerId).get(firestore);
    }

    var all = await player('all', 'AAAA');
    expect((all.score.v, all.correctCount.v, all.elapsedMs.v), (4, 4, 400));
    var second = await player('second', 'BABB');
    expect((second.score.v, second.correctCount.v), (3, 1));
    var none = await player('none', 'BBBB');
    expect((none.score.v, none.correctCount.v), (0, 0));
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('a number, an order and a typed answer', () async {
    await database
        .fsQuiz('kinds')
        .set(
          firestore,
          FsQuiz()
            ..uid.v = 'u'
            ..type.v = quizTypeTv
            ..questions.v = [
              CvQuizEncodedQuestion()
                ..questionId.v = 'q1'
                ..type.v = quizQuestionTypeNumber
                ..correctAnswerId.v = '1969'
                ..points.v = 10
                ..number.v = (CvQuizNumber()
                  ..min.v = 1900
                  ..max.v = 2000
                  ..step.v = 1
                  ..margin.v = 5),
              CvQuizEncodedQuestion()
                ..questionId.v = 'q2'
                ..type.v = quizQuestionTypeOrder
                ..correctAnswerIds.v = ['B', 'A', 'C']
                ..points.v = 10,
              CvQuizEncodedQuestion()
                ..questionId.v = 'q3'
                ..type.v = quizQuestionTypeTyped
                ..correctTexts.v = [
                  CvLocalizedText()
                    ..en.v = 'London, UK'
                    ..fr.v = 'Londres',
                ],
            ],
        );
    Future<(int?, int?, int?)> result(
      String username, {
      String? number,
      List<String>? order,
      String? typed,
    }) async {
      var playerId = await send(
        tvQuery('kinds')
          ..username.v = username
          ..answers.v = [
            CvQuizPlayerAnswer()
              ..questionId.v = 'q1'
              ..answerId.v = number
              ..elapsedMs.v = 100,
            CvQuizPlayerAnswer()
              ..questionId.v = 'q2'
              ..answerIds.v = order
              ..elapsedMs.v = 20,
            CvQuizPlayerAnswer()
              ..questionId.v = 'q3'
              ..answerId.v = typed
              ..elapsedMs.v = 3,
          ],
      );
      var player = await database
          .fsQuizPlayer('kinds', playerId)
          .get(firestore);
      return (player.score.v, player.correctCount.v, player.elapsedMs.v);
    }

    expect(
      await result(
        'right',
        number: '1964',
        order: ['B', 'A', 'C'],
        typed: 'londre',
      ),
      (21, 3, 123),
    );
    // 5 years out of the 20 that are near; one item in its place out of 3.
    expect(
      await result(
        'near',
        number: '1979',
        order: ['B', 'C', 'A'],
        typed: 'Paris',
      ),
      (8, 0, 120),
    );
    expect(await result('wrong', number: '1920', order: ['A', 'C', 'B']), (
      0,
      0,
      0,
    ));
    expect(await result('odd', number: 'NaN', order: ['B'], typed: ''), (
      1,
      0,
      20,
    ));
    expect(await result('nothing'), (0, 0, 0));
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('a negative elapsedMs is stored as 0', () async {
    var playerId = await send(
      tvQuery('tv1')
        ..username.v = 'negative'
        ..answers.v = correctAnswers(elapsedMs: -1000000),
    );
    var player = await database.fsQuizPlayer('tv1', playerId).get(firestore);
    expect(player.score.v, 1);
    expect(player.elapsedMs.v, 0);
  }, timeout: const Timeout(Duration(seconds: 30)));
}
