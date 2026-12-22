import 'package:festenao_firebase/storage_rules_test_runner.dart';
import 'package:test/test.dart';

import 'storage_rules_suite.dart';

class _Documents implements RulesDocumentReader {
  final Map<String, Map<String, Object?>> documents;

  _Documents(this.documents);

  @override
  Future<Map<String, Object?>?> read(String path) async => documents[path];
}

void main() {
  group('sample', () {
    runSampleStorageRulesTests(
      (rules) => StorageRulesSimTestContext(rules: rules),
    );
  });

  test('update: the metadata only, a method of its own', () async {
    var rules = StorageRules();
    rules.match('/created/{file}', (m) {
      m.allow([RulesMethod.create], true);
    });
    rules.match('/updated/{file}', (m) {
      m.allow([RulesMethod.update], true);
    });
    var evaluator = StorageRulesEvaluator(rules);
    Future<bool> allowed(RulesMethod method, String name) async {
      var object = StorageRulesObject(name: name);
      return (await evaluator.evaluate(
        StorageRulesRequest(
          method: method,
          name: name,
          auth: null,
          resource: object,
          requestResource: object,
        ),
      )).allowed;
    }

    expect(await allowed(RulesMethod.create, 'created/a'), isTrue);
    expect(await allowed(RulesMethod.update, 'created/a'), isFalse);
    expect(await allowed(RulesMethod.create, 'updated/a'), isFalse);
    expect(await allowed(RulesMethod.update, 'updated/a'), isTrue);
    // Allowing update alone lets nobody replace a file.
    var context = StorageRulesSimTestContext(rules: rules);
    await context.seed('updated/a');
    expect(await context.canUpdate('updated/a'), isFalse);
  });

  test('text', () {
    var text = sampleStorageRules().toRulesText();
    expect(text, startsWith("rules_version = '2';\n"));
    expect(
      text,
      contains('service firebase.storage {\n  match /b/{bucket}/o {'),
    );
    expect(
      text,
      contains(
        'allow create, update: if signedIn() && request.auth.uid == userId '
        '&& request.resource.size <= 1024 '
        "&& request.resource.contentType.matches('image/.*');",
      ),
    );
    expect(
      firestoreGet(firestoreDocPath(['app', storageBucket, 'x'])).toRulesText(),
      r'firestore.get(/databases/(default)/documents/app/$(bucket)/x)',
    );
  });

  group('firestore.get', () {
    StorageRules rules() {
      var rules = StorageRules();
      rules.match('/app/{app}/member/{path=**}', (m) {
        m.allow(
          [RulesMethod.read],
          firestoreGet(
            firestoreDocPath(['app', m.v('app'), 'member', requestAuthUid]),
          ).data.get('read', false).eq(true),
        );
      });
      rules.match('/three/{path=**}', (m) {
        m.allow(
          [RulesMethod.read],
          firestoreExists(firestoreDocPath(['d/a'])) &
              firestoreExists(firestoreDocPath(['d/b'])) &
              firestoreExists(firestoreDocPath(['d/c'])),
        );
      });
      return rules;
    }

    var firestore = _Documents({
      'app/a/member/u1': {'read': true},
      'app/a/member/u2': {'read': false},
      'd/a': {},
      'd/b': {},
      'd/c': {},
    });
    var evaluator = StorageRulesEvaluator(rules());

    Future<bool> canGet(String name, String uid) async =>
        (await evaluator.evaluate(
          StorageRulesRequest(
            method: RulesMethod.get,
            name: name,
            auth: FirestoreRulesAuth(uid: uid),
          ),
          firestore: firestore,
        )).allowed;

    test('reads a document of the default database', () async {
      expect(await canGet('app/a/member/f.png', 'u1'), isTrue);
      expect(await canGet('app/a/member/f.png', 'u2'), isFalse);
      expect(await canGet('app/a/member/f.png', 'u3'), isFalse);
    });

    test('two documents at most', () async {
      var decision = await evaluator.evaluate(
        StorageRulesRequest(
          method: RulesMethod.get,
          name: 'three/f',
          auth: FirestoreRulesAuth(uid: 'u1'),
        ),
        firestore: firestore,
      );
      expect(decision.allowed, isFalse);
      expect(decision.trace.single, contains('Too many document access calls'));
    });

    test('no reader: denied', () async {
      var decision = await evaluator.evaluate(
        StorageRulesRequest(
          method: RulesMethod.get,
          name: 'app/a/member/f.png',
          auth: FirestoreRulesAuth(uid: 'u1'),
        ),
      );
      expect(decision.allowed, isFalse);
    });
  });
}
