# Invite by email

Design note for adding *invite by email* next to the existing *invite by link*
(`TkCmsFsInviteEntity`).

**Silent invites (2026-12-22).** `silent: true` on the create command gives
an access to an email whose account does not exist yet, without anything to
accept: no mail is sent, and the access is applied when the person signs in.

- **Who**: a global app admin only (`permission-denied` for an admin of the
  entity, `_requireSilentInviteRight`), since it puts someone in an entity
  without asking them. For the `app` entity itself, an admin of that app.
  Users allowed by an app admin may come later, with a role of the app access
  as `festenaoCreateRole`.
- **When**: the check command every app calls at the sign in applies them
  first, for a verified email (§3.2 holds), and returns them in
  `acceptedInvites`; an app built before them benefits without a change. In
  tkcms: `createEmailInviteEntity(silent:)`, `acceptSilentEmailInvites`.
- **Kept until used or revoked**: they do not expire (§10), and are listed as
  the others, with their own status text.
- **UI**: adding an email without an account asks what to do, "Invite" or
  "Give it at sign in"; the second one shows for an app admin only
  (`userIsAppAdmin` of `DashboardEntityAccessScreen` and
  `ProjectSdbShareScreen`, always in `DashboardAppAdminsScreen` and the admin
  console).

**Status (2026-10-01).** Phase 1 of §13 (the §5 models, the §6 access layer,
the §10 cron sweep) is in tkcms `a2b4f68`, tested on the memory firestore
(`tkcms_firestore_database_entity_user_access_test.dart`). Phase 2 (the §7
commands, the handler, the §8 client) is written in festenao_common (api,
handler, client, `TkCmsFsEmailInvite<FsProject>` registered), tested on the
memory server by `festenao_email_invite_test_runner.dart` (six tests, the
invitee ones need a verified email, which the local sembast auth gives through
its admin `createUser`; on the emulator they are skipped until a hook exists).
Phase 3 (the §9 rules denial test, the §11 inviter UI) is written too:
`festenao_common/lib/test/email_invite_rules_test_runner.dart`, run by the
dartff emulator full test (green on the emulator: the entity admin, a stranger
and the invitee are refused get, both queries, update, set, create and delete;
not in festenao_noff, which is outside the pub workspace), and the email
invite section of `ProjectSdbShareScreen` (festenao_dashboard_base_app): an
email field and a send button using the role chosen at the top of the screen
(the same choice serves the invite link, since 2026-10-25), the list of the
invites sent with their status and a revoke action, shown to an admin when
the bloc has a secured api (`ProjectSdbShareScreenBloc.apiService`, the
festenao global one by default, hidden otherwise: standalone), the
`projectEmailInvite*` strings in festenao_admin_base_app, a bloc test on the
memory server. On the way: `FestenaoApiFsEntityClient` registers the api
builders for its own entity type (the bloc client is typed on the base
entity), and the REST firestore `updateDocument` surfaces a
`FirestoreException` like the other operations (firebase_rest.dart).
Phase 4 (the §11 invitee side) is written too, in festenao_dashboard_base_app:
`rpdPendingEmailInvitesProvider` (`RpdPendingEmailInvites`, a riverpod
notifier) calls `check-email-invites` on every identity change, that is on
the app start and after each sign in and out, and on demand, through
`emailInviteApiServiceProvider` (the festenao global api by default, an app
overrides it) on the entity of `currentEntityAccessProvider`;
`PendingEmailInvitesView` lists the pending invites with accept and decline
(confirmation dialogs, `pendingEmailInvite*` strings) and shows nothing
otherwise; it sits on the dashboard home page and on top of the projects
list. The unverified email case is not surfaced (the server lists nothing
then, the state carries `emailVerified` for an app that wants a hint). Tests:
the provider on the memory server, the view with a fake notifier.

Apps (2026-10-01): the festenaoprv dashboard has it through the global
festenao api. playelio is wired: its server routes the six
`entity/playlist/*-email-invite*` commands to a `FestenaoEntityHandler` of
the playlist entity (next to `set-public`, no app admin there), its share
screen passes the playelio api, its root container overrides
`emailInviteApiServiceProvider` and `currentEntityAccessProvider`, the
pending invites sit on top of its playlists list (an accepted playlist shows
up through its live mirror of the access list); server, app and rules
simulator tests. On the way the tkcms access service registers the generic
invite documents of its own entity type. songbookelio cannot be wired: it has
no server at all (firestore rules and hosting only, its invites are client
side transactions) and the email invites are api only by design (§3.1); it
keeps the link invites, and the songbook feature lands in playelio per the
dev plan.

Mail (2026-10-01, the §14 "notification" question): the create command
sends the invite mail when the handler has a mailer
(`FestenaoEntityHandlerOptions.emailInviteMailer`, a
`FestenaoEmailInviteMailer` of `festenao_common/server/festenao_email_invite_mailer.dart`):
`FestenaoMailServiceEmailInviteMailer` writes the subject and text
(`festenaoEmailInviteMailMessage`, French by default or English, the app
name, the app url to open, the entity, the access, the inviter's name) and
sends through any `tekartik_mail` `MailService`; the result carries
`mailSent` (false when the app has no mailer or when it failed: the invite
exists either way, the share screen then says "saved" instead of "sent").
The memory server test uses a `MemoryMailService`. The test server app and
the dartff `FfApp` built on it expose `projectEmailInviteMailer.mailer`; the
playelio server takes `emailInviteMailer:`. What is left is deployment
configuration: in each functions entry point (festenao_dartff and
festenaoprv_firebase `functions/bin/server.dart`, the playelio functions),
set a mailer on the tkmail AWS SES service
(`TkmailAwsSesMailService(client: TkmailClientAwsSesProd(), options:
TkmailAwsSesMailServiceOptions(region:, credentials:
TkmailAwsSesCredentials(accessKeyId:, secretAccessKey:)))` of
`package:tkmail_api/mail_api_aws_ses.dart`, a git dependency of the
functions package) with the SES credentials from the function configuration
and a sender address SES is verified for; the contaktly service of tkmail
cannot be used, it fixes the recipient (a contact form relay).
Not done: the pending list on the users screen.

Since 2026-11-24: `set-user-access` (`festenaoEntitySetUserAccessCommand`)
gives a user an access by email right away when the email has an account that
verified it, `not-found` otherwise, with the same answer for an unknown email
and an unverified one (2026-12-22: anyone can open an account with someone
else's email); the share screen then sends an email invite, *Add now*. The
name of the account is answered and stored only for an app admin or an
account that had an access already; `super_admin` is granted only by a holder
or an app super admin.
Since 2026-12-22 an *Add* never replaces the access of someone who has one:
`addEntityUserAccess` (the same command with `addOnly`) leaves it as it is and
answers it (`existing`), the screen then shows the current role and changes it
once confirmed only, the app roles kept. The forms adding a user by id and the
admin explorer ask the same. A server older than this ignores `addOnly` and
replaces the access: deploy the servers before the apps.
`DashboardAppAdminsScreen` lists the admins of the app, whose invites are
checked at sign in (`festenaoAppEntityProvider`, best effort). The festenao
screens write the accesses through the api when the app has one; the rules
keep the client writes of the accesses (decided 2026-11-24: not to remove,
not to propose again).

Where the code differs from the text below:

- the client method `createEntityEmailInvite` is the addressed invite; the
  August convenience wrapper of that name over the link invite is gone, use
  `createEntityInvite(email: ...)` for a link invite reserved to an email;
- the global app admin is an admin of the **app entity**
  (`access/app/entity_id/<appId>/user_access/<userId>`, `TkCmsFsUserAccess`),
  as the app api access tests bootstrap it, not the legacy
  `app/<appId>/user_access` path; a server that is not a
  `TkAppCmsServerAppBase` has no app admins;
- `check-email-invites` filters on `entityId` in memory; `accept` and
  `discard` take and return `entityId` + `inviteId` and answer `not-found`
  when the invite is not on that entity; an unverified email answers
  `failed-precondition` on accept and discard;
- the handler helpers are `_requireUserId`, `_requireField`, `_requireUser`,
  `_requireVerifiedEmail`, `_isEntityAdmin`, `_isAppAdmin`,
  `_requireEmailInviteAdmin`; the older commands keep their inline checks.

Phase 1 differences:

- `createEmailInviteEntity` reads the entity in its transaction (it has to,
  for the exists and deleted checks) instead of taking it as a parameter;
- `discardEmailInviteEntity` takes the email and the invite id only;
- `deleteEmailInviteEntity` takes an optional `entityId` and refuses an
  invite of another entity;
- the pending cap is `maxPendingEmailInvitesPerEntity` on the service, 100 by
  default (`tkCmsEmailInviteMaxPendingPerEntityDefault`);
- closed invites are swept after `tkCmsEmailInviteClosedExpirationDefault`
  (3 days), pending ones after `tkCmsEmailInviteExpirationDefault` (30 days);
  `deleteOldInvites()` runs `deleteOldLinkInvites()` then
  `deleteOldEmailInvites()`;
- `TkCmsFsEmailInvite.toCvEmailInvite()` builds the api summary
  `TkCmsCvEmailInvite`, whose `timestamp` is an ISO 8601 string like the other
  api models; `isPending` is on the document.

Independently of this design, the link invite takes an optional `email` since
2026-08-25 (`5d307af`): a bearer invite reserved to one email.

## 1. Requirements

- An entity admin (or a global app admin) invites someone **by email address**,
  with an access level (read / write / admin), exactly like the link invite.
- Server commands, alongside the existing `entity/<type>/create-invite`,
  `accept-invite`, `delete-invite`, to **create**, **list** and **check**
  pending email invites — checkable *from both sides*:
  - the inviter: "which invites did I send on this entity, and what happened to
    them";
  - the invitee: "do I have pending invites", called **after login and on app
    start**.
- The invitee can **accept** or **discard** the invite, like a link invite.
- Only an **entity admin** or a **global app admin** can create / list / revoke
  email invites.
- The invite data is **admin-only**: no client touches it directly. The user's
  whole surface is three api commands — query, accept, discard (§7).
- Old email invites are **swept by the existing cron**, like link invites
  (§10).

## 2. What exists today (link invite)

Firestore layout (rooted at `app/<appId>`, see `FestenaoFirestoreDatabase`):

```
invite/<entityType>/invite_id/<inviteId>                            TkCmsFsInviteId
invite/<entityType>/invite_id/<inviteId>/invite_entity/<entityId>   TkCmsFsInviteEntity
access/<entityType>/entity_id/<entityId>/user_access/<userId>       TkCmsFsUserAccess
access/<entityType>/user_id/<userId>/entity_access/<entityId>       TkCmsFsUserAccess
```

| Layer | File |
|---|---|
| Models + collection ids | `tkcms/packages/tkcms_common/lib/src/firestore/model/fs_user_access_v2.dart` |
| Firestore operations | `tkcms/packages/tkcms_common/lib/src/firestore/tkcms_firestore_database_entity_user_access.dart` (`createInviteEntity`, `acceptInviteEntity`, `deleteInviteEntity`, `deleteOldInvites`) |
| Command names + api models | `packages/festenao_common/lib/api/festenao_api_fs_entity.dart` |
| Client | `packages/festenao_common/lib/api/festenao_api_fs_entity_client.dart` |
| Server handler | `packages/festenao_common/lib/server/festeano_server_entity_handler.dart` |
| Cron cleanup | `FestenaoServerApp.onCronCommand` → `projectDb.deleteOldInvites()` |
| Rules | `packages/festenao_noff/firestore.rules` (+ `festenao_dartff/` and the per-context copies) |
| UI | `packages_flutter/festenao_dashboard_base_app/lib/src/screen/project_sdb_share_screen{,_bloc}.dart`, `project_sdb_invite_view_screen{,_bloc}.dart` |

The link invite is *bearer-token* shaped: whoever holds `inviteId` can accept
it. Access checks happen at **creation** time (the creator cannot grant more
than they have — `createInviteEntity`), not at acceptance time. Invites expire
after `tkCmsInviteEntityExpirationDefault` (7 days) via the cron.

## 3. Key decisions

### 3.1 The email invite is *addressed*, not bearer — and API-only

The whole point is that only the named recipient can accept it. That means the
grant decision moves to **acceptance** time and needs a trusted email for the
accepting user. `TkCmsFirebaseContext.authOrNull` exposes `FirebaseAuth`, whose
`getUser(uid)` returns a `UserRecord` with `email` and `emailVerified`;
`auth_node`, `firebase_admin_sdk` and `auth_sembast` all implement it, so prod,
dartff and the local test server all work.

Decision: **the email invite documents are admin-only. No client, on either
side, ever reads or writes them directly.** Everything goes through the secured
api:

- the inviter (entity admin / global app admin) creates, lists and revokes via
  commands;
- the invitee queries, accepts and discards via commands.

Firestore rules therefore grant *nothing* on this data (§9). Rules could in
principle do the invitee side themselves — `request.auth.token.email` and
`request.auth.token.email_verified` exist — but that path is explicitly not
taken: the server is the only party that should decide that a uid owns a
verified address, and keeping one enforcement point avoids the rules and the
handler drifting apart. The standalone / no-api fallback that
`ProjectSdbInviteViewScreenBloc` has for link invites simply does not offer
email invites (`globalFestenaoApiServiceOrNull == null` → hide the feature).

### 3.2 `emailVerified` is mandatory

Firebase email/password signup does **not** verify the address. Accepting an
invite on the strength of an unverified email would let anyone claim someone
else's invite by registering their address. So: acceptance requires
`userRecord.emailVerified == true`. Federated providers (google.com) come back
verified. Surface a clear "verify your email address to accept this invite"
state in the UI rather than a generic error.

### 3.3 Do not resolve the email to a uid at creation time

Storing only the email (never a uid) means:
- inviting someone who has no account yet works — they see the invite the first
  time they start the app after signing up (this is the main win over link
  invites);
- the inviter learns nothing about whether that address has an account
  (no `getUserByEmail` probe → no account-enumeration oracle).

### 3.4 Email normalisation

`email.trim().toLowerCase()` is the stored/normalised form and the value the
invitee lookup queries on (§4 — it is a field, never a document id).
Gmail dot/plus aliasing is deliberately *not* normalised — matching Firebase
Auth's own behaviour. Document that.

## 4. Firestore layout

**The email never appears in a document path.** One collection, auto-generated
ids exactly like the link invite (`AutoIdGenerator.autoId()`):

```
invite/<entityType>/email_invite_id/<inviteId>     TkCmsFsEmailInvite
```

The email is a **field**, and every lookup is a single-field query the server
runs with admin credentials:

| Question | Query |
|---|---|
| invites this entity sent (inviter) | `where('entityId', isEqualTo: entityId)` |
| invites addressed to me (invitee) | `where('email', isEqualTo: normalisedEmail)` |
| expired invites (cron) | `where('timestamp', isLessThan: t).orderBy('timestamp').orderById()` |

All three are single-field — automatically indexed, no composite index to
declare, and the same query shape `deleteOldInvites()` already uses. Keep them
single-field: filter on `status` **in memory** rather than adding it to the
`where`, since the per-entity and per-email result sets are tiny.

Rationale for dropping the email-keyed index document that a first draft of this
note proposed:

- an email as a document id is a path segment, and path handling differs
  between the firestore backends (notably rest) — not worth the risk;
- `hashing.sha256(email)` only buys obfuscation: the address space of real email
  addresses is small enough to brute-force offline, so a leaked hash is a leaked
  address. Real secrecy needs an HMAC with a server-side secret, and rules
  cannot hold a secret — which defeats the only reason the hash existed;
- it was there purely to make the *optional* standalone/rules path (§3.1)
  possible. §9 shows how to get that without any email in a path.

Two fewer writes per invite, no enumeration surface, one document to clean up.

## 5. Models (tkcms, `fs_user_access_v2.dart`)

```dart
/// invite/<entityType>/email_invite_id/<inviteId>
class TkCmsFsEmailInvite<TFsEntity extends TkCmsFsEntity>
    extends CvFirestoreDocumentBase with WithServerTimestampMixin {
  final entityId = CvField<String>('entityId');
  final entity = CvModelField<TFsEntity>('entity');      // cached name, as the link invite does
  final userAccess = CvModelField<TkCmsCvUserAccess>('userAccess');
  final email = CvField<String>('email');                // normalised, queried
  final inviterUserId = CvField<String>('inviterUserId');
  final status = CvField<String>('status');              // pending | accepted | discarded
  final acceptedUserId = CvField<String>('acceptedUserId');
  final closedTimestamp = CvField<Timestamp>('closedTimestamp');
  @override
  CvFields get fields => [entityId, entity, userAccess, email, inviterUserId,
      status, acceptedUserId, closedTimestamp, ...timedMixinFields];
}

/// Api-side summary (not a firestore doc).
class TkCmsCvEmailInvite extends CvModelBase { /* inviteId, entityId, entityName,
    email, access, status, inviterUserId, timestamp */ }
```

Register both in `initTkCmsFsUserAccessBuilders()`, and
`TkCmsFsEmailInvite<FsProject>.new` in `initFestenaoFsBuilders()` next to the
existing `TkCmsFsInviteEntity<FsProject>.new`.

Constants: `tkCmsFsEmailInviteIdCollectionId = 'email_invite_id'` and the three
status values.

`status` is kept (rather than deleting the document on accept/discard) precisely
so the inviter's "check" command can report *what happened*; the cron sweeps
closed invites a few days later.

## 6. Access layer (tkcms `TkCmsFirestoreDatabaseServiceEntityAccess`)

New methods, mirroring the existing invite ones:

```dart
Future<String> createEmailInviteEntity({
  required String userId,            // inviter
  required String entityId,
  required String email,             // raw, normalised inside
  required TkCmsCvUserAccess userAccess,
  required TFsEntity entity,
  bool skipAccessCheck = false,      // true for a global app admin
});

Future<List<TkCmsFsEmailInvite<TFsEntity>>> listEntityEmailInvites(
    String entityId, {String? status});

Future<List<TkCmsFsEmailInvite<TFsEntity>>> listEmailInvites(String email);

Future<void> acceptEmailInviteEntity({
  required String userId, required String email, required String inviteId});

Future<void> discardEmailInviteEntity({
  required String userId, required String email, required String inviteId});

Future<void> deleteEmailInviteEntity({required String inviteId});

Future<void> deleteOldEmailInvites();   // called from deleteOldInvites()
```

`createEmailInviteEntity` reuses the exact escalation check already in
`createInviteEntity` (read ⊂ write ⊂ admin against the inviter's
`user_access` doc), plus:

- reject if the entity does not exist or is `deleted`;
- upsert semantics: one pending invite per (entityId, email) — re-inviting
  updates the access and refreshes the timestamp instead of piling up. With no
  deterministic id this is a query-then-write inside the transaction, or a
  cheap `listEntityEmailInvites` before it;
- a cap on pending invites per entity (say 100) to bound abuse.

`acceptEmailInviteEntity` runs in one transaction: read the invite, assert
`status == pending` and `invite.email == email`, merge the granted access into
the existing `TkCmsFsUserAccess` (the same `admin/write/read` OR-merge as
`acceptInviteEntity`), write both access documents via `txnSetEntityUserAccess`,
and set `status = accepted` + `acceptedUserId`.

`discardEmailInviteEntity` sets `status = discarded`.

## 7. Server commands (festenao)

In `festenao_api_fs_entity.dart`, following the existing naming
(`entity/<entityType>/<command>`):

| Command | Caller | Query | Result |
|---|---|---|---|
| `create-email-invite` | entity admin / app admin | `entityId`, `email`, access fields | `inviteId` |
| `list-email-invites` | entity admin / app admin | `entityId`, optional `status` | `invites: List<TkCmsCvEmailInvite>` |
| `delete-email-invite` | entity admin / app admin | `entityId`, `inviteId` | `inviteId` |
| `check-email-invites` | **any signed-in user** | *(optional `entityId`)* | `email`, `emailVerified`, `invites`, `acceptedInvites` (the silent ones it applied: it writes) |
| `accept-email-invite` | **invitee** | `entityId`, `inviteId` | `inviteId` |
| `discard-email-invite` | **invitee** | `entityId`, `inviteId` | `inviteId` |

The last three are the complete user-side surface: **query, accept, discard**.
A user needs no other capability, and has no direct firestore access to this
data at all.

Api models mirror the existing ones — a shared
`FsCmsEntityEmailInviteIdBaseApiCommon<T>` (`entityId` + `inviteId`) for
accept / discard / delete, and `FsCmsEntityCreateEmailInviteApiQuery<T>` with
`TkCmsCvUserAccessMixin` like `FsCmsEntityCreateInviteApiQuery<T>` does.
Register them all in `initFestenaoFsEntityApiBuilders<T>()`.

`check-email-invites` is *the* command a user calls to see their pending
invites — on app start and again right after login. It resolves the caller's
verified email server-side (§3.1), queries
`where('email', isEqualTo: normalisedEmail)`, filters to `status == pending` and
returns a `TkCmsCvEmailInvite` per invite with everything the UI needs to render
a decision: entity name, granted access, who invited, when. It returns
`emailVerified: false` with an empty list rather than an error when the
account's email is unverified, so the UI can prompt for verification. It is
cheap (one indexed collection read) and safe to call unconditionally.

`accept-email-invite` / `discard-email-invite` re-resolve the caller's verified
email and assert it matches `invite.email` — the `inviteId` is *not* a bearer
token here, unlike the link invite.

### Handler (`FestenaoEntityHandler`)

Route the six commands in `onCommandOrNull` (no `compat v2` aliases needed —
these are new). Three helpers, all currently missing:

```dart
String _requireUserId(ApiRequest r);            // the ApiError block is repeated 4x today
Future<UserRecord> _requireUser(String userId); // app.firebaseContext.auth.getUser(uid)
Future<bool> _isAppAdmin(String userId);        // app/<appId>/user_access/<userId>
```

`_isAppAdmin` reads `fsAppUserAccessCollection(appId).doc(userId)` and checks
`FsUserAccess.isAdmin` (which already covers `roleSuperAdmin`). That is the
"global app admin" of the requirement; it bypasses the per-entity escalation
check on create / list / delete. Note `appId` comes from
`appFlavorContext.app`, so admins are per flavor — that is consistent with the
rest of the app.

`userId` now only ever comes from the callable transport
(`onCallableCommand`, from `request.context.auth?.uid`). The http handlers used
to take it from the request body, which any client could forge; they now clear
it (`tkcms` `server_v2.dart`, `server_v1.dart`, `server_admin_sdk.dart`, and
the client no longer sends it). That was a prerequisite for this feature: the
entire email invite design rests on the server knowing *who is calling*, so a
spoofable userId would have made accept-invite trivially bypassable.

## 8. Client

`FestenaoApiFsEntityClient` gets the six matching methods
(`createEntityEmailInvite`, `listEntityEmailInvites`, `checkEmailInvites`,
`acceptEntityEmailInvite`, `discardEntityEmailInvite`,
`deleteEntityEmailInvite`), each a copy of the existing invite method shape.

## 9. Firestore rules

**None.** The email invite collection is admin-only (§3.1), so the correct rules
change is *no rule at all* — the default deny is the intended behaviour, for the
inviter as much as for the invitee.

That is already what happens today, but by accident rather than by statement.
Walking `packages/festenao_noff/firestore.rules` for
`app/<appId>/invite/<entityType>/email_invite_id/<inviteId>`:

- the explicit invite rules are scoped to the `invite_id` collection
  (`.../invite/{entity}/invite_id/{document=**}`), so they do not match
  `email_invite_id`;
- the catch-all `/{top}/{topId}/{entity}/{entityId}/{document=**}` *does* match,
  with `{entity} = invite` and `{entityId} = <entityType>`, but its conditions
  resolve to `subHasEntityWriteAccess(top, topId, 'invite', '<entityType>', uid)`
  and `subEntityCreatorUserIdMatches(...)` — a `get()` on an access document
  that never exists, and a `creatorUserId` that is never set. Both are false or
  error, so the request is denied.

So: add **no** rule, and add a **rules test** asserting a signed-in non-admin,
an entity admin and the invitee are all denied read and write on
`email_invite_id`. Relying on an accident without a test is how it gets opened
later by a well-meaning catch-all.

## 10. Cleanup (cron)

Email invites **must** be swept by the same cron as link invites, otherwise
`email_invite_id` grows without bound — including invites to addresses that
never signed up, which is exactly the case that produces long-lived garbage.

`FestenaoServerApp.onCronCommand` already calls
`db.projectDb.deleteOldInvites()`. Fold the email pass into that method (so
every entity type and every app that already runs the cron picks it up with no
change on their side):

```dart
Future<void> deleteOldInvites() async {
  await _deleteOldLinkInvites();     // the existing body, unchanged
  await deleteOldEmailInvites();     // new
}
```

`deleteOldEmailInvites()` mirrors the existing sweep — same
`where(timestamp, isLessThan:).orderBy(timestamp).orderById().limit(20)`
paginated batch loop, over `email_invite_id`, deleting one document per invite
(there is no second document any more, §4). Two cutoffs:

- **pending** invites older than `tkCmsEmailInviteExpirationDefault` — a new
  constant, suggested **30 days**: the 7-day
  `tkCmsInviteEntityExpirationDefault` is tuned for a link someone pastes into a
  chat, and is too short for an invite whose recipient may not have an account
  yet; a silent one is kept (2026-12-22);
- **closed** invites (`accepted` / `discarded`) older than a few days — the
  inviter has had time to see the outcome in `list-email-invites`. Use
  `closedTimestamp`, not `timestamp`, so a long-pending invite accepted on day
  29 still lingers a few days rather than vanishing immediately.

Two passes, each a single-field query (§4). Cover both in the server tests:
a pending invite past the cutoff disappears, one before it survives, and an
accepted invite disappears on the closed cutoff without waiting for the pending
one.

## 11. UI

Every screen below talks to `FestenaoApiFsEntityClient`, never to firestore —
there is no `onSnapshot` equivalent for this data (§3.1), so the blocs are
request/response with an explicit refresh rather than stream-backed like
`ProjectSdbShareScreenBloc` is for link invites.

- **Inviter** — `project_sdb_share_screen.dart`: an "invite by email" field next
  to the existing access checkboxes, plus a pending-invites list from
  `list-email-invites` (email + access + status, with revoke), refreshed after
  each mutation. `ProjectSdbShareScreenBloc` already holds
  `SdbSharedEntity.isAdmin`, which is the gate for showing it — the server
  re-checks it regardless. The pending list also belongs on
  `project_sdb_users_screen.dart`, under the granted users.
- **Invitee** — a `PendingInvitesBloc` calling `check-email-invites`:
  - on app start, once the identity bloc reports a signed-in user;
  - again on every sign-in transition of `globalTkCmsFbIdentityBloc`.
  Show a banner / dialog listing the invites, each with **Accept** and
  **Discard**, reusing the confirmation dialogs and `projectInvite*` strings
  already in `packages_flutter/festenao_admin_base_app/lib/l10n/`. New strings
  needed: invite-by-email title, "sent to <email>", "verify your email to
  accept", the pending/accepted/discarded labels.
- `project_sdb_invite_view_screen.dart` stays as-is — it is the link-invite
  deep-link screen.

## 12. Tests

- `packages/festenao_common/lib/test/festenao_test_server_test_runner.dart`
  already wires a `FestenaoServerAppTest` with a `projectHandler`; the email
  invite commands are testable there end to end (auth_sembast supports
  `getUser`/`getUserByEmail`, so `emailVerified` can be exercised).
- Cases worth covering: non-admin cannot create; app admin can create without
  entity access; escalation beyond the inviter's own access is refused; wrong
  email cannot accept; unverified email cannot accept; accept merges rather than
  replaces existing access; discard is final; re-invite upserts; expiry sweep.
- Cron (§10): a pending invite past the cutoff is deleted, one before it
  survives, an accepted invite goes on the closed cutoff.
- Rules (§9): a signed-in non-admin, an entity admin and the invitee are all
  denied read and write on `email_invite_id` — the whole design rests on this
  data being admin-only, so it deserves an assertion rather than an accident.
- `packages/festenao_common/lib/test/project_standalone_access_test_runner.dart`
  needs nothing: standalone does not offer email invites.

## 13. Phasing

1. tkcms models + access layer + cron sweep (§10).
2. festenao api models, handler (incl. `_isAppAdmin`), client, server tests.
3. Rules-denial test (§9) + inviter UI.
4. Invitee UI — `check-email-invites` on start/login, accept, discard.

No standalone/rules phase: email invites are api-only by design (§3.1).

## 14. Open questions

- ~~**Http vs callable transport**~~ — resolved: the http transport no longer
  accepts a client-supplied userId (§7).
- ~~**Notification**: nothing here actually *sends* an email.~~ Resolved
  (2026-10-01): the create command sends the mail through the mailer of the
  handler options, see the status at the top; without a mailer configured the
  invite is still only discovered in the app.
- ~~**Should an email invite auto-apply on signup** instead of needing an
  explicit accept?~~ Resolved (2026-12-22): an app admin can send a silent
  invite, which does; the others keep the explicit accept/discard.
