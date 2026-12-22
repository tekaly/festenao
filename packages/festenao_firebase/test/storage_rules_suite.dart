import 'package:festenao_firebase/storage_rules_test_runner.dart';
import 'package:test/test.dart';

/// Sample storage rules: public files read by anyone (one at a time), the
/// media of a user (images of 1 KB at most) read and written by that user,
/// the files a user may create without `update`, and those written once,
/// nothing else.
StorageRules sampleStorageRules() {
  var rules = StorageRules();
  rules.headerComment('Sample storage rules.');
  var signedIn = rules.function('signedIn', [], (f) => request.auth.isNotNull);
  rules.match('/public/get/{path=**}', (m) {
    m.allow([RulesMethod.get], true);
  });
  rules.match('/app/{app}/user_prv/{userId}/media/{path=**}', (m) {
    var isUser = rulesCall(signedIn.name) & requestAuthUid.eq(m.v('userId'));
    m.allow([RulesMethod.read, RulesMethod.delete], isUser);
    m.allow(
      [RulesMethod.create, RulesMethod.update],
      isUser &
          requestResource.member('size').lte(1024) &
          requestResource.member('contentType').matches('image/.*'),
    );
  });
  // Read and create by their user, one level: no `update`.
  rules.match('/created/{userId}/{file}', (m) {
    var isUser = rulesCall(signedIn.name) & requestAuthUid.eq(m.v('userId'));
    m.allow([RulesMethod.read, RulesMethod.create], isUser);
  });
  // The same, written once.
  rules.match('/once/{userId}/{path=**}', (m) {
    var isUser = rulesCall(signedIn.name) & requestAuthUid.eq(m.v('userId'));
    m.allow([RulesMethod.read], isUser);
    m.allow([RulesMethod.create], isUser & resource.isNull);
  });
  // Any signed in user, whatever the folder.
  rules.match('/shared/{folder}/{path=**}', (m) {
    m.allow([RulesMethod.read], rulesCall(signedIn.name));
  });
  return rules;
}

/// The checks of [sampleStorageRules], on the context [builder] gives.
void runSampleStorageRulesTests(StorageRulesTestContextBuilder builder) {
  late StorageRulesTestContext context;
  setUpAll(() async {
    context = await builder(sampleStorageRules());
  });
  tearDownAll(() async {
    await context.close();
  });

  test('public files: read one by anyone, no list, no write', () async {
    await context.seed('public/get/a.json', contentType: 'application/json');
    await context.signOut();
    expect(await context.canGet('public/get/a.json'), isTrue);
    expect(await context.canList('public/get'), isFalse);
    await context.signInOrUp('public@sample.test');
    expect(await context.canGet('public/get/a.json'), isTrue);
    expect(await context.canCreate('public/get/b.json'), isFalse);
    expect(await context.canUpdate('public/get/a.json'), isFalse);
    expect(await context.canDelete('public/get/a.json'), isFalse);
  });

  test('user media: its user only, images of 1 KB at most', () async {
    var uid = await context.signInOrUp('media@sample.test');
    var mine = 'app/a/user_prv/$uid/media';
    expect(
      await context.canCreate('$mine/p.png', contentType: 'image/png'),
      isTrue,
    );
    expect(await context.canGet('$mine/p.png'), isTrue);
    expect(await context.canList(mine), isTrue);
    expect(
      await context.canCreate(
        '$mine/big.png',
        size: 2048,
        contentType: 'image/png',
      ),
      isFalse,
    );
    expect(
      await context.canCreate('$mine/a.txt', contentType: 'text/plain'),
      isFalse,
    );
    await context.signInOrUp('other@sample.test');
    expect(await context.canGet('$mine/p.png'), isFalse);
    expect(await context.canList(mine), isFalse);
    expect(await context.canDelete('$mine/p.png'), isFalse);
    await context.signOut();
    expect(await context.canGet('$mine/p.png'), isFalse);
    await context.signInOrUp('media@sample.test');
    expect(await context.canDelete('$mine/p.png'), isTrue);
  });

  test('an upload over a file is a create: no update needed', () async {
    var uid = await context.signInOrUp('create@sample.test');
    var file = 'created/$uid/a.txt';
    expect(await context.canCreate(file), isTrue);
    expect(await context.canUpdate(file, size: 4), isTrue);
    await context.seed('created/$uid/b.txt');
    expect(await context.canUpdate('created/$uid/b.txt'), isTrue);
    expect(await context.canDelete(file), isFalse);
    await context.signInOrUp('other@sample.test');
    expect(await context.canUpdate(file), isFalse);
  });

  test('written once: resource == null', () async {
    var uid = await context.signInOrUp('once@sample.test');
    var file = 'once/$uid/a.txt';
    expect(await context.canCreate(file), isTrue);
    expect(await context.canUpdate(file), isFalse);
    await context.seed('once/$uid/b.txt');
    expect(await context.canUpdate('once/$uid/b.txt'), isFalse);
    expect(await context.canGet(file), isTrue);
  });

  test('a list matches its prefix itself', () async {
    var uid = await context.signInOrUp('list@sample.test');
    await context.seed('created/$uid/a.txt');
    await context.seed('once/$uid/a.txt');
    await context.seed('once/$uid/sub/a.txt');
    await context.seed('shared/any/a.txt');
    // {path=**} matches nothing after the prefix, {file} needs a segment.
    expect(await context.canList('once/$uid'), isTrue);
    expect(await context.canList('once/$uid/sub'), isTrue);
    expect(await context.canList('created/$uid'), isFalse);
    expect(await context.canGet('created/$uid/a.txt'), isTrue);
    // The prefix fills {folder}, not the folder above.
    expect(await context.canList('shared/any'), isTrue);
    expect(await context.canList('shared'), isFalse);
  });

  test('anything else: denied', () async {
    await context.seed('other/a.json');
    await context.signInOrUp('else@sample.test');
    expect(await context.canGet('other/a.json'), isFalse);
    expect(await context.canCreate('other/b.json'), isFalse);
  });
}
