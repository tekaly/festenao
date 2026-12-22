/// Adding a person who has an access already: said, and changed on purpose
/// only.
library;

import 'package:festenao_admin_base_app/l10n/app_intl.dart';
import 'package:festenao_admin_base_app/view/access_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tkcms_common/tkcms_firestore.dart';

/// What [access] gives in one line: its role, then its app roles (`role`
/// field) when set.
String adminAccessLabel(
  AppLocalizations intl,
  TkCmsCvUserAccessCommon access,
) => [
  AdminAccessRole.of(access).label(intl),
  ...access.roles.where((role) => role.isNotEmpty),
].join(' · ');

/// Whether [a] and [b] give the same rights and the same app roles.
bool adminAccessSame(TkCmsCvUserAccessCommon a, TkCmsCvUserAccessCommon b) {
  Set<String> rolesOf(TkCmsCvUserAccessCommon access) => {
    ...access.roles.where((role) => role.isNotEmpty),
  };
  var aRoles = rolesOf(a);
  var bRoles = rolesOf(b);
  return AdminAccessRole.of(a) == AdminAccessRole.of(b) &&
      aRoles.length == bRoles.length &&
      aRoles.containsAll(bRoles);
}

/// For a form giving a user the access [next]: true to go on, asked when the
/// user has another access already ([current], null for none).
Future<bool> confirmExistingAccessChange(
  BuildContext context, {
  required TkCmsEditedFsUserAccess? current,
  required TkCmsCvUserAccessCommon next,
}) async {
  if (current == null ||
      adminAccessSame(current, TkCmsCvUserAccess()) ||
      adminAccessSame(current, next)) {
    return true;
  }
  var intl = festenaoAdminAppIntl(context);
  return await showExistingAccessDialog(
    context,
    name: adminAccessDisplayName(current),
    current: adminAccessLabel(intl, current),
    next: adminAccessLabel(intl, next),
  );
}

/// Tells that [name], being added, has the access [current] already, and asks
/// whether to change it to [next] (both as text, see [adminAccessLabel]).
///
/// True to change it, false when cancelled.
Future<bool> showExistingAccessDialog(
  BuildContext context, {
  required String name,
  required String current,
  required String next,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) {
        var intl = festenaoAdminAppIntl(context);
        return AlertDialog(
          title: Text(intl.accessExistingTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(intl.accessExisting(name, current)),
                const SizedBox(height: 12),
                Text(intl.accessExistingChangeInformation(next)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(intl.cancelButtonLabel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(intl.accessExistingChange),
            ),
          ],
        );
      },
    ) ??
    false;
