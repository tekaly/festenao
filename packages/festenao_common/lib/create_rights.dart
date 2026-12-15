/// Who creates the entities of an app (its projects), when an app keeps it
/// to a few users: the app admins and the users holding the app
/// [festenaoCreateRole], granted by an app admin.
///
/// The right is the app access document of the user
/// (`access/app/entity_id/<app>/user_access/<userId>`): `admin: true`, or
/// [festenaoCreateRole] among its roles (`role`, comma separated). The
/// entity handler checks it on its create command when the app turns it on
/// (`FestenaoEntityHandlerOptions.createRightRequired`); the create limit
/// still applies to a holder of the role (an app admin has none).
library;

import 'package:tkcms_common/tkcms_firestore_v2.dart';

/// The app role of the users who create entities (besides the app admins).
const festenaoCreateRole = 'create';

/// The message of the `permission-denied` error of a creation without the
/// create right.
const festenaoCreateRightRequiredMessage = 'Creating needs the create right';

/// The create right of an app access.
extension FestenaoCreateUserAccessExt on TkCmsCvUserAccessCommon {
  /// True for an app admin or a holder of [festenaoCreateRole].
  bool get canCreateEntities => isAdmin || hasRole(festenaoCreateRole);
}
