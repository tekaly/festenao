# Reading a user's account information (`get-user-info`)

An admin editing an access fills the name and the email of the user from its
account instead of typing them.

- Command: `festenaoEntityGetUserInfoCommand(entityType)`
  (`<entity>/get-user-info`), client
  `FestenaoApiFsEntityClient.getEntityUserInfo(entityId:, userId:)`.
- Result (`FsCmsEntityGetUserInfoApiResult`): `userId`, `name` (the display
  name), `email`, `emailVerified`, `disabled`, `hasAccess` (an access row on
  the entity exists).
- Rights, checked by the server handler
  (`FestenaoEntityHandler.onGetUserInfoCommand`):
  - an app admin (`access/app/entity_id/<app>/user_access/<uid>` admin) reads
    any user;
  - an admin of the entity reads only the users that have an access to it (an
    unknown or foreign user gives the same `permission-denied`) and, of them,
    only the name and the email stored in that access: an admin can give an
    access to any user id, without asking them, and that must not tell who
    they are. `emailVerified` and `disabled` are not answered then;
  - anyone with an access to the entity as its admin reads its own account;
  - a reader, a writer, a stranger or a signed out caller: refused.
  - `not-found` for an unknown user (app admin only), `invalid-argument` for
    a missing or empty `entityId` or `userId`.
- What an access holds: the server stores the name and the email of the
  account when its user joins (creates the entity, accepts an invite), and
  when an app admin gives the access. Given by an admin of the entity by
  email: that email only; by user id: nothing, the lists show the id.
- The accesses created before the servers did so
  (`FestenaoEntityHandlerOptions.accountStoredSince`, the end of 2026 by
  default: `festenaoAccountStoredSinceDefault`) are still read from the
  account. The date compared is the creation time of the document given by
  Firestore: an admin of the entity can write anything in an access, but not
  that.
- Admin app: `AdminProjectUserEditScreen` shows *Fill from the account* under
  the user id when the secured api is there (`globalFestenaoApiServiceOrNull`),
  and fills an existing access missing its name or email when it opens
  (keeping what is typed, quietly).
- Dashboard: `ProjectSdbUserEditScreen` does the same (*Remplir depuis le
  compte*, French messages), on the bloc of the admin app, whose
  `userInfoReader` uses the secured api of the dashboard providers
  (`emailInviteApiServiceProvider`, passed by `goToProjectSdbUserEditScreen`)
  or the global one.
- Shared: `festenaoFillUserFromAccount` (fills the two fields, returns the
  error code for each screen to word), `FestenaoUserInfoReader`,
  `AdminProjectUserEditScreenBloc.userInfoReader` (optional `apiService`).
- Tests: `festenao_common/lib/test/festenao_user_info_test_runner.dart` (on
  the in memory server: `test/festenao_user_info_test.dart`), the admin form
  in `festenao_admin_base_app/test/user_edit_fill_from_account_test.dart`,
  the dashboard bloc and screen end to end on the in memory server in
  `festenao_dashboard_base_app/test/project_sdb_user_edit_screen_test.dart`.
