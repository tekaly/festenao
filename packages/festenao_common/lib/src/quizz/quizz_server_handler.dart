import 'dart:math';

import 'package:festenao_common/festenao_api.dart';

import 'import.dart';
import 'model/quizz_api_models.dart';
import 'model/quizz_fs_models.dart';
import 'model/quizz_gd_fs_models.dart';
import 'quizz_constant.dart';
import 'quizz_firestore_database.dart';

/// Locates the quizz data of a [query]: the root document of its
/// `QuizzFirestoreDatabase`, null for top level collections.
///
/// The festenao one is [festenaoQuizzRootDocumentResolver], from the api app
/// and the project id of the query.
typedef QuizzRootDocumentResolver =
    FutureOr<CvDocumentReference?> Function(
      ApiRequest apiRequest,
      ApiQuizzSendResultQuery query,
    );

/// The festenao resolver: `app/<app>/project/<projectId>/data/<dataId>`, the
/// app being [app] (or the one of the request).
QuizzRootDocumentResolver festenaoQuizzRootDocumentResolver({String? app}) =>
    (apiRequest, query) {
      var projectId = query.projectId.v;
      if (projectId == null) {
        throw ArgumentError('Missing projectId in $query');
      }
      var resolvedApp = app ?? apiRequest.app.v;
      if (resolvedApp == null) {
        throw ArgumentError('Missing app in $apiRequest');
      }
      return festenaoProjectQuizzRootDocument(
        app: resolvedApp,
        projectId: projectId,
        dataId: query.dataId.v,
      );
    };

/// Options of [QuizzServerHandler].
class QuizzServerHandlerOptions {
  /// The firestore.
  final Firestore firestore;

  /// Locates the quizz data of a query.
  final QuizzRootDocumentResolver rootDocumentResolver;

  /// Creates the options.
  QuizzServerHandlerOptions({
    required this.firestore,
    required this.rootDocumentResolver,
  });
}

/// The quizz commands of a server app: [apiCommandQuizzSendResult] saves a
/// player result, scored server side from the correct answers of the stored
/// quiz (for a gd quiz too, where a goodie can be won from the quiz winning
/// count: the client correct flags and winning count are not trusted).
///
/// Sending the same result twice returns the same player id.
class QuizzServerHandler
    implements FestenaoApiHandler, ApiCommandCatalogProvider {
  /// The options.
  final QuizzServerHandlerOptions options;

  /// Creates the handler.
  QuizzServerHandler({required this.options}) {
    initQuizzApiBuilders();
    initQuizzGdFsBuilders();
  }

  /// The firestore.
  Firestore get firestore => options.firestore;

  /// Its command, [apiCommandQuizzSendResult], open to anyone (no user).
  @override
  List<ApiCommandDef> get commandDefs => [
    ApiCommandDef(
      name: apiCommandQuizzSendResult,
      description:
          'Saves the result of a quiz player (their answers), scored on the '
          'server from the stored quiz (a gd quiz player may win a goodie); '
          'the same result sent again answers the same playerId.',
      newQuery: ApiQuizzSendResultQuery.new,
      newResult: ApiQuizzSendResultResult.new,
    ),
  ];

  /// True if [command] is a quizz command.
  static bool isQuizzCommand(String command) => command.startsWith('quizz/');

  @override
  Future<ApiResult?> onCommandOrNull(ApiRequest apiRequest) async {
    var command = apiRequest.command.v!;
    switch (command) {
      case apiCommandQuizzSendResult:
        return await onSendResultCommand(apiRequest);
    }
    return null;
  }

  /// The database of a query.
  Future<QuizzFirestoreDatabase> getDatabase(
    ApiRequest apiRequest,
    ApiQuizzSendResultQuery query,
  ) async {
    var rootDocument = await options.rootDocumentResolver(apiRequest, query);
    return QuizzFirestoreDatabase(
      firestore: firestore,
      rootDocument: rootDocument,
    );
  }

  /// Handles [apiCommandQuizzSendResult].
  Future<ApiQuizzSendResultResult> onSendResultCommand(
    ApiRequest apiRequest,
  ) async {
    var query = apiRequest.query<ApiQuizzSendResultQuery>();
    festenaoEnsureFields(
      query,
      fields: [
        apiQuizzSendResultQueryModel.quizId,
        apiQuizzSendResultQueryModel.answers,
        apiQuizzSendResultQueryModel.validation,
        apiQuizzSendResultQueryModel.localTimestamp,
      ],
    );
    // A client id is never a path: `a/b` would name another document.
    var quizId = _checkId(query.quizId)!;
    _checkId(query.projectId);
    _checkId(query.dataId);
    _checkId(query.sessionId);
    var databaseService = await getDatabase(apiRequest, query);
    var now = DateTime.timestamp();
    var score = 0;
    var correctCount = 0;
    var elapsedMs = 0;

    var gdWinning = false;
    var localTimestamp = Timestamp.parse(query.localTimestamp.v!);
    var localDeviceId = query.localDeviceId.v;

    if (now.difference(localTimestamp.toDateTime()).inMinutes.abs() > 30) {
      throw ArgumentError('Invalid localTimestamp $localTimestamp');
    }
    var quiz = await databaseService.fsQuiz(quizId).get(firestore);
    if (!quiz.exists) {
      throw ArgumentError('Missing quiz $quizId');
    }
    // The type of the stored quiz, the client one must match.
    var quizType = quiz.type.v;
    if ((query.quizType.v == quizTypeGd) != quiz.isTypeGd) {
      throw _invalidArgument('Invalid quizType for quiz $quizId');
    }
    // The question count of a player: a gd player gets this many questions
    // of the quiz, a tv one all of them.
    var quizQuestionCount = quiz.questions.v?.length ?? 0;
    var playerQuestionCount = quizType == quizTypeGd
        ? min(
            quiz.questionCount.v ?? quizConfigQuestionCountDefault,
            quizQuestionCount,
          )
        : quizQuestionCount;
    if (quizType == quizTypeGd) {
      festenaoEnsureFields(
        query,
        fields: [
          apiQuizzSendResultQueryModel.sessionId,
          apiQuizzSendResultQueryModel.localDeviceId,
        ],
      );
    } else {
      festenaoEnsureFields(
        query,
        fields: [apiQuizzSendResultQueryModel.username],
      );
    }

    // Scored from the correct answers of the stored quiz, each question once:
    // the client `correct` flags (and its gd winning count) are ignored.
    var answeredQuestionIds = <String>{};
    for (var answer in query.answers.v ?? const <CvQuizPlayerAnswer>[]) {
      var questionId = answer.questionId.v;
      if (questionId == null || !answeredQuestionIds.add(questionId)) {
        continue;
      }
      if (answeredQuestionIds.length > playerQuestionCount) {
        throw ArgumentError('Too many answers for quiz $quizId');
      }
      // Correct? Exactly the correct answers when there are several. A near
      // one can give a part of the points.
      var question = quiz.getQuestionOrNull(questionId);
      if (question == null) {
        continue;
      }
      var correct = question.isCorrectAnswer(answer.allAnswerIds);
      var points = question.answerPoints(answer.allAnswerIds);
      if (correct || points > 0) {
        score += points;
        if (correct) {
          correctCount++;
        }
        // A negative time counts as 0 (it would rank first on ties).
        elapsedMs += max(answer.elapsedMs.v ?? 0, 0);
      }
    }
    if (quizType == quizTypeGd) {
      // The winning count of the quiz (as the player computes it), at least
      // one correct answer.
      var winningCount = max(
        quiz.questionWinningCount.v ?? playerQuestionCount,
        1,
      );

      /// We need at least the wanted count to win.
      if (correctCount >= winningCount) {
        gdWinning = true;
      }
    }
    String playerId;
    if (quizType == quizTypeGd) {
      // The session of the stored quiz, the client one must match.
      var sessionId = quiz.sessionId.v ?? sessionIdMain;
      if (query.sessionId.v != sessionId) {
        throw _invalidArgument('Invalid sessionId for quiz $quizId');
      }
      var quizPlayerCollection = databaseService.fsGdQuizPlayerCollection(
        sessionId,
      );
      var player = FsGdQuizPlayer()
        ..quizId.v = quizId
        ..localDeviceId.fromCvField(query.localDeviceId)
        ..score.v = score
        ..elapsedMs.v = elapsedMs
        ..localTimestamp.setValue(localTimestamp);

      // Look for duplicate first
      var fsQuery = quizPlayerCollection
          .query()
          .where(fsGdQuizPlayerModel.quizId.name, isEqualTo: player.quizId.v)
          .where(fsGdQuizPlayerModel.score.name, isEqualTo: player.score.v)
          .where(
            fsGdQuizPlayerModel.elapsedMs.name,
            isEqualTo: player.elapsedMs.v,
          );

      fsQuery = fsQuery.where(
        fsGdQuizPlayerModel.localTimestamp.name,
        isEqualTo: localTimestamp,
      );
      if (localDeviceId != null) {
        fsQuery = fsQuery.where(
          fsGdQuizPlayerModel.localDeviceId.name,
          isEqualTo: localDeviceId,
        );
      }

      var foundPlayer = await fsQuery.limit(1).get(firestore);

      if (foundPlayer.isNotEmpty) {
        playerId = foundPlayer.first.id;
      } else {
        late CvDocumentReference<FsGdQuizPlayer> ref;

        await firestore.cvRunTransaction((txn) async {
          /// Generate a unique id
          while (true) {
            var uid = AutoIdGenerator.autoId();
            ref = databaseService.fsGdQuizPlayer(sessionId, uid);
            var doc = await txn.cvGet<FsGdQuizPlayer>(ref.path);
            if (!doc.exists) {
              break;
            }
          }
          if (gdWinning) {
            var goodieId = await databaseService.txnPlayerWinRandomGoodie(
              txn: txn,
              sessionId: sessionId,
              now: localTimestamp.toDateTime(),
            );
            player.won.v = goodieId;
          }

          txn.set(ref.raw(firestore), player.toMapWithServerTimestamp());
        });
        playerId = ref.id;
      }
    } else {
      var quizPlayerCollection = databaseService.fsQuizPlayerCollection(quizId);
      var player = FsQuizPlayer()
        ..validity.v = quizPlayerValidityUnknown
        ..username.fromCvField(query.username)
        ..avatar.fromCvField(query.avatar)
        ..score.v = score
        ..correctCount.v = correctCount
        ..elapsedMs.v = elapsedMs
        ..localTimestamp.setValue(localTimestamp);

      // Look for duplicate first
      var fsQuery = quizPlayerCollection
          .query()
          .where(fsQuizPlayerModel.username.name, isEqualTo: player.username.v)
          .where(fsQuizPlayerModel.score.name, isEqualTo: player.score.v)
          .where(
            fsQuizPlayerModel.elapsedMs.name,
            isEqualTo: player.elapsedMs.v,
          );

      if (player.avatar.isNotNull) {
        fsQuery = fsQuery.where(
          fsQuizPlayerModel.avatar.name,
          isEqualTo: player.avatar.v,
        );
      }
      fsQuery = fsQuery.where(
        fsQuizPlayerModel.localTimestamp.name,
        isEqualTo: localTimestamp,
      );

      var foundPlayer = await fsQuery.limit(1).get(firestore);

      if (foundPlayer.isNotEmpty) {
        playerId = foundPlayer.first.id;
      } else {
        var ref = await quizPlayerCollection
            .raw(firestore)
            .add(player.toMapWithServerTimestamp());
        playerId = ref.id;
      }
    }
    return ApiQuizzSendResultResult()..playerId.v = playerId;
  }

  /// The id of [field] (null if not set), `invalid-argument` unless it is a
  /// valid document id ([tkCmsIsValidDocumentId]).
  String? _checkId(CvField<String> field) {
    var value = field.v;
    if (value != null && !tkCmsIsValidDocumentId(value)) {
      throw _invalidArgument('Invalid ${field.name}');
    }
    return value;
  }

  /// An `invalid-argument` error, not to retry.
  ApiException _invalidArgument(String message) =>
      (ApiError()
            // HttpsErrorCode.invalidArgument
            ..code.v = 'invalid-argument'
            ..message.v = message
            ..noRetry.v = true)
          .exception();
}
