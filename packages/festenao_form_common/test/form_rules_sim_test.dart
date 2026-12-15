import 'package:festenao_firebase/firestore_rules_test_runner.dart';
import 'package:festenao_form_common/festenao_form_common.dart';
import 'package:test/test.dart';

/// Where the forms are, seen through the rules of the festenao apps that
/// have a server: the definitions follow the project, the results are the
/// server's only.
void main() {
  const app = 'rt_form';
  const projectId = 'p1';
  const ref = FormRef(projectId: projectId, formId: 'f1');
  late String summaryPath;
  late String entryPath;
  late String entriesPath;
  late String sheetPath;
  late String spreadsheetLinkPath;
  var definitionPath =
      '${festenaoProjectFormRootDocument(app: app, projectId: projectId).path}'
      '/data/$formStoreName|${ref.formId}';

  late FirestoreRulesSimTestContext ctx;
  setUpAll(() async {
    ctx = await FirestoreRulesSimTestContext.create(
      rules: festenaoApiContextRules(),
    );
    var database = FormFirestoreDatabase(
      firestore: ctx.adminFirestore,
      app: app,
    );
    summaryPath = database.summaryRef(ref).path;
    entryPath = database.entryRef(ref, 'e1').path;
    entriesPath = database.entryCollection(ref).path;
    sheetPath = database.sheetRef(ref).path;
    spreadsheetLinkPath = database.spreadsheetLinkRef('s1').path;
  });
  tearDownAll(() async {
    await ctx.close();
  });

  /// The paths of the results, denied to whoever [ctx] acts as.
  Future<void> expectResultsDenied(String who) async {
    for (var path in [summaryPath, entryPath, sheetPath, spreadsheetLinkPath]) {
      await expectPermissionDenied(
        () => ctx.firestore.doc(path).get(),
        reason: '$who get $path',
      );
      await expectPermissionDenied(
        () => ctx.firestore.doc(path).set({'entryCount': 0}),
        reason: '$who set $path',
      );
      await expectPermissionDenied(
        () => ctx.firestore.doc(path).delete(),
        reason: '$who delete $path',
      );
    }
    await expectPermissionDenied(
      () => ctx.firestore.collection(entriesPath).get(),
      reason: '$who list $entriesPath',
    );
  }

  // The presets of an app with a server; the no-api one lets a client
  // create any entity and has no server to keep results.
  for (var preset in [
    'api_context',
    'standalone_context',
    'dartff',
    'full_api_context',
    'server_full_api',
  ]) {
    test('$preset: no client reads or writes the results', () async {
      await ctx.setRules(festenaoRulesPresets[preset]!());
      await ctx.signOut();
      var adminUid = await ctx.signInOrUp('admin-$preset@form.test');
      // An admin of the project, the project public: the most a client
      // gets.
      var access = {'admin': true, 'write': true, 'read': true};
      var admin = ctx.adminFirestore;
      await admin
          .doc(
            'app/$app/access/project/entity_id/$projectId/user_access/$adminUid',
          )
          .set(access);
      await admin
          .doc(
            'app/$app/access/project/user_id/$adminUid/entity_access/$projectId',
          )
          .set(access);
      await admin
          .doc(
            'app/$app/access/project/entity_id/$projectId/public_access/public',
          )
          .set({'read': true});
      await admin.doc('app/$app/project/$projectId').set({'name': 'p'});
      await admin.doc(definitionPath).set({'syncChangeId': 1});
      await admin.doc(summaryPath).set({'entryCount': 1});
      await admin.doc(entryPath).set({'uid': 'u1'});
      await admin.doc(sheetPath).set({'spreadsheetId': 's1'});
      await admin.doc(spreadsheetLinkPath).set({'projectId': projectId});

      await expectResultsDenied('admin');
      await ctx.signOut();
      await expectResultsDenied('signed out');
      await ctx.signInOrUp('stranger-$preset@form.test');
      await expectResultsDenied('stranger');

      // The definition is data of the project: its members read it, where
      // a client reads Firestore at all.
      await ctx.signOut();
      expect(await ctx.signInOrUp('admin-$preset@form.test'), adminUid);
      if (preset == 'full_api_context') {
        await expectPermissionDenied(
          () => ctx.firestore.doc(definitionPath).get(),
        );
      } else {
        expect((await ctx.firestore.doc(definitionPath).get()).exists, isTrue);
      }
      await expectResultsDenied('admin again');
    });
  }
}
