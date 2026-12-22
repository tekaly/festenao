---
name: festenao-firebase-storage-rules
description: >-
  Use when writing or testing Firebase Storage security rules as code with
  festenao_firebase: StorageRules (the storage.rules file, its objects
  match /b/{bucket}/o, storageBucket, firestoreGet/firestoreExists),
  StorageRulesEvaluator with StorageRulesRequest/StorageRulesObject (the
  simulator), StorageRulesEmulator (storage + auth emulators, loadRules,
  ownerStorage) and the StorageRulesTestContext pair (sim and emulator) with
  seed/canGet/canList/canCreate/canUpdate/canDelete.
---

# festenao_firebase storage rules

Storage rules are written with the same builder as the firestore rules
(`RulesMatch`, `RulesExpr`, functions), into a `StorageRules` file, then
checked by one test suite on two backends: an in-memory evaluator and the
storage emulator (the reference).

## Guidelines

* Build: `import 'package:festenao_firebase/storage_rules.dart';`.
  `StorageRules()` holds `rulesVersion`, header comments and the `objects`
  match (`/b/{bucket}/o`); `match`, `function`, `denyAll()`
  (`/{allPaths=**}`), `toRulesText()`. Paths are relative to `objects`:
  `rules.match('/user/{uid}/{path=**}', ...)`.
* Storage methods: `get`, `list` (`read`), `create`, `update`, `delete`
  (`write`). `request.resource` is the new object (`name`, `size`,
  `contentType`, `metadata`...), `resource` the stored one.
* An upload is a `create`, over an existing file too; `update` is a change of
  the metadata only. "Write once" needs `resource == null`
  (`m.allow([RulesMethod.create], isUser & resource.isNull)`): `create`
  without `update` lets the file be replaced.
* A `list` is checked against its prefix itself: listing `user/<uid>` needs a
  rule matching that path, `/user/{uid}/{path=**}`, not
  `/user/{uid}/{file}`.
* A rule reading firestore: `firestoreGet(firestoreDocPath(['app', id]))`,
  `firestoreExists(...)`; at most two such calls per request (the limit of
  the real engine, replicated by the evaluator).
* Test with `storage_rules_test_runner.dart`: write the suite against
  `StorageRulesTestContext` (a `StorageRulesTestContextBuilder` gets the
  rules), run it with `(rules) => StorageRulesSimTestContext(rules: rules)`
  and with `(rules) => StorageRulesEmulatorTestContext.create(rules: rules)`.
  `seed(name)` writes as the owner (rules bypassed); `can*` answer whether
  the signed in (or signed out) user is allowed (`canUpdate`: an upload over
  the file, a `create` for the rules).
* The emulator runs on a `demo-` project (`demo-festenao-storage-rules`),
  ports 9199 (storage) and 9099 (auth); one emulator per machine: give each
  emulator suite its own `group`, `concurrency: 1`.
* Keep a check that the generated file is up to date (compare
  `toRulesText()` with the file) so a deploy never ships a stale file.

## Examples

### A suite, run on both backends

```dart
import 'package:festenao_firebase/storage_rules.dart';
import 'package:festenao_firebase/storage_rules_test_runner.dart';
import 'package:test/test.dart';

StorageRules userFilesRules() {
  var rules = StorageRules()..denyAll();
  rules.match('/user/{uid}/{path=**}', (m) {
    m.allow([RulesMethod.read, RulesMethod.write],
        requestAuthUid.eq(m.v('uid')));
  });
  return rules;
}

void runUserFilesTests(StorageRulesTestContextBuilder builder) {
  late StorageRulesTestContext ctx;
  setUpAll(() async => ctx = await builder(userFilesRules()));
  tearDownAll(() => ctx.close());

  test('own files only', () async {
    var uid = await ctx.signInOrUp('a@rules.test');
    expect(await ctx.canCreate('user/$uid/a.txt'), isTrue);
    expect(await ctx.canCreate('user/other/a.txt'), isFalse);
    await ctx.signOut();
    expect(await ctx.canGet('user/$uid/a.txt'), isFalse);
  });
}

void main() {
  group('sim', () {
    runUserFilesTests((rules) => StorageRulesSimTestContext(rules: rules));
  });
  // In an emulator test file (skipped without the firebase cli):
  // runUserFilesTests(
  //     (rules) => StorageRulesEmulatorTestContext.create(rules: rules));
}
```

## Common mistakes

* A signed in user listing a folder: `list` is its own method; a rule
  allowing `get` only refuses it, `read` allows both. To refuse the list,
  allow `get`: don't count on `read` under `/user/{uid}/{file}` (the emulator
  refuses the list there, the Firebase docs show an `allow list` under such a
  match, production was not checked).
* Leaving `update` out to protect a file: it can still be replaced, see
  "write once" above.
* Matching the full path: rules match under `/b/{bucket}/o`; do not repeat
  it in `match`.
* Testing on the simulator only: run the same suite on the emulator before
  a deploy (the evaluator replicates the engine, the emulator is the
  engine).
