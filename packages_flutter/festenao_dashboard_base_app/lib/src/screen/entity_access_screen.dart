import 'package:festenao_admin_base_app/l10n/app_intl.dart';
import 'package:festenao_admin_base_app/view/access_view.dart';
import 'package:festenao_admin_base_app/view/existing_access_dialog.dart';
import 'package:festenao_common/festenao_api.dart';
import 'package:festenao_dashboard_base_app/src/view/no_account_dialog.dart';
import 'package:festenao_theme/design.dart';
import 'package:festenao_theme/kit.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tekartik_app_flutter_widget/mini_ui.dart';
import 'package:tekartik_app_url_launcher_flutter/web_launch_uri.dart';
import 'package:tkcms_common/tkcms_firestore.dart';

/// A person with an access to the entity: its access document and, when the
/// access lacks a name or an email, what its account says (`get-user-info`).
class _Member {
  final TkCmsEditedFsUserAccess access;
  final FsCmsEntityGetUserInfoApiResult<TkCmsFsEntity>? info;

  _Member(this.access, this.info);

  String get id => access.id;

  String? get name => access.name.v ?? info?.name.v;

  String? get email => access.email.v ?? info?.email.v;

  /// Its name, its email otherwise, its account id at least.
  String get label => name ?? email ?? id;

  /// What [label] does not say already: its email, its account id.
  String? get details {
    var texts = {name, email, id}.nonNulls.skip(1);
    return texts.isEmpty ? null : texts.join(' · ');
  }

  bool get disabled => info?.disabled.v ?? false;

  AdminAccessRole get role => AdminAccessRole.of(access);
}

/// The menu of a person: a role, or the removal of its access (a popup menu
/// never selects a null value: it means cancelled).
enum _MemberMenu {
  reader(AdminAccessRole.reader),
  editor(AdminAccessRole.editor),
  admin(AdminAccessRole.admin),
  remove(null);

  const _MemberMenu(this.role);

  /// The role, null to remove the access.
  final AdminAccessRole? role;
}

/// Who has an access to an entity (a festival, a blog, a project...): the
/// people and their role (reader, editor, admin), listed from firestore (the
/// rules let an admin of the entity read its access), their name and email
/// read from their account when their access has none (`get-user-info`);
/// a person added by email or account id, a role changed or removed, the
/// pending email invites, all through the api of the app
/// (`<entity>/set-user-access`, `create-email-invite`...).
///
/// An email without an account is invited; when the server sends no mail
/// (`mailSent` false), the message of the invitation is given to send
/// (copied, or in the mail app): the person accepts the invite once signed
/// in with that address. For an admin of the entity (the server checks it).
class DashboardEntityAccessScreen extends StatefulWidget {
  /// The api of the app (its server serves the entity commands).
  final TkCmsApiServiceBaseV2 apiService;

  /// The entities (`project`...), their access read from its firestore.
  final TkCmsFirestoreDatabaseServiceEntityAccess<TkCmsFsEntity> entityAccess;

  /// The entity.
  final String entityId;

  /// Its name, read from the entity when null.
  final String? entityName;

  /// The signed in user, an admin of the entity.
  final String userId;

  /// The app the invited person opens to accept the invite, in the message
  /// of the invitation; none when null.
  final Uri? appUri;

  /// Opens the mail app on the message of an invitation (a `mailto:` uri),
  /// `webLaunchUri` by default.
  final void Function(Uri uri)? launchUri;

  /// True when the user is also an admin of the app: an email without an
  /// account can then be given its access at sign in, without an invite to
  /// accept.
  final bool userIsAppAdmin;

  /// The access screen of [entityId].
  const DashboardEntityAccessScreen({
    super.key,
    required this.apiService,
    required this.entityAccess,
    required this.entityId,
    this.entityName,
    required this.userId,
    this.appUri,
    this.launchUri,
    this.userIsAppAdmin = false,
  });

  @override
  State<DashboardEntityAccessScreen> createState() =>
      _DashboardEntityAccessScreenState();
}

class _DashboardEntityAccessScreenState
    extends State<DashboardEntityAccessScreen> {
  late final _client = FestenaoApiFsEntityClient<TkCmsFsEntity>(
    apiService: widget.apiService,
    entityAccess: widget.entityAccess,
  );
  List<TkCmsEditedFsUserAccess>? _accesses;
  List<TkCmsCvEmailInvite>? _invites;

  /// The account information read, per user id.
  final _infos = <String, FsCmsEntityGetUserInfoApiResult<TkCmsFsEntity>>{};

  /// The user ids whose account information was asked (once).
  final _infosAsked = <String>{};
  String? _entityName;
  Object? _error;
  var _busy = false;

  Firestore get _firestore => widget.entityAccess.firestore;

  String get _name => widget.entityName ?? _entityName ?? widget.entityId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      if (widget.entityName == null && _entityName == null) {
        var entity = await widget.entityAccess
            .fsEntityRef(widget.entityId)
            .get(_firestore);
        _entityName = entity.name.v;
      }
      var accesses = await widget.entityAccess
          .fsEntityUserAccessCollectionRef(widget.entityId)
          .cast<TkCmsEditedFsUserAccess>()
          .get(_firestore);
      var invites = await _client.listEntityEmailInvites(
        entityId: widget.entityId,
        status: tkCmsEmailInviteStatusPending,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        // Copies: the lists read may be read only.
        _accesses = [...accesses];
        _invites = [...invites];
        _error = null;
      });
      _readAccounts();
    } catch (e) {
      if (mounted) {
        setState(() => _error = e);
      }
    }
  }

  /// The name and email of the people whose access has none, read once from
  /// their account; the id stays shown when it cannot be read.
  void _readAccounts() {
    for (var access in _accesses ?? const <TkCmsEditedFsUserAccess>[]) {
      var userId = access.id;
      if ((access.name.v == null || access.email.v == null) &&
          _infosAsked.add(userId)) {
        () async {
          try {
            var info = await _client.getEntityUserInfo(
              entityId: widget.entityId,
              userId: userId,
            );
            if (mounted) {
              setState(() => _infos[userId] = info);
            }
          } catch (_) {
            // Not readable: its id is shown.
          }
        }();
      }
    }
  }

  /// The people, the admins first, then by name.
  List<_Member> get _members {
    var members = [
      for (var access in _accesses ?? const <TkCmsEditedFsUserAccess>[])
        _Member(access, _infos[access.id]),
    ];
    members.sort((a, b) {
      var byRole = b.role.index.compareTo(a.role.index);
      if (byRole != 0) {
        return byRole;
      }
      return a.label.toLowerCase().compareTo(b.label.toLowerCase());
    });
    return members;
  }

  String _errorText(Object error) =>
      error is ApiException ? (error.message ?? '$error') : '$error';

  /// Runs [action] (busy) then reloads, its message or its error snacked.
  Future<void> _run(Future<String?> Function() action) async {
    setState(() => _busy = true);
    try {
      var message = await action();
      if (message != null && mounted) {
        await muiSnack(context, message);
      }
    } catch (e) {
      if (mounted) {
        await muiSnack(context, _errorText(e));
      }
    } finally {
      await _load();
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<bool> _confirm(String content, String action) async {
    var intl = festenaoAdminAppIntl(context);
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            content: Text(content),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(intl.cancelButtonLabel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(action),
              ),
            ],
          ),
        ) ??
        false;
  }

  /// The access of [role], the roles (`role`) of [current] kept: the app
  /// roles a holder keeps (the server checks the ones added).
  TkCmsCvUserAccess _accessOf(
    AdminAccessRole role, {
    TkCmsCvUserAccessCommon? current,
  }) {
    var flags = role.flags;
    return TkCmsCvUserAccess()
      ..read.v = flags.read
      ..write.v = flags.write
      ..admin.v = flags.admin
      ..role.v = current?.role.v
      ..fixAccess();
  }

  Future<void> _add() async {
    var asked = await showDialog<(String, AdminAccessRole)>(
      context: context,
      builder: (_) => const _AddPersonDialog(),
    );
    if (asked == null || !mounted) {
      return;
    }
    var (input, role) = asked;
    var email = input.contains('@') ? tkCmsNormalizeInviteEmail(input) : null;
    if (email != null) {
      await _addEmail(email, role);
    } else {
      await _addUserId(input, role);
    }
  }

  /// The person being added, [label], has the access [current] already: said,
  /// and changed to [role] (the app roles kept) once confirmed only.
  Future<void> _changeExisting(
    String userId,
    String label,
    TkCmsCvUserAccessCommon current,
    AdminAccessRole role,
  ) async {
    var intl = festenaoAdminAppIntl(context);
    var next = _accessOf(role, current: current);
    var currentLabel = adminAccessLabel(intl, current);
    if (adminAccessSame(current, next)) {
      await muiSnack(context, intl.accessExisting(label, currentLabel));
      return;
    }
    if (!await showExistingAccessDialog(
      context,
      name: label,
      current: currentLabel,
      next: adminAccessLabel(intl, next),
    )) {
      return;
    }
    await _run(() async {
      await _client.setEntityUserAccess(
        entityId: widget.entityId,
        userId: userId,
        userAccess: next,
      );
      return intl.entityAccessRoleSet(label, role.label(intl));
    });
  }

  /// [email] given [role] right away when it has an account; otherwise
  /// invited, or given it at sign in, as asked.
  Future<void> _addEmail(String email, AdminAccessRole role) async {
    var intl = festenaoAdminAppIntl(context);
    var noAccount = false;
    FsCmsEntitySetUserAccessApiResult<TkCmsFsEntity>? existing;
    await _run(() async {
      try {
        var result = await _client.addEntityUserAccess(
          entityId: widget.entityId,
          email: email,
          userAccess: _accessOf(role),
        );
        if (result.existing.v ?? false) {
          existing = result;
          return null;
        }
        return intl.entityAccessRoleSet(
          result.name.v ?? result.email.v ?? email,
          role.label(intl),
        );
      } catch (e) {
        if (festenaoApiIsNotFoundError(e)) {
          noAccount = true;
          return null;
        }
        rethrow;
      }
    });
    if (!mounted) {
      return;
    }
    if (existing case var existing?) {
      await _changeExisting(
        existing.userId.v!,
        existing.name.v ?? existing.email.v ?? email,
        existing,
        role,
      );
      return;
    }
    if (!noAccount) {
      return;
    }
    var choice = await showNoAccountDialog(
      context,
      email,
      atSignIn: widget.userIsAppAdmin,
    );
    if (choice == null) {
      return;
    }
    var invited = false;
    var mailSent = false;
    await _run(() async {
      var result = await _client.sendEntityEmailInvite(
        entityId: widget.entityId,
        email: email,
        fsUserAccess: TkCmsFsUserAccess()..copyAccessFrom(_accessOf(role)),
        silent: choice == NoAccountChoice.atSignIn,
      );
      if (result.silent.v ?? false) {
        return intl.projectEmailAtSignInSaved(email);
      }
      invited = true;
      mailSent = result.mailSent.v == true;
      return mailSent ? intl.projectEmailInviteSent(email) : null;
    });
    if (invited && !mailSent && mounted) {
      await _showInvitation(email, role, saved: true);
    }
  }

  /// The account [userId] given [role] once confirmed, shown by its name and
  /// email when they can be read (an app admin reads any account, an admin
  /// of the entity only the ones of its people: the server checks the
  /// account exists either way).
  Future<void> _addUserId(String userId, AdminAccessRole role) async {
    var intl = festenaoAdminAppIntl(context);
    // Listed already (its own access is not changed here: the server says
    // it).
    for (var member in _members) {
      if (member.id == userId && userId != widget.userId) {
        await _changeExisting(userId, member.label, member.access, role);
        return;
      }
    }
    String? label;
    try {
      var info = await _client.getEntityUserInfo(
        entityId: widget.entityId,
        userId: userId,
      );
      var known = [info.name.v, info.email.v].nonNulls.join(' · ');
      label = known.isEmpty ? null : '$known ($userId)';
    } catch (e) {
      if (festenaoApiIsNotFoundError(e)) {
        if (mounted) {
          await muiSnack(context, intl.entityAccessNoAccountId(userId));
        }
        return;
      }
      // Not readable here: the server checks it.
    }
    if (!mounted ||
        !await _confirm(
          intl.entityAccessConfirmAdd(label ?? userId, role.label(intl)),
          intl.entityAccessGive,
        )) {
      return;
    }
    // Given meanwhile by someone else.
    FsCmsEntitySetUserAccessApiResult<TkCmsFsEntity>? existing;
    await _run(() async {
      try {
        var result = await _client.addEntityUserAccess(
          entityId: widget.entityId,
          userId: userId,
          userAccess: _accessOf(role),
        );
        if (result.existing.v ?? false) {
          existing = result;
          return null;
        }
        return intl.entityAccessRoleSet(
          result.name.v ?? result.email.v ?? userId,
          role.label(intl),
        );
      } catch (e) {
        if (festenaoApiIsNotFoundError(e)) {
          return intl.entityAccessNoAccountId(userId);
        }
        rethrow;
      }
    });
    if (existing case var existing? when mounted) {
      await _changeExisting(
        userId,
        existing.name.v ?? existing.email.v ?? userId,
        existing,
        role,
      );
    }
  }

  /// [member] given [role], or its access removed (null) once confirmed.
  Future<void> _setRole(_Member member, AdminAccessRole? role) async {
    var intl = festenaoAdminAppIntl(context);
    if (role == null &&
        !await _confirm(
          intl.entityAccessRemoveConfirm(member.label),
          intl.entityAccessRemove,
        )) {
      return;
    }
    await _run(() async {
      await _client.setEntityUserAccess(
        entityId: widget.entityId,
        userId: member.id,
        // No read access removes it.
        userAccess: role == null
            ? (TkCmsCvUserAccess()..fixAccess())
            : _accessOf(role, current: member.access),
      );
      return role == null
          ? null
          : intl.entityAccessRoleSet(member.label, role.label(intl));
    });
  }

  Future<void> _revoke(TkCmsCvEmailInvite invite) async {
    var intl = festenaoAdminAppIntl(context);
    var email = invite.email.v ?? '';
    if (await _confirm(
      intl.projectEmailInviteRevokeConfirm(email),
      intl.projectEmailInviteRevoke,
    )) {
      await _run(() async {
        await _client.deleteEntityEmailInvite(
          entityId: widget.entityId,
          inviteId: invite.inviteId.v!,
        );
        return null;
      });
    }
  }

  /// The `mailto:` uri of a message (`%20` for the spaces, as the mail apps
  /// want, not `+`).
  Uri _mailto(String email, String subject, String body) => Uri(
    scheme: 'mailto',
    path: email,
    query:
        'subject=${Uri.encodeComponent(subject)}'
        '&body=${Uri.encodeComponent(body)}',
  );

  /// The message inviting [email] as [role], to copy or open in the mail
  /// app; [saved] says first that the invite is saved and not mailed.
  Future<void> _showInvitation(
    String email,
    AdminAccessRole role, {
    required bool saved,
  }) async {
    var intl = festenaoAdminAppIntl(context);
    var t = context.festenao;
    var text = Theme.of(context).textTheme;
    var subject = intl.entityAccessInviteSubject(_name);
    var roleLabel = role.label(intl).toLowerCase();
    var url = widget.appUri?.toString();
    var body = url == null
        ? intl.entityAccessInviteBodyNoLink(_name, roleLabel, email)
        : intl.entityAccessInviteBody(_name, roleLabel, email, url);
    var launch = widget.launchUri ?? webLaunchUri;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(intl.entityAccessInviteSavedTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (saved) ...[
                Text(intl.entityAccessInviteSavedInfo(email)),
                const SizedBox(height: 12),
              ],
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.sunk,
                  borderRadius: BorderRadius.circular(t.radii.control),
                ),
                child: SelectableText(
                  '$subject\n\n$body',
                  style: text.bodyMedium,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: body));
              if (mounted) {
                await muiSnack(context, intl.entityAccessMessageCopied);
              }
            },
            child: Text(intl.copyButtonLabel),
          ),
          TextButton(
            onPressed: () => launch(_mailto(email, subject, body)),
            child: Text(intl.entityAccessOpenMail),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(MaterialLocalizations.of(ctx).closeButtonLabel),
          ),
        ],
      ),
    );
  }

  Widget _memberRow(_Member member) {
    var intl = festenaoAdminAppIntl(context);
    var isMe = member.id == widget.userId;
    var role = member.role;
    return FkRow(
      key: ValueKey('entity_access_${member.id}'),
      leading: FkAvatar(member.label, category: adminAccessCategory(member.id)),
      title: isMe ? '${member.label} (${intl.appAdminsYou})' : member.label,
      subtitle: member.details,
      badges: [
        ...adminAccessBadges(intl, member.access),
        if (member.disabled)
          FkStatusPill(intl.entityAccessDisabled, status: FkStatus.bad),
      ],
      // Its own access is not changed here (the server refuses it).
      trailing: isMe || _busy
          ? null
          : PopupMenuButton<_MemberMenu>(
              key: ValueKey('entity_access_menu_${member.id}'),
              onSelected: (menu) => _setRole(member, menu.role),
              itemBuilder: (_) => [
                for (var menu in _MemberMenu.values)
                  if (menu.role case var menuRole?)
                    CheckedPopupMenuItem(
                      value: menu,
                      checked: menuRole == role,
                      child: Text(menuRole.label(intl)),
                    ),
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: _MemberMenu.remove,
                  child: Text(intl.entityAccessRemove),
                ),
              ],
            ),
    );
  }

  Widget _inviteRow(TkCmsCvEmailInvite invite) {
    var intl = festenaoAdminAppIntl(context);
    var t = context.festenao;
    var email = invite.email.v ?? '';
    var role = AdminAccessRole.of(invite);
    return FkRow(
      key: ValueKey('entity_access_invite_${invite.inviteId.v}'),
      leading: FkIconBox(
        invite.isSilent ? Icons.login : Icons.mail_outline,
        color: t.warn,
      ),
      title: email,
      subtitle: invite.isSilent
          ? intl.projectEmailInviteStatusAtSignIn
          : intl.projectEmailInviteStatusPending,
      badges: [FkStatusPill(role.label(intl), status: role.status)],
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!invite.isSilent)
            IconButton(
              tooltip: intl.entityAccessSendInvite,
              icon: const Icon(Icons.forward_to_inbox_outlined),
              onPressed: _busy
                  ? null
                  : () => _showInvitation(email, role, saved: false),
            ),
          IconButton(
            tooltip: intl.projectEmailInviteRevoke,
            icon: const Icon(Icons.delete_outline),
            onPressed: _busy ? null : () => _revoke(invite),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    var intl = festenaoAdminAppIntl(context);
    var accesses = _accesses;
    var invites = _invites;
    var error = _error;
    return Scaffold(
      appBar: AppBar(
        title: Text(intl.entityAccessTitle),
        actions: [
          IconButton(
            tooltip: MaterialLocalizations.of(context)
                .refreshIndicatorSemanticLabel,
            icon: const Icon(Icons.refresh),
            onPressed: _busy ? null : _load,
          ),
        ],
      ),
      floatingActionButton: accesses == null
          ? null
          : FloatingActionButton.extended(
              key: const ValueKey('entity_access_add'),
              onPressed: _busy ? null : _add,
              icon: const Icon(Icons.person_add_alt),
              label: Text(intl.entityAccessAdd),
            ),
      body: error != null && accesses == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(_errorText(error)),
              ),
            )
          : accesses == null || invites == null
          ? const Center(child: CircularProgressIndicator())
          : FkPage(
              maxWidth: FestenaoSpace.readingWidth,
              children: [
                if (_busy) const LinearProgressIndicator(),
                FkHeader(title: _name),
                FkCard(child: Text(intl.entityAccessInformation(_name))),
                const SizedBox(height: FestenaoSpace.xl),
                FkSectionTitle(intl.entityAccessMembers),
                FkListCard(children: [for (var m in _members) _memberRow(m)]),
                const SizedBox(height: FestenaoSpace.xl),
                FkSectionTitle(intl.appAdminsPending),
                if (invites.isEmpty)
                  FkCard(
                    child: FkEmpty(
                      icon: Icons.mail_outline,
                      message: intl.appAdminsNone,
                    ),
                  )
                else
                  FkListCard(
                    children: [for (var invite in invites) _inviteRow(invite)],
                  ),
                const SizedBox(height: 80),
              ],
            ),
    );
  }
}

/// Asks the person to add (an email or an account id) and its role.
class _AddPersonDialog extends StatefulWidget {
  const _AddPersonDialog();

  @override
  State<_AddPersonDialog> createState() => _AddPersonDialogState();
}

class _AddPersonDialogState extends State<_AddPersonDialog> {
  final _input = TextEditingController();
  var _role = AdminAccessRole.editor;
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _ok() {
    var intl = festenaoAdminAppIntl(context);
    var input = _input.text.trim();
    var valid = input.contains('@')
        ? tkCmsNormalizeInviteEmail(input)?.contains('@') ?? false
        : input.isNotEmpty && !input.contains('/');
    if (!valid) {
      setState(() => _error = intl.entityAccessInvalid);
      return;
    }
    Navigator.of(context).pop((input, _role));
  }

  @override
  Widget build(BuildContext context) {
    var intl = festenaoAdminAppIntl(context);
    var t = context.festenao;
    var text = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text(intl.entityAccessAdd),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const ValueKey('entity_access_add_input'),
              controller: _input,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: intl.entityAccessEmailOrIdLabel,
                errorText: _error,
              ),
              onSubmitted: (_) => _ok(),
            ),
            const SizedBox(height: 16),
            SegmentedButton<AdminAccessRole>(
              showSelectedIcon: false,
              segments: [
                for (var role in AdminAccessRole.assignable)
                  ButtonSegment(value: role, label: Text(role.label(intl))),
              ],
              selected: {_role},
              onSelectionChanged: (selection) =>
                  setState(() => _role = selection.first),
            ),
            const SizedBox(height: 8),
            Text(
              _role.detail(intl),
              style: text.bodySmall?.copyWith(color: t.ink2),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(intl.cancelButtonLabel),
        ),
        TextButton(onPressed: _ok, child: Text(intl.projectEmailAddNow)),
      ],
    );
  }
}

/// Opens the access screen of [entityId] (see [DashboardEntityAccessScreen]).
Future<void> goToDashboardEntityAccessScreen(
  BuildContext context, {
  required TkCmsApiServiceBaseV2 apiService,
  required TkCmsFirestoreDatabaseServiceEntityAccess<TkCmsFsEntity>
  entityAccess,
  required String entityId,
  String? entityName,
  required String userId,
  Uri? appUri,
  bool userIsAppAdmin = false,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) => DashboardEntityAccessScreen(
      apiService: apiService,
      entityAccess: entityAccess,
      entityId: entityId,
      entityName: entityName,
      userId: userId,
      appUri: appUri,
      userIsAppAdmin: userIsAppAdmin,
    ),
  ),
);
