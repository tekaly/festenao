import 'package:festenao_common/festenao_api.dart';
import 'package:festenao_common/festenao_firestore.dart';
import 'package:festenao_common/firebase/firestore_database.dart';
import 'package:festenao_common/test/festenao_email_invite_test_runner.dart';
import 'package:festenao_common/test/festenao_test_server_test_runner.dart';
import 'package:test/test.dart';

/// The api of the server whose first [lose] answers are lost (the request
/// arrived).
class _LossyApiService extends FestenaoApiService {
  int lose;

  /// The answer to a request sent again, for the id asked, instead of the one
  /// of the server: a server deployed before it recognized one.
  final ApiError Function(String? entityId)? retryError;

  /// The requests sent.
  final requests = <ApiRequest>[];

  _LossyApiService(FestenaoApiService api, {this.lose = 1, this.retryError})
    : super(
        callableApi: api.callableApi,
        httpClientFactory: httpClientFactoryMemory,
        app: api.app,
      );

  @override
  Future<R> callGetApiResult<R extends ApiResult>(ApiRequest request) async {
    requests.add(request);
    if (requests.length > 1 && retryError != null) {
      var query = request.query<FsCmsEntityCreateApiQuery<FsProject>>();
      throw retryError!(query.entityId.v).exception();
    }
    var result = await super.callGetApiResult<R>(request);
    if (lose-- > 0) {
      throw StateError('connection lost');
    }
    return result;
  }
}

/// The create command with an id chosen by the caller: created at that id,
/// refused (`already-exists`) when an entity has it; one entity created when
/// the request is sent again.
void main() {
  late FestenaoTestServerContext context;

  setUpAll(() async {
    context = await initFestenaoTestServerContextAllMemory();
  });
  tearDownAll(() async {
    await context.close();
  });

  test('an id chosen, then taken', () async {
    var created = await context.projectApiClient.createEntity(
      entity: FsProject()..name.v = 'Blog',
      entityId: 'chosen_blog',
    );
    expect(created.id, 'chosen_blog');
    await expectLater(
      context.projectApiClient.createEntity(
        entity: FsProject()..name.v = 'Other',
        entityId: 'chosen_blog',
      ),
      throwsA(
        isA<ApiException>().having(
          (e) => e.error?.code.v,
          'code',
          'already-exists',
        ),
      ),
    );
    var project = await context.fsDatabase.projectDb
        .fsEntityRef('chosen_blog')
        .get(context.fsDatabase.firestore);
    expect(project.name.v, 'Blog');
    // No id: generated.
    var generated = await context.projectApiClient.createEntity(
      entity: FsProject()..name.v = 'Generated',
    );
    expect(generated.id, isNot('chosen_blog'));
  });

  group('answer lost, sent again', () {
    late String userId;
    late FestenaoFirestoreDatabase db;
    setUpAll(() async {
      db = context.fsDatabase;
      userId = await festenaoLocalAuthSignInVerified(
        context,
        'lost@test.local',
      );
    });

    /// The projects of the user.
    Future<List<String>> projectIds() async => [
      for (var access
          in await db.projectDb
              .fsUserEntityAccessCollectionRef(userId)
              .get(db.firestore))
        access.id,
    ];
    FestenaoApiFsEntityClient<FsProject> clientOf(
      FestenaoApiService apiService,
    ) => FestenaoApiFsEntityClient<FsProject>(
      apiService: apiService,
      entityAccess: db.projectDb,
    );
    Matcher alreadyExists() => throwsA(
      isA<ApiException>().having(
        (e) => e.error?.code.v,
        'code',
        'already-exists',
      ),
    );

    test('no id: one project', () async {
      var before = await projectIds();
      var api = _LossyApiService(context.apiService, lose: 2);
      var created = await clientOf(
        api,
      ).createEntity(entity: FsProject()..name.v = 'Lost');
      expect(api.requests, hasLength(3));
      expect(created.name.v, 'Lost');
      expect(created.created.v, isNotNull);
      expect((await projectIds()).toSet().difference(before.toSet()), {
        created.id,
      });
    });

    test('no id, a server that refuses its own id', () async {
      // The code of a taken id, then the error of a server older than it.
      for (var retryError in <ApiError Function(String? entityId)>[
        (entityId) => ApiError()
          ..code.v = 'already-exists'
          ..message.v = 'Entity $entityId already exists'
          ..noRetry.v = true,
        (entityId) => ApiError()
          ..code.v = 'internal_error'
          ..message.v = 'Bad state: Entity $entityId already exists',
      ]) {
        var before = await projectIds();
        var api = _LossyApiService(context.apiService, retryError: retryError);
        var created = await clientOf(
          api,
        ).createEntity(entity: FsProject()..name.v = 'Old server');
        expect(api.requests.length, greaterThan(1));
        expect(created.name.v, 'Old server');
        expect((await projectIds()).toSet().difference(before.toSet()), {
          created.id,
        });
      }
    });

    test('an id: created, still refused for another request', () async {
      var api = _LossyApiService(context.apiService);
      var created = await clientOf(api).createEntity(
        entity: FsProject()..name.v = 'Mine',
        entityId: 'lost_mine',
      );
      expect(created.id, 'lost_mine');
      expect(api.requests, hasLength(2));
      // Another content.
      await expectLater(
        context.projectApiClient.createEntity(
          entity: FsProject()..name.v = 'Other',
          entityId: 'lost_mine',
        ),
        alreadyExists(),
      );
      // Another user, the same content.
      await festenaoLocalAuthSignInVerified(context, 'lost.other@test.local');
      await expectLater(
        context.projectApiClient.createEntity(
          entity: FsProject()..name.v = 'Mine',
          entityId: 'lost_mine',
        ),
        alreadyExists(),
      );
      await festenaoLocalAuthSignInVerified(context, 'lost@test.local');
      // Created long ago: not this request.
      await db.projectDb
          .fsEntityRef('lost_mine')
          .set(
            db.firestore,
            FsProject()
              ..created.v = Timestamp.fromDateTime(
                DateTime.now().subtract(const Duration(hours: 1)),
              ),
            SetOptions(merge: true),
          );
      await expectLater(
        context.projectApiClient.createEntity(
          entity: FsProject()..name.v = 'Mine',
          entityId: 'lost_mine',
        ),
        alreadyExists(),
      );
    });
  });
}
