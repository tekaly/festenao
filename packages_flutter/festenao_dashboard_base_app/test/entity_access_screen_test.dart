import 'package:festenao_admin_base_app/l10n/app_intl.dart';
import 'package:festenao_admin_base_app/view/access_view.dart';
import 'package:festenao_common/festenao_api.dart';
import 'package:festenao_common/firebase/firestore_database.dart'
    show FsProject;
import 'package:festenao_common/test/festenao_test_server_test_runner.dart';
import 'package:festenao_common/test/festenao_user_info_test_runner.dart';
import 'package:festenao_dashboard_base_app/screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tkcms_common/tkcms_firestore.dart';

/// The access screen of a project through the api of the in memory
/// festenao server: the people (their account read when their access has
/// no name), added by email or account id, a role changed, removed, an
/// email without an account invited.
void main() {
  late FestenaoTestServerContext context;
  late Firestore firestore;
  late TkCmsFirestoreDatabaseServiceEntityAccess<FsProject> projectDb;
  late String ownerId;
  late String readerId;
  late String editorId;
  late String byIdUserId;
  const projectId = 'access_blog';
  const editorEmail = 'editor@festenao-test.local';
  const invitedEmail = 'invited@festenao-test.local';

  setUpAll(() async {
    context = await initFestenaoTestServerContextAllMemory();
    firestore = context.clientContext.firestore!;
    projectDb = context.fsDatabase.projectDb;
    ownerId = context.clientContext.firebaseAuth!.currentUser!.uid;
    readerId = await festenaoLocalAuthCreateUser(
      context,
      email: 'reader@festenao-test.local',
      displayName: 'Rita Reader',
    );
    editorId = await festenaoLocalAuthCreateUser(
      context,
      email: editorEmail,
      displayName: 'Eddy Editor',
      emailVerified: true,
    );
    byIdUserId = await festenaoLocalAuthCreateUser(
      context,
      email: 'byid@festenao-test.local',
      displayName: 'Ida Byid',
    );
    // The project, its owner admin, a reader whose access has no name nor
    // email (no rules in memory).
    await projectDb
        .fsEntityRef(projectId)
        .set(firestore, FsProject()..name.v = 'Tekartik blog');
    var ownerRef = projectDb
        .fsEntityUserAccessRef(projectId, ownerId)
        .cast<TkCmsEditedFsUserAccess>();
    await ownerRef.set(
      firestore,
      ownerRef.cv()
        ..grantAdminAccess()
        ..name.v = 'Owner',
    );
    var readerRef = projectDb.fsEntityUserAccessRef(projectId, readerId);
    await readerRef.set(
      firestore,
      readerRef.cv()
        ..read.v = true
        ..fixAccess(),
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
      () => projectDb.fsEntityUserAccessRef(projectId, userId).get(firestore),
    );
    return access!.exists ? access : null;
  }

  var launched = <Uri>[];

  Future<AppLocalizations> open(
    WidgetTester tester, {
    bool userIsAppAdmin = false,
  }) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: festenaoAdminAppAllLocalizationsDelegates,
        supportedLocales: festenaoAdminAppSupportedLocales,
        home: DashboardEntityAccessScreen(
          apiService: context.apiService,
          entityAccess: projectDb,
          entityId: projectId,
          userId: ownerId,
          appUri: Uri.parse('https://admin.festenao-test.local/'),
          launchUri: launched.add,
          userIsAppAdmin: userIsAppAdmin,
        ),
      ),
    );
    await settle(tester);
    return festenaoAdminAppIntl(
      tester.element(find.byType(DashboardEntityAccessScreen)),
    );
  }

  Future<void> add(
    WidgetTester tester,
    AppLocalizations intl,
    String input,
    AdminAccessRole role,
  ) async {
    await tester.tap(find.byKey(const ValueKey('entity_access_add')));
    await settle(tester);
    await tester.enterText(
      find.byKey(const ValueKey('entity_access_add_input')),
      input,
    );
    await tester.tap(find.text(role.label(intl)).last);
    await tester.pump();
    await tester.tap(find.text(intl.projectEmailAddNow));
    await settle(tester);
  }

  Future<void> menu(WidgetTester tester, String userId, String label) async {
    await tester.tap(find.byKey(ValueKey('entity_access_menu_$userId')));
    await settle(tester);
    // The menu item, not its text (its center is not hit).
    await tester.tap(
      find
          .ancestor(
            of: find.text(label).last,
            matching: find.byWidgetPredicate((w) => w is PopupMenuEntry),
          )
          .first,
    );
    await settle(tester);
  }

  testWidgets('the people: read, added by email and id, changed, removed', (
    tester,
  ) async {
    var intl = await open(tester);
    // The name of the project read, the owner, the reader whose access says
    // no name: its account is not told, its id is.
    expect(find.text('Tekartik blog'), findsOneWidget);
    expect(find.text('Owner (${intl.appAdminsYou})'), findsOneWidget);
    expect(find.text('Rita Reader'), findsNothing);
    expect(find.text(readerId), findsOneWidget);
    expect(find.text(intl.appAdminsNone), findsOneWidget);

    // An email with an account: given the role right away.
    await add(tester, intl, editorEmail, AdminAccessRole.editor);
    var editor = await accessOf(tester, editorId);
    expect(editor!.isWrite, isTrue);
    expect(editor.isAdmin, isFalse);
    expect(find.text('Eddy Editor'), findsNothing);
    expect(find.text(editorEmail), findsOneWidget);

    // An account id: confirmed (not readable by a project admin before),
    // then an admin.
    await add(tester, intl, byIdUserId, AdminAccessRole.admin);
    expect(
      find.text(
        intl.entityAccessConfirmAdd(
          byIdUserId,
          AdminAccessRole.admin.label(intl),
        ),
      ),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(TextButton, intl.entityAccessGive));
    await settle(tester);
    expect((await accessOf(tester, byIdUserId))!.isAdmin, isTrue);
    expect(find.text('Ida Byid'), findsNothing);
    expect(find.text(byIdUserId), findsOneWidget);

    // An unknown id: nothing given.
    await add(tester, intl, 'no_such_user', AdminAccessRole.reader);
    await tester.tap(find.widgetWithText(TextButton, intl.entityAccessGive));
    await settle(tester);
    expect(find.text(intl.entityAccessNoAccountId('no_such_user')), findsOne);
    expect(await accessOf(tester, 'no_such_user'), isNull);

    // The reader made an editor, the editor removed.
    await menu(tester, readerId, AdminAccessRole.editor.label(intl));
    expect((await accessOf(tester, readerId))!.isWrite, isTrue);
    await menu(tester, editorId, intl.entityAccessRemove);
    expect(
      find.text(intl.entityAccessRemoveConfirm(editorEmail)),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(TextButton, intl.entityAccessRemove));
    await settle(tester);
    expect(await accessOf(tester, editorId), isNull);
    expect(find.text(editorEmail), findsNothing);
  });

  testWidgets('an email without an account given its access at sign in', (
    tester,
  ) async {
    // For an app admin only, the server refuses it to the others.
    var intl = await open(tester);
    await add(tester, intl, invitedEmail, AdminAccessRole.editor);
    expect(find.text(intl.projectEmailNoAccount(invitedEmail)), findsOneWidget);
    expect(find.text(intl.projectEmailAtSignIn), findsNothing);
    expect(find.text(intl.projectEmailAtSignInInformation), findsNothing);
    await tester.pumpWidget(const SizedBox());

    var appAdminRef = context.fsDatabase.appDb.fsEntityUserAccessRef(
      context.fsDatabase.app,
      ownerId,
    );
    await tester.runAsync(
      () => appAdminRef.set(firestore, appAdminRef.cv()..grantAdminAccess()),
    );
    intl = await open(tester, userIsAppAdmin: true);
    await add(tester, intl, invitedEmail, AdminAccessRole.editor);
    await tester.tap(find.text(intl.projectEmailAtSignIn));
    await settle(tester);
    // No message to send, now or from its row.
    expect(find.text(intl.entityAccessInviteSavedTitle), findsNothing);
    expect(find.text(invitedEmail), findsOneWidget);
    expect(find.text(intl.projectEmailInviteStatusAtSignIn), findsOneWidget);
    expect(find.byTooltip(intl.entityAccessSendInvite), findsNothing);
    await tester.tap(find.byTooltip(intl.projectEmailInviteRevoke));
    await settle(tester);
    await tester.tap(
      find.widgetWithText(TextButton, intl.projectEmailInviteRevoke),
    );
    await settle(tester);
    expect(find.text(invitedEmail), findsNothing);
  });

  testWidgets('an email without an account invited, its message sent', (
    tester,
  ) async {
    var intl = await open(tester);
    await add(tester, intl, invitedEmail, AdminAccessRole.editor);
    expect(find.text(intl.projectEmailNoAccount(invitedEmail)), findsOne);
    await tester.tap(
      find.widgetWithText(TextButton, intl.projectEmailInviteSend),
    );
    await settle(tester);
    // No mail sent by the server: the message to send.
    expect(find.text(intl.entityAccessInviteSavedInfo(invitedEmail)), findsOne);
    await tester.tap(find.text(intl.entityAccessOpenMail));
    await tester.pump();
    var mail = launched.single;
    expect(mail.scheme, 'mailto');
    expect(mail.path, invitedEmail);
    var body = mail.queryParameters['body']!;
    expect(body, contains('Tekartik blog'));
    expect(body, contains(invitedEmail));
    expect(body, contains('https://admin.festenao-test.local/'));
    expect(mail.query, isNot(contains('+')));
    await tester.tap(find.text('Close'));
    await settle(tester);

    // Pending, then revoked.
    expect(find.text(invitedEmail), findsOneWidget);
    var invites = await tester.runAsync(
      () => FestenaoApiFsEntityClient<FsProject>(
        apiService: context.apiService,
        entityAccess: projectDb,
      ).listEntityEmailInvites(entityId: projectId),
    );
    expect(invites!.single.email.v, invitedEmail);
    expect(invites.single.isWrite, isTrue);
    await tester.tap(find.byTooltip(intl.projectEmailInviteRevoke));
    await settle(tester);
    await tester.tap(
      find.widgetWithText(TextButton, intl.projectEmailInviteRevoke),
    );
    await settle(tester);
    expect(find.text(invitedEmail), findsNothing);
    expect(find.text(intl.appAdminsNone), findsOneWidget);
  });

  testWidgets('a person who has an access: warned, changed when asked', (
    tester,
  ) async {
    await tester.runAsync(
      () => projectDb.setEntityUserAccess(
        entityId: projectId,
        userId: editorId,
        userAccess: TkCmsEditedFsUserAccess()
          ..grantAdminAccess()
          ..role.v = 'volunteer'
          ..name.v = 'Eddy Editor',
      ),
    );
    var intl = await open(tester);
    var admin = AdminAccessRole.admin.label(intl);
    var reader = AdminAccessRole.reader.label(intl);
    var warning = intl.accessExisting('Eddy Editor', '$admin · volunteer');
    var change = find.widgetWithText(TextButton, intl.accessExistingChange);

    // By email, cancelled: still an admin.
    await add(tester, intl, editorEmail, AdminAccessRole.reader);
    expect(find.text(warning), findsOneWidget);
    expect(
      find.text(intl.accessExistingChangeInformation('$reader · volunteer')),
      findsOneWidget,
    );
    await tester.tap(find.text(intl.cancelButtonLabel));
    await settle(tester);
    expect((await accessOf(tester, editorId))!.isAdmin, isTrue);

    // The role they have: said, nothing to change.
    await add(tester, intl, editorEmail, AdminAccessRole.admin);
    expect(find.text(warning), findsOneWidget);
    expect(change, findsNothing);

    // By account id, changed: the app role kept, no other question.
    await add(tester, intl, editorId, AdminAccessRole.reader);
    expect(find.text(intl.entityAccessGive), findsNothing);
    await tester.tap(change);
    await settle(tester);
    var access = (await accessOf(tester, editorId))!;
    expect(access.isAdmin, isFalse);
    expect(access.isRead, isTrue);
    expect(access.roles, ['volunteer']);
  });
}
