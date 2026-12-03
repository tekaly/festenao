import 'package:festenao_common/festenao_api.dart';
import 'package:festenao_common/firebase/firestore_database.dart';
import 'package:festenao_common/test/festenao_test_server_test_runner.dart';
import 'package:test/test.dart';

/// The create command with an id chosen by the caller: created at that id,
/// refused (`already-exists`) when an entity has it.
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
}
