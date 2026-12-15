import 'package:festenao_common/festenao_server.dart'
    show FestenaoUserPlanHandler;
import 'package:festenao_common/firebase/firebase_memory.dart';
import 'package:festenao_support/festenao_firebase_menu.dart';
import 'package:test/test.dart';

void main() {
  test('an app admin as the servers check it, the legacy access kept, '
      'both revoked', () async {
    const app = 'test-app';
    var context = await festenaoInitFirebaseMemory();
    var appProject = FestenaoFbAppProject(
      appId: app,
      contextBuilder: () async => context,
    );
    // What the servers ask (the user plan, the app status, the forms).
    var userPlan = FestenaoUserPlanHandler(
      apps: [app],
      firestore: context.firestore,
    );
    expect(await userPlan.isAppAdmin(app, 'u1'), isFalse);

    await appProject.grantAppAdmin('u1', name: 'u1@test.local');
    expect(await userPlan.isAppAdmin(app, 'u1'), isTrue);
    var entityAccess = await appProject.getAppEntityUserAccess('u1');
    expect(entityAccess.admin.v, isTrue);
    expect(entityAccess.name.v, 'u1@test.local');
    // The legacy one, read by the tkcms access sign in.
    var access = await appProject.getAppUserAccess('u1');
    expect(access.admin.v, isTrue);
    expect(access.name.v, 'u1@test.local');

    await appProject.grantAppSuperAdmin('u1');
    expect(await userPlan.isAppAdmin(app, 'u1'), isTrue);
    expect(
      (await appProject.getAppEntityUserAccess('u1')).role.v,
      (await appProject.getAppUserAccess('u1')).role.v,
    );

    await appProject.revokeAppAccess('u1');
    expect(await userPlan.isAppAdmin(app, 'u1'), isFalse);
    expect((await appProject.getAppEntityUserAccess('u1')).exists, isFalse);
    expect((await appProject.getAppUserAccess('u1')).exists, isFalse);
  });
}
