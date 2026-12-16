import 'package:festenao_firebase/storage_rules_test_runner.dart';
import 'package:test/test.dart';

/// Sample storage rules: public files read by anyone (one at a time), the
/// media of a user (images of 1 KB at most) read and written by that user,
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

  test('anything else: denied', () async {
    await context.seed('other/a.json');
    await context.signInOrUp('else@sample.test');
    expect(await context.canGet('other/a.json'), isFalse);
    expect(await context.canCreate('other/b.json'), isFalse);
  });
}
