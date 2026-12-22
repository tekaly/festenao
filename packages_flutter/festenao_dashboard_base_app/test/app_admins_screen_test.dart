import 'package:festenao_admin_base_app/l10n/app_intl.dart';
import 'package:festenao_common/create_rights.dart';
import 'package:festenao_common/festenao_api.dart';
import 'package:festenao_common/publish_rights.dart';
import 'package:festenao_common/server/festeano_server_entity_handler.dart';
import 'package:festenao_common/test/festenao_test_server_test_runner.dart';
import 'package:festenao_common/test/festenao_user_info_test_runner.dart';
import 'package:festenao_dashboard_base_app/screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tkcms_common/tkcms_firestore.dart';

/// The app admins screen through the api of the in memory festenao server
/// (an app entity handler added, as a festenaoprv server has).
void main() {
  late FestenaoTestServerContext context;
  late Firestore firestore;
  late TkCmsFirestoreDatabaseServiceEntityAccess<TkCmsFsApp> appDb;
  late String app;
  late String ownerId;
  late String addedUserId;
  late String publisherId;
  late String creatorId;
  const addedEmail = 'added.admin@festenao-test.local';
  const invitedEmail = 'invited.admin@festenao-test.local';

  setUpAll(() async {
    context = await initFestenaoTestServerContextAllMemory();
    firestore = context.clientContext.firestore!;
    appDb = context.fsDatabase.appDb;
    app = context.fsDatabase.app;
    var server = context.serverApp!;
    server.moduleApiHandlers.add(
      FestenaoEntityHandler<TkCmsFsApp>(app: server, entityAccess: appDb),
    );
    ownerId = context.clientContext.firebaseAuth!.currentUser!.uid;
    // The app, the owner its super admin (no rules in memory).
    await appDb.fsEntityRef(app).set(firestore, TkCmsFsApp()..name.v = app);
    var ownerRef = appDb
        .fsEntityUserAccessRef(app, ownerId)
        .cast<TkCmsEditedFsUserAccess>();
    await ownerRef.set(
      firestore,
      ownerRef.cv()
        ..grantSuperAdminAccess()
        ..name.v = 'Owner',
    );
    addedUserId = await festenaoLocalAuthCreateUser(
      context,
      email: addedEmail,
      displayName: 'Added Admin',
      emailVerified: true,
    );
    publisherId = await festenaoLocalAuthCreateUser(
      context,
      email: 'publisher@festenao-test.local',
      displayName: 'Pia Publisher',
    );
    creatorId = await festenaoLocalAuthCreateUser(
      context,
      email: 'creator@festenao-test.local',
      displayName: 'Cleo Creator',
    );
  });
  tearDownAll(() async {
    await context.close();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<TkCmsFsUserAccess?> accessOf(
    WidgetTester tester,
    String userId,
  ) async {
    var access = await tester.runAsync(
      () => appDb.fsEntityUserAccessRef(app, userId).get(firestore),
    );
    return access!.exists ? access : null;
  }

  testWidgets('list, add by email, invite, remove', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: festenaoAdminAppAllLocalizationsDelegates,
        supportedLocales: festenaoAdminAppSupportedLocales,
        home: DashboardAppAdminsScreen(
          apiService: context.apiService,
          appEntityAccess: appDb,
          appId: app,
          firestore: firestore,
          userId: ownerId,
        ),
      ),
    );
    await settle(tester);
    var intl = festenaoAdminAppIntl(
      tester.element(find.byType(DashboardAppAdminsScreen)),
    );
    expect(find.text('Owner (${intl.appAdminsYou})'), findsOneWidget);
    expect(find.text(intl.appAdminsNone), findsOneWidget);

    // An account: made an admin right away.
    await tester.tap(find.text(intl.appAdminsAdd));
    await settle(tester);
    // The owner is a super admin: offered.
    expect(find.text(intl.appAdminsSuperAdmin), findsWidgets);
    await tester.enterText(find.byType(TextField), addedEmail);
    await tester.tap(find.text(intl.projectEmailAddNow));
    await settle(tester);
    var access = await accessOf(tester, addedUserId);
    expect(access!.isAdmin, isTrue);
    expect(access.hasSuperAdminRole, isFalse);
    expect(find.text('Added Admin'), findsOneWidget);

    // No account: invited once confirmed.
    await tester.tap(find.text(intl.appAdminsAdd));
    await settle(tester);
    await tester.enterText(find.byType(TextField), invitedEmail);
    await tester.tap(find.text(intl.projectEmailAddNow));
    await settle(tester);
    expect(find.text(intl.projectEmailNoAccount(invitedEmail)), findsOneWidget);
    await tester.tap(
      find.widgetWithText(TextButton, intl.projectEmailInviteSend),
    );
    await settle(tester);
    expect(find.text(invitedEmail), findsOneWidget);
    expect(find.text(intl.appAdminsNone), findsNothing);
    var invites = await tester.runAsync(
      () => FestenaoApiFsEntityClient<TkCmsFsApp>(
        apiService: context.apiService,
        entityAccess: appDb,
      ).listEntityEmailInvites(entityId: app),
    );
    expect(invites!.single.email.v, invitedEmail);
    expect(invites.single.isAdmin, isTrue);
    expect(invites.single.isSilent, isFalse);

    // The same one given the access at sign in instead.
    await tester.tap(find.text(intl.appAdminsAdd));
    await settle(tester);
    await tester.enterText(find.byType(TextField), invitedEmail);
    await tester.tap(find.text(intl.projectEmailAddNow));
    await settle(tester);
    await tester.tap(find.text(intl.projectEmailAtSignIn));
    await settle(tester);
    expect(find.text(invitedEmail), findsOneWidget);
    expect(
      find.text(
        '${intl.appAdminsAdmin} · ${intl.projectEmailInviteStatusAtSignIn}',
      ),
      findsOneWidget,
    );

    // The added admin removed.
    await tester.tap(find.byWidgetPredicate((w) => w is PopupMenuButton).first);
    await settle(tester);
    await tester.tap(find.text(intl.appAdminsRemove).last);
    await settle(tester);
    expect(
      find.text(intl.appAdminsRemoveConfirm('Added Admin')),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(TextButton, intl.appAdminsRemove));
    await settle(tester);
    expect(await accessOf(tester, addedUserId), isNull);
    expect(find.text('Added Admin'), findsNothing);
  });
  testWidgets('publishers, added by account id, withdrawn', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: festenaoAdminAppAllLocalizationsDelegates,
        supportedLocales: festenaoAdminAppSupportedLocales,
        home: DashboardAppAdminsScreen(
          apiService: context.apiService,
          appEntityAccess: appDb,
          appId: app,
          firestore: firestore,
          userId: ownerId,
          publishers: true,
          publishRightRequired: false,
        ),
      ),
    );
    await settle(tester);
    var intl = festenaoAdminAppIntl(
      tester.element(find.byType(DashboardAppAdminsScreen)),
    );
    expect(find.text(intl.appUsersPublishers), findsOneWidget);
    expect(find.byKey(const ValueKey('app_publish_open')), findsOneWidget);

    // A super admin makes an account a publisher, by its id.
    await tester.tap(find.text(intl.appAdminsAdd));
    await settle(tester);
    await tester.enterText(find.byType(TextField), publisherId);
    await tester.tap(find.text(intl.appUsersPublisher).last);
    await tester.pump();
    await tester.tap(find.text(intl.projectEmailAddNow));
    await settle(tester);
    expect(
      find.text(
        intl.entityAccessConfirmAdd(
          'Pia Publisher · publisher@festenao-test.local ($publisherId)',
          intl.appUsersPublisher,
        ),
      ),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(TextButton, intl.entityAccessGive));
    await settle(tester);
    var access = await accessOf(tester, publisherId);
    expect(access!.isAdmin, isFalse);
    expect(access.isRead, isTrue);
    expect(access.canPublish, isTrue);
    expect(find.byKey(ValueKey('app_publisher_$publisherId')), findsOneWidget);

    // Withdrawn: no access left.
    await tester.tap(find.byKey(ValueKey('app_publisher_menu_$publisherId')));
    await settle(tester);
    await tester.tap(find.text(intl.appUsersPublishWithdraw).last);
    await settle(tester);
    await tester.tap(
      find.widgetWithText(TextButton, intl.appUsersPublishWithdraw),
    );
    await settle(tester);
    expect(await accessOf(tester, publisherId), isNull);
    expect(find.byKey(ValueKey('app_publisher_$publisherId')), findsNothing);
  });
  testWidgets('creators, any role kept when withdrawn', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: festenaoAdminAppAllLocalizationsDelegates,
        supportedLocales: festenaoAdminAppSupportedLocales,
        home: DashboardAppAdminsScreen(
          apiService: context.apiService,
          appEntityAccess: appDb,
          appId: app,
          firestore: firestore,
          userId: ownerId,
          publishers: true,
          creators: true,
        ),
      ),
    );
    await settle(tester);
    var intl = festenaoAdminAppIntl(
      tester.element(find.byType(DashboardAppAdminsScreen)),
    );
    expect(find.text(intl.appUsersCreators), findsOneWidget);
    expect(find.byKey(const ValueKey('app_creators')), findsOneWidget);

    // Given the create right, by its id.
    await tester.tap(find.text(intl.appAdminsAdd));
    await settle(tester);
    await tester.enterText(find.byType(TextField), creatorId);
    await tester.tap(find.text(intl.appUsersCreator).last);
    await tester.pump();
    await tester.tap(find.text(intl.projectEmailAddNow));
    await settle(tester);
    await tester.tap(find.widgetWithText(TextButton, intl.entityAccessGive));
    await settle(tester);
    var access = await accessOf(tester, creatorId);
    expect(access!.isAdmin, isFalse);
    expect(access.isRead, isTrue);
    expect(access.canCreateEntities, isTrue);
    expect(access.canPublish, isFalse);
    expect(find.byKey(ValueKey('app_creator_$creatorId')), findsOneWidget);

    // A publisher too: listed in both sections.
    await tester.runAsync(() async {
      var ref = appDb
          .fsEntityUserAccessRef(app, creatorId)
          .cast<TkCmsEditedFsUserAccess>();
      var current = await ref.get(firestore);
      await ref.set(
        firestore,
        current..role.v = '$festenaoCreateRole,$festenaoPublishRole',
      );
    });
    await tester.tap(find.byIcon(Icons.refresh));
    await settle(tester);
    expect(find.byKey(ValueKey('app_creator_$creatorId')), findsOneWidget);
    expect(find.byKey(ValueKey('app_publisher_$creatorId')), findsOneWidget);

    // Creating withdrawn: still a publisher.
    await tester.tap(find.byKey(ValueKey('app_creator_menu_$creatorId')));
    await settle(tester);
    await tester.tap(find.text(intl.appUsersCreateWithdraw).last);
    await settle(tester);
    expect(
      find.text(intl.appUsersCreateWithdrawConfirm('Cleo Creator')),
      findsOneWidget,
    );
    await tester.tap(
      find.widgetWithText(TextButton, intl.appUsersCreateWithdraw),
    );
    await settle(tester);
    access = await accessOf(tester, creatorId);
    expect(access!.canCreateEntities, isFalse);
    expect(access.canPublish, isTrue);
    expect(find.byKey(ValueKey('app_creator_$creatorId')), findsNothing);
    expect(find.byKey(ValueKey('app_publisher_$creatorId')), findsOneWidget);
  });
  testWidgets('a person who has an access: warned, changed when asked', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() async {
      await appDb.setEntityUserAccess(
        entityId: app,
        userId: addedUserId,
        userAccess: TkCmsEditedFsUserAccess()
          ..grantAdminAccess()
          ..name.v = 'Added Admin',
      );
      await appDb.setEntityUserAccess(
        entityId: app,
        userId: publisherId,
        userAccess: TkCmsEditedFsUserAccess()
          ..read.v = true
          ..role.v = festenaoPublishRole
          ..name.v = 'Pia Publisher'
          ..fixAccess(),
      );
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: festenaoAdminAppAllLocalizationsDelegates,
        supportedLocales: festenaoAdminAppSupportedLocales,
        home: DashboardAppAdminsScreen(
          apiService: context.apiService,
          appEntityAccess: appDb,
          appId: app,
          firestore: firestore,
          userId: ownerId,
          publishers: true,
          creators: true,
        ),
      ),
    );
    await settle(tester);
    var intl = festenaoAdminAppIntl(
      tester.element(find.byType(DashboardAppAdminsScreen)),
    );
    Future<void> add(String input, String role) async {
      await tester.tap(find.text(intl.appAdminsAdd));
      await settle(tester);
      await tester.enterText(find.byType(TextField), input);
      await tester.tap(find.text(role).last);
      await tester.pump();
      await tester.tap(find.text(intl.projectEmailAddNow));
      await settle(tester);
    }

    // An admin added as a publisher: still an admin once cancelled.
    await add(addedEmail, intl.appUsersPublisher);
    expect(
      find.text(intl.accessExisting('Added Admin', intl.appAdminsAdmin)),
      findsOneWidget,
    );
    expect(
      find.text(intl.accessExistingChangeInformation(intl.appUsersPublisher)),
      findsOneWidget,
    );
    await tester.tap(find.text(intl.cancelButtonLabel));
    await settle(tester);
    expect((await accessOf(tester, addedUserId))!.isAdmin, isTrue);

    // A publisher made a creator too, by account id: both roles.
    await add(publisherId, intl.appUsersCreator);
    expect(
      find.text(intl.accessExisting('Pia Publisher', intl.appUsersPublisher)),
      findsOneWidget,
    );
    expect(
      find.text(
        intl.accessExistingChangeInformation(
          '${intl.appUsersPublisher}, ${intl.appUsersCreator}',
        ),
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.widgetWithText(TextButton, intl.accessExistingChange),
    );
    await settle(tester);
    var access = (await accessOf(tester, publisherId))!;
    expect(access.canPublish, isTrue);
    expect(access.canCreateEntities, isTrue);
    expect(access.isAdmin, isFalse);
  });
}
