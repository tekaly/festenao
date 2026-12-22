import 'package:festenao_admin_base_app/l10n/app_intl.dart';
import 'package:festenao_admin_base_app/screen/project_root_user_edit_screen.dart';
import 'package:festenao_admin_base_app/screen/project_root_user_edit_screen_bloc.dart';
import 'package:festenao_common/festenao_api.dart';
import 'package:festenao_common/firebase/firestore_database.dart';
import 'package:festenao_common/test/festenao_test_server_test_runner.dart';
import 'package:festenao_common/test/festenao_user_info_test_runner.dart';
import 'package:festenao_dashboard_base_app/screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tkcms_admin_app/audi/tkcms_audi.dart';
import 'package:tkcms_common/tkcms_firestore.dart';

/// The dashboard user edit screen filling a user from its account, through
/// the get-user-info command of the in memory festenao server.
void main() {
  late FestenaoTestServerContext context;
  late String entityId;
  late String memberUserId;
  late String strangerUserId;

  AdminProjectUserEditScreenBloc newBloc(String? userId, {bool api = true}) =>
      AdminProjectUserEditScreenBloc(
        param: AdminProjectUserEditScreenParam(
          projectId: entityId,
          userId: userId,
        ),
        entityAccess: context.fsDatabase.projectDb,
        apiService: api ? context.apiService : null,
      );

  setUpAll(() async {
    // The access of the member is from before the accounts were stored in
    // them: its admin still reads its account.
    context = await initFestenaoTestServerContextAllMemory(
      accountStoredSince: DateTime.utc(2100),
    );
    entityId = (await context.projectApiClient.createEntity(
      entity: FsProject()..name.v = 'Fill test',
    )).id;
    memberUserId = await festenaoLocalAuthCreateUser(
      context,
      email: 'camille.fill@festenao-test.local',
      displayName: 'Camille Martin',
      emailVerified: true,
    );
    strangerUserId = await festenaoLocalAuthCreateUser(
      context,
      email: 'ines.fill@festenao-test.local',
      displayName: 'Inès Dubois',
    );
    // The member reads the project, with no name nor email in its access
    // (written on the server side, as an admin would).
    var memberAccessRef = context.fsDatabase.projectDb.fsEntityUserAccessRef(
      entityId,
      memberUserId,
    );
    await memberAccessRef.set(
      context.ffContext.firestore,
      memberAccessRef.cv()
        ..read.v = true
        ..fixAccess(),
    );
  });
  tearDownAll(() async {
    await context.close();
  });

  group('bloc', () {
    test('no api service, no reader', () {
      expect(globalFestenaoApiServiceOrNull, isNull);
      var bloc = newBloc(memberUserId, api: false);
      expect(bloc.userInfoSupported, isFalse);
      expect(bloc.userInfoReader, isNull);
      bloc.dispose();
    });

    test('the project admin reads a member', () async {
      var bloc = newBloc(memberUserId);
      expect(bloc.userInfoSupported, isTrue);
      var info = await bloc.userInfoReader!(memberUserId);
      expect(info.name, 'Camille Martin');
      expect(info.email, 'camille.fill@festenao-test.local');
      bloc.dispose();
    });

    test('but not a user without access', () async {
      var bloc = newBloc(null);
      var name = TextEditingController(text: 'typed');
      var email = TextEditingController();
      var error = await festenaoFillUserFromAccount(
        reader: bloc.userInfoReader!,
        userId: strangerUserId,
        nameController: name,
        emailController: email,
      );
      expect(error?.code, festenaoFillUserErrorPermissionDenied);
      expect(name.text, 'typed');
      expect(email.text, isEmpty);
      bloc.dispose();
    });
  });

  group('screen', () {
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    Future<AdminProjectUserEditScreenBloc> pumpScreen(
      WidgetTester tester,
      String? userId,
    ) async {
      var bloc = newBloc(userId);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: festenaoAdminAppAllLocalizationsDelegates,
          supportedLocales: festenaoAdminAppSupportedLocales,
          home: BlocProvider<AdminProjectUserEditScreenBloc>(
            blocBuilder: () => bloc,
            child: const ProjectSdbUserEditScreen(),
          ),
        ),
      );
      await settle(tester);
      return bloc;
    }

    String fieldText(WidgetTester tester, String label) => tester
        .widget<TextField>(
          find.descendant(
            of: find.widgetWithText(TextFormField, label),
            matching: find.byType(TextField),
          ),
        )
        .controller!
        .text;

    AppLocalizations intlOf(WidgetTester tester) => festenaoAdminAppIntl(
      tester.element(find.byType(ProjectSdbUserEditScreen)),
    );

    testWidgets('an existing member is filled when it opens', (tester) async {
      await pumpScreen(tester, memberUserId);
      var intl = intlOf(tester);
      expect(find.text(intl.accessFillFromAccount), findsOneWidget);
      expect(fieldText(tester, intl.nameLabel), 'Camille Martin');
      expect(
        fieldText(tester, intl.emailLabel),
        'camille.fill@festenao-test.local',
      );
    });

    testWidgets('a role switch of the app sets the custom role', (
      tester,
    ) async {
      festenaoAddAccessRoleToggle(
        FestenaoAccessRoleToggle(
          role: 'volunteer',
          title: (_) => 'Volunteer',
          subtitle: (_) => 'Their own records only',
        ),
      );
      addTearDown(festenaoAccessRoleToggles.clear);
      await pumpScreen(tester, memberUserId);
      var intl = intlOf(tester);
      var toggle = find.widgetWithText(SwitchListTile, 'Volunteer');
      expect(find.text('Their own records only'), findsOneWidget);
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);

      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      expect(fieldText(tester, intl.accessCustomRole), 'volunteer');
      await tester.tap(toggle);
      await tester.pump();
      expect(fieldText(tester, intl.accessCustomRole), isEmpty);

      // Saved on the access, the member still reading.
      await tester.tap(toggle);
      await tester.pump();
      await tester.tap(find.byIcon(Icons.save));
      await settle(tester);
      var access = await tester.runAsync(
        () => context.fsDatabase.projectDb
            .fsEntityUserAccessRef(entityId, memberUserId)
            .get(context.ffContext.firestore),
      );
      expect(access?.role.v, 'volunteer');
      expect(access?.read.v, isTrue);
      expect(access?.write.v ?? false, isFalse);
    });

    testWidgets('the button reports a refusal', (tester) async {
      await pumpScreen(tester, null);
      var intl = intlOf(tester);
      await tester.enterText(
        find.widgetWithText(TextFormField, intl.accessUserId),
        strangerUserId,
      );
      await tester.tap(find.text(intl.accessFillFromAccount));
      await settle(tester);
      expect(find.text(intl.accessFillNotAllowed), findsOneWidget);
    });

    testWidgets('adding a user who has an access: warned', (tester) async {
      var projectDb = context.fsDatabase.projectDb;
      await tester.runAsync(
        () => projectDb.setEntityUserAccess(
          entityId: entityId,
          userId: memberUserId,
          userAccess: TkCmsEditedFsUserAccess()
            ..grantAdminAccess()
            ..name.v = 'Camille Martin',
        ),
      );
      Future<TkCmsFsUserAccess> access() async => (await tester.runAsync(
        () => projectDb
            .fsEntityUserAccessRef(entityId, memberUserId)
            .get(context.ffContext.firestore),
      ))!;
      await pumpScreen(tester, null);
      var intl = intlOf(tester);
      await tester.enterText(
        find.widgetWithText(TextFormField, intl.accessUserId),
        memberUserId,
      );
      await tester.tap(find.text(intl.accessRoleReader));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.save));
      await settle(tester);
      expect(
        find.text(intl.accessExisting('Camille Martin', intl.accessRoleAdmin)),
        findsOneWidget,
      );
      await tester.tap(find.text(intl.cancelButtonLabel));
      await settle(tester);
      expect((await access()).isAdmin, isTrue);

      await tester.tap(find.byIcon(Icons.save));
      await settle(tester);
      await tester.tap(
        find.widgetWithText(TextButton, intl.accessExistingChange),
      );
      await settle(tester);
      expect((await access()).isAdmin, isFalse);
      expect((await access()).isRead, isTrue);
    });
  });
}
