import 'package:festenao_admin_base_app/l10n/app_intl.dart';
import 'package:material_ui/material_ui.dart';

/// What to do for an email that has no account yet.
enum NoAccountChoice {
  /// Send an invite the person accepts.
  invite,

  /// Give the access when the person signs in, nothing sent nor accepted (a
  /// silent invite, for an app admin).
  atSignIn,
}

/// Asks what to do for [email], which has no account to give an access to;
/// null when cancelled. [NoAccountChoice.atSignIn] is proposed with [atSignIn]
/// only: the server refuses it to anyone but an app admin.
Future<NoAccountChoice?> showNoAccountDialog(
  BuildContext context,
  String email, {
  required bool atSignIn,
}) => showDialog<NoAccountChoice>(
  context: context,
  builder: (context) {
    var intl = festenaoAdminAppIntl(context);
    return AlertDialog(
      title: Text(intl.projectEmailInviteTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(intl.projectEmailNoAccount(email)),
            if (atSignIn) ...[
              const SizedBox(height: 12),
              Text(intl.projectEmailAtSignInInformation),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(intl.cancelButtonLabel),
        ),
        if (atSignIn)
          TextButton(
            onPressed: () => Navigator.pop(context, NoAccountChoice.atSignIn),
            child: Text(intl.projectEmailAtSignIn),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context, NoAccountChoice.invite),
          child: Text(intl.projectEmailInviteSend),
        ),
      ],
    );
  },
);
