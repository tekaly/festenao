import 'dart:async';

import 'package:festenao_common/data/festenao_projects_fs.dart';
import 'package:festenao_common/data/festenao_projects_sdb.dart';
import 'package:festenao_dashboard_base_app/provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fs_shim/fs_memory.dart';
import 'package:tkcms_common/tkcms_auth.dart';
import 'package:tkcms_common/tkcms_firebase.dart';
import 'package:tkcms_common/tkcms_flavor.dart';

/// The contents of a project (the synchronized databases of the dashboard):
/// their `ready` never hangs, and they synchronize with the Firestore and
/// storage of their cache, not with those of the latest Firebase app.
void main() {
  late FirebaseContext firebaseContext;
  late UserProjectsSdb projectsSdb;

  setUpAll(() async {
    firebaseContext = (await initFirebaseServicesMemory()).initContext();
    // The latest app (`FirebaseApp.instance`) has neither Firestore nor
    // storage: only what the caches are given works.
    firebaseContext.firebase.initializeApp(name: 'bare');
    globalFestenaoUserProjectsFsBloc = FestenaoUserProjectsFsBloc(
      fs: newFileSystemMemory(),
    );
    projectsSdb = UserProjectsSdb(
      name: 'projects',
      factory: newSdbFactoryMemory(),
    );
  });

  SdbProjectsContentCache newCache() => SdbProjectsContentCache(
    projectsSdb: projectsSdb,
    app: 'test',
    firestore: firebaseContext.firestore,
    firebaseStorage: firebaseContext.storage,
  );

  SdbUserProject newProject(String? uid) => SdbUserProject()
    ..uid.v = uid
    ..userId.v = 'user1'
    ..name.v = 'Project';

  test('the content opens on the Firestore of its cache', () async {
    var content = SdbProjectContent(
      cache: newCache(),
      project: newProject('project1'),
      dataId: SdbProjectContent.defaultDataId,
      fs: newFileSystemMemory(),
    );
    await content.ready.timeout(const Duration(seconds: 10));
    expect(await content.contentSdb.onArtists().first, isEmpty);
    content.dispose();
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('a content failing to open: ready fails', () async {
    // No project uid: the synced database cannot be named.
    var content = SdbProjectContent(
      cache: newCache(),
      project: newProject(null),
      dataId: SdbProjectContent.defaultDataId,
      fs: newFileSystemMemory(),
    );
    await expectLater(
      content.ready.timeout(const Duration(seconds: 10)),
      throwsA(isNot(isA<TimeoutException>())),
    );
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('a blog failing to open: ready fails', () async {
    var blog = SdbProjectContentBlog(
      cache: SdbProjectsContentBlogCache(
        firebaseContext.firestore,
        userProjectsSdb: projectsSdb,
        appFlavorContext: AppFlavorContext.test,
      ),
      project: newProject(null),
      dataId: 'blog',
      appFlavorContext: AppFlavorContext.test,
    );
    await expectLater(
      blog.ready.timeout(const Duration(seconds: 10)),
      throwsA(isNot(isA<TimeoutException>())),
    );
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('a content asked twice at once: one content, opened once', () async {
    // A signed in user who has the project (the cache waits for one).
    var auth = firebaseContext.auth;
    globalTkCmsFbIdentityBloc = TkCmsFbIdentityBloc(auth: auth);
    var userId = (await auth.signInOrUpWithEmailAndPassword(
      email: 'twice@example.com',
      password: 'password',
    )).user.uid;
    await globalTkCmsFbIdentityBloc.state.firstWhere(
      (state) => state.identity?.userId == userId,
    );
    await projectsSdb.addProject(
      newProject('project_twice')..userId.v = userId,
    );
    var cache = newCache();
    // Two screens (or a provider run again on a sign in) asking at once:
    // two contents would hold the same database file.
    var contents = await Future.wait([
      cache.content('project_twice', SdbProjectContent.defaultDataId),
      cache.content('project_twice', SdbProjectContent.defaultDataId),
    ]).timeout(const Duration(seconds: 10));
    expect(contents[1], same(contents[0]));
    contents[0].dispose();
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('a content closed by the cache is opened again', () async {
    var auth = firebaseContext.auth;
    globalTkCmsFbIdentityBloc = TkCmsFbIdentityBloc(auth: auth);
    var userId = (await auth.signInOrUpWithEmailAndPassword(
      email: 'many@example.com',
      password: 'password',
    )).user.uid;
    await globalTkCmsFbIdentityBloc.state.firstWhere(
      (state) => state.identity?.userId == userId,
    );
    const dataId = SdbProjectContent.defaultDataId;
    for (var i = 0; i < 12; i++) {
      await projectsSdb.addProject(newProject('many$i')..userId.v = userId);
    }
    var cache = newCache();
    // Kept while not listened to, as the content of a festival.
    var runs = 0;
    var kept = FutureProvider<SdbProjectContent>((ref) async {
      runs++;
      var content = await ref
          .watch(contentCacheProvider)
          .content('many0', dataId);
      ref.reopenWhenClosed(content);
      return content;
    });
    var container = ProviderContainer(
      overrides: [contentCacheProvider.overrideWithValue(cache)],
    );
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 50));

    var first = await container.read(kept.future);
    // Shown: listened to.
    var shown = projectContentProvider('many1', dataId);
    var subscription = container.listen(shown, (_, _) {});
    var firstShown = await container.read(shown.future);

    var closed = <String>[];
    unawaited(first.closed.then((_) => closed.add('many0')));
    unawaited(firstShown.closed.then((_) => closed.add('many1')));
    for (var i = 2; i < 8; i++) {
      await cache.content('many$i', dataId);
    }
    await settle();
    expect(closed, isEmpty);
    // The ninth one closes the oldest: opened again once read only.
    await cache.content('many8', dataId);
    await settle();
    expect(closed, ['many0']);
    expect(runs, 1);
    // The next one closes the one shown: opened again at once.
    await cache.content('many9', dataId);
    await settle();
    expect(closed, ['many0', 'many1']);
    var secondShown = await container.read(shown.future);
    expect(secondShown, isNot(same(firstShown)));
    expect(await cache.content('many1', dataId), same(secondShown));
    expect(runs, 1);

    var second = await container.read(kept.future);
    expect(runs, 2);
    expect(second, isNot(same(first)));
    expect(await cache.content('many0', dataId), same(second));
    await second.synchronize();

    subscription.close();
    container.dispose();
  }, timeout: const Timeout(Duration(seconds: 30)));
}
