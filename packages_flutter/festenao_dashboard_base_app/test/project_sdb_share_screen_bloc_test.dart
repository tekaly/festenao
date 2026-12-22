import 'package:festenao_admin_base_app/l10n/app_intl.dart';
import 'package:festenao_admin_base_app/view/access_view.dart';
import 'package:festenao_common/festenao_api.dart';
import 'package:festenao_common/firebase/firestore_database.dart';
import 'package:festenao_common/test/festenao_test_server_test_runner.dart';
import 'package:festenao_common/test/festenao_user_info_test_runner.dart'
    show festenaoLocalAuthCreateUser;
import 'package:festenao_dashboard_base_app/screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tkcms_admin_app/audi/tkcms_audi.dart';
import 'package:tkcms_common/tkcms_auth.dart';
import 'package:tkcms_common/tkcms_firestore.dart';

/// The share screen bloc email invites, through the api of the in memory
/// festenao server (the context of the festenao_common api tests).
void main() {
  late FestenaoTestServerContext context;

  setUpAll(() async {
    context = await initFestenaoTestServerContextAllMemory();
    // What the apps do at start: the blocs read the identity from here. It
    // only sees the sign-ins that happen after it: sign the owner (already
    // signed in by the context) out and in again.
    var auth = context.clientContext.firebaseAuth!;
    globalTkCmsFbIdentityBloc = TkCmsFbIdentityBloc(auth: auth);
    var credentials = context.clientContext.credentials!;
    await auth.signOut();
    await auth.signInOrUpWithEmailAndPassword(
      email: credentials.email,
      password: credentials.password,
    );
    await globalTkCmsFbIdentityBloc.state.firstWhere(
      (state) => state.identity != null,
    );
  });
  tearDownAll(() async {
    await context.close();
  });

  test('email invites need an api service', () async {
    expect(globalFestenaoApiServiceOrNull, isNull);
    var bloc = ProjectSdbShareScreenBloc(
      projectId: 'no_api_project',
      entityAccess: context.fsDatabase.projectDb,
    );
    expect(bloc.emailInvitesSupported, isFalse);
    bloc.dispose();
  });

  test('email invites: send, list, revoke', () async {
    var entityId = (await context.projectApiClient.createEntity(
      entity: FsProject()..name.v = 'Share test',
    )).id;
    var bloc = ProjectSdbShareScreenBloc(
      projectId: entityId,
      entityAccess: context.fsDatabase.projectDb,
      apiService: context.apiService,
    );
    expect(bloc.emailInvitesSupported, isTrue);
    var state = await bloc.state.firstWhere((s) => s.project != null);
    expect(state.project!.name, 'Share test');
    expect(state.project!.isAdmin, isTrue);
    // Loaded once the admin knows the project: none yet.
    state = await bloc.state.firstWhere((s) => s.emailInvites != null);
    expect(state.emailInvites, isEmpty);
    expect(state.emailInvitesError, isNull);

    // Deliberately not normalized.
    var result = await bloc.createEmailInvite(
      email: ' Invited@Test.Local ',
      admin: false,
      write: true,
      read: true,
    );
    var inviteId = result.inviteId.v!;
    // The memory server has no mailer.
    expect(result.mailSent.v, isFalse);
    var invites = bloc.state.value.emailInvites!;
    expect(invites.map((e) => e.inviteId.v), [inviteId]);
    var invite = invites.single;
    expect(invite.email.v, 'invited@test.local');
    expect(invite.entityId.v, entityId);
    expect(invite.status.v, tkCmsEmailInviteStatusPending);
    expect(invite.isRead, isTrue);
    expect(invite.isWrite, isTrue);
    expect(invite.isAdmin, isFalse);

    // The same email again updates the pending invite.
    var inviteId2 = (await bloc.createEmailInvite(
      email: 'invited@test.local',
      admin: true,
      write: true,
      read: true,
    )).inviteId.v;
    expect(inviteId2, inviteId);
    invites = bloc.state.value.emailInvites!;
    expect(invites.length, 1);
    expect(invites.single.isAdmin, isTrue);

    await bloc.deleteEmailInvite(inviteId);
    expect(bloc.state.value.emailInvites, isEmpty);
    bloc.dispose();

    await context.projectApiClient.deleteEntity(entityId: entityId);
    await context.projectApiClient.purgeEntity(entityId: entityId);
  });
  test('add by email: right away with an account, else not found', () async {
    var entityId = (await context.projectApiClient.createEntity(
      entity: FsProject()..name.v = 'Add test',
    )).id;
    var userId = await festenaoLocalAuthCreateUser(
      context,
      email: 'added@test.local',
      displayName: 'Added User',
      emailVerified: true,
    );
    var bloc = ProjectSdbShareScreenBloc(
      projectId: entityId,
      entityAccess: context.fsDatabase.projectDb,
      apiService: context.apiService,
    );
    await bloc.state.firstWhere((s) => s.project != null);

    // An account: given right away, no invite.
    var result = await bloc.addUserByEmail(
      email: ' Added@Test.Local ',
      admin: false,
      write: true,
      read: true,
    );
    expect(result.userId.v, userId);
    // Its name is not told before it has an access.
    expect(result.name.v, isNull);
    expect(result.email.v, 'added@test.local');
    expect(result.isWrite, isTrue);
    expect(result.isAdmin, isFalse);
    expect(bloc.state.value.emailInvites ?? [], isEmpty);

    // No account: not found, the screen proposes the invite.
    try {
      await bloc.addUserByEmail(
        email: 'nobody@test.local',
        admin: false,
        write: false,
        read: true,
      );
      fail('should fail');
    } catch (e) {
      expect(festenaoApiIsNotFoundError(e), isTrue, reason: '$e');
    }
    bloc.dispose();

    await context.projectApiClient.deleteEntity(entityId: entityId);
    await context.projectApiClient.purgeEntity(entityId: entityId);
  });
  test('invite link: created and deleted through the api', () async {
    var entityId = (await context.projectApiClient.createEntity(
      entity: FsProject()..name.v = 'Link test',
    )).id;
    var bloc = ProjectSdbShareScreenBloc(
      projectId: entityId,
      entityAccess: context.fsDatabase.projectDb,
      apiService: context.apiService,
    );
    await bloc.state.firstWhere((s) => s.project != null);
    var inviteId = await bloc.createInvite(
      admin: false,
      write: false,
      read: true,
    );
    var fsDb = context.fsDatabase.projectDb;
    var state = await bloc.state.firstWhere((s) => s.inviteId == inviteId);
    expect(state.invite, isNotNull);
    await bloc.deleteInvite(inviteId);
    expect(bloc.state.value.inviteId, isNull);
    expect(
      (await fsDb.onInviteEntity(inviteId, entityId).first).exists,
      isFalse,
    );
    bloc.dispose();

    await context.projectApiClient.deleteEntity(entityId: entityId);
    await context.projectApiClient.purgeEntity(entityId: entityId);
  });

  testWidgets('add by email who has an access: warned, changed when asked', (
    tester,
  ) async {
    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    const email = 'known@test.local';
    var projectDb = context.fsDatabase.projectDb;
    late String entityId;
    late String userId;
    await tester.runAsync(() async {
      entityId = (await context.projectApiClient.createEntity(
        entity: FsProject()..name.v = 'Warn test',
      )).id;
      userId = await festenaoLocalAuthCreateUser(
        context,
        email: email,
        displayName: 'Known User',
        emailVerified: true,
      );
      await projectDb.setEntityUserAccess(
        entityId: entityId,
        userId: userId,
        userAccess: TkCmsFsUserAccess()
          ..grantAdminAccess()
          ..role.v = 'volunteer',
      );
    });
    Future<TkCmsFsUserAccess> access() async => (await tester.runAsync(
      () => projectDb
          .fsEntityUserAccessRef(entityId, userId)
          .get(projectDb.firestore),
    ))!;

    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: festenaoAdminAppAllLocalizationsDelegates,
        supportedLocales: festenaoAdminAppSupportedLocales,
        home: BlocProvider<ProjectSdbShareScreenBloc>(
          blocBuilder: () => ProjectSdbShareScreenBloc(
            projectId: entityId,
            entityAccess: projectDb,
            apiService: context.apiService,
          ),
          child: const ProjectSdbShareScreen(
            initialRole: AdminAccessRole.reader,
          ),
        ),
      ),
    );
    await settle();
    var intl = festenaoAdminAppIntl(
      tester.element(find.byType(ProjectSdbShareScreen)),
    );
    var warning = find.text(
      intl.accessExisting(
        'Known User',
        '${AdminAccessRole.admin.label(intl)} · volunteer',
      ),
    );
    Future<void> add() async {
      await tester.enterText(find.byType(TextField), email);
      await tester.tap(find.text(intl.projectEmailAddNow));
      await settle();
    }

    await add();
    expect(warning, findsOneWidget);
    await tester.tap(find.text(intl.cancelButtonLabel));
    await settle();
    expect((await access()).isAdmin, isTrue);

    await add();
    await tester.tap(
      find.widgetWithText(TextButton, intl.accessExistingChange),
    );
    await settle();
    expect((await access()).isAdmin, isFalse);
    expect((await access()).isRead, isTrue);
    expect((await access()).roles, ['volunteer']);
    await tester.pumpWidget(const SizedBox());
  });
}
