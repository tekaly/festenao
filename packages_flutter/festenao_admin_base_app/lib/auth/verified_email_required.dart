/// The answer of an app to a command its server refused for want of a
/// verified email (creating a project, joining one, accepting an invite).
library;

import 'dart:async';

import 'package:festenao_admin_base_app/auth/auth.dart';
import 'package:festenao_admin_base_app/l10n/app_intl.dart';
import 'package:festenao_common/festenao_api.dart'
    show festenaoIsVerifiedEmailRequiredError;
import 'package:material_ui/material_ui.dart';

/// When [error] says the signed in user must verify their email first
/// ([festenaoIsVerifiedEmailRequiredError]: a server requiring a verified
/// email, an invite reserved to an email), tells them so in a dialog that
/// opens the email verification screen of the app's sign in
/// ([globalAuthFlutterUiService]: send the email again, check); returns
/// true once handled (the caller shows nothing else), false for another
/// error.
Future<bool> festenaoHandleVerifiedEmailRequiredError(
  BuildContext context,
  Object error,
) async {
  if (!festenaoIsVerifiedEmailRequiredError(error)) {
    return false;
  }
  var intl = festenaoAdminAppIntl(context);
  var uiAuthService = globalAuthFlutterUiServiceOrNull;
  var verify = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(intl.verifiedEmailRequiredTitle),
      content: Text(intl.verifiedEmailRequiredMessage),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(intl.cancelButtonLabel),
        ),
        if (uiAuthService != null)
          TextButton(
            key: const ValueKey('verified_email_required_verify'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(intl.verifiedEmailRequiredVerifyButton),
          ),
      ],
    ),
  );
  if (verify == true && uiAuthService != null && context.mounted) {
    // Not awaited: the caller is done, the user tries again once verified.
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => uiAuthService.emailVerificationScreen(),
        ),
      ),
    );
  }
  return true;
}
