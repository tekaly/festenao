/// Who publishes the sites of their projects, when an app keeps it to a few
/// users: the app admins and the users holding the app
/// [festenaoPublishRole], granted by an app super admin.
///
/// The right is the app access document of the user
/// (`access/app/entity_id/<app>/user_access/<userId>`): `admin: true`, or
/// [festenaoPublishRole] among its roles (`role`, comma separated). An app
/// server checks it on its publish command, when the app turns it on.
library;

import 'package:tkcms_common/tkcms_firestore_v2.dart';

/// The app role of the users who publish (besides the app admins).
const festenaoPublishRole = 'publish';

/// The publish right of an app access.
extension FestenaoPublishUserAccessExt on TkCmsCvUserAccessCommon {
  /// True for an app admin or a holder of [festenaoPublishRole].
  bool get canPublish => isAdmin || hasRole(festenaoPublishRole);
}
