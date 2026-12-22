// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get acceptButtonLabel => 'Accept';

  @override
  String get appVersion => 'Version';

  @override
  String get cancelButtonLabel => 'Cancel';

  @override
  String get contentMarkdownInfo => 'Content in markdown format';

  @override
  String get createProjectInfo =>
      'Create a project to start storing your notes, local projects are stored on your device, synced projects are stored in the cloud';

  @override
  String get createProjectTitle => 'Create Project';

  @override
  String get deleteButtonLabel => 'Delete';

  @override
  String get editDiscardChanges => 'Discard';

  @override
  String get editSaveChanges => 'Save';

  @override
  String get editUnsavedChangesTitle => 'Unsaved changes';

  @override
  String get editYouHaveUnsavedChanges =>
      'You have unsaved changes\n\nYou can continue editing by choosing cancel or quit edition, saving or discarding your changes';

  @override
  String get emailLabel => 'Email';

  @override
  String get festenaoTitle => 'Festenao';

  @override
  String get genericCopied => 'Copied to clipboard';

  @override
  String get leaveButtonLabel => 'Leave';

  @override
  String get localProjectTitle => 'Local Project';

  @override
  String get manageProjectTitle => 'Manage Project';

  @override
  String get manageProjectsTitle => 'Manage Projects';

  @override
  String get markdownGuideAsset => 'markdown_guide_en.md';

  @override
  String get markdownGuideTitle => 'Markdown Guide';

  @override
  String get nameLabel => 'Name';

  @override
  String get nameRequired => 'Name is required';

  @override
  String get notSignedInInfo => 'You are not signed in';

  @override
  String get noteContentHint => 'Note content';

  @override
  String get noteContentLabel => 'Content';

  @override
  String get noteCreateTitle => 'Create Note';

  @override
  String get noteDelete => 'Delete Note';

  @override
  String get noteDeleteConfirm => 'Are you sure you want to delete this note?';

  @override
  String get noteDescriptionHint => 'Note description';

  @override
  String get noteDescriptionLabel => 'Description';

  @override
  String get noteEditTitle => 'Edit Note';

  @override
  String get noteTitleHint => 'Note title';

  @override
  String get noteTitleLabel => 'Title';

  @override
  String get notesOthers => 'Other notes';

  @override
  String get notesPinned => 'Pinned notes';

  @override
  String get notesTitle => 'Notes';

  @override
  String get operationFailed => 'Operation failed\nPlease try again';

  @override
  String get privacyPolicy => 'Privacy Policy';

  @override
  String get pendingEmailInvitesTitle => 'Invitations';

  @override
  String pendingEmailInviteFor(String email) {
    return 'For $email';
  }

  @override
  String get pendingEmailInviteAccept => 'Accept';

  @override
  String pendingEmailInviteAcceptConfirm(String entity) {
    return 'Join $entity with the proposed access?';
  }

  @override
  String get pendingEmailInviteAccepted => 'Invite accepted';

  @override
  String get pendingEmailInviteDecline => 'Decline';

  @override
  String pendingEmailInviteDeclineConfirm(String entity) {
    return 'Decline the invite to $entity?';
  }

  @override
  String get pendingEmailInviteDeclined => 'Invite declined';

  @override
  String get projectAccessAdmin => 'Admin access';

  @override
  String get projectAccessNone => 'No access';

  @override
  String get projectAccessRead => 'Reader access';

  @override
  String get projectAccessRole => 'Role';

  @override
  String get projectAccessWrite => 'Editor access';

  @override
  String get projectDefaultName => 'Project';

  @override
  String get projectDelete => 'Delete Project';

  @override
  String get projectDeleteConfirm =>
      'Are you sure you want to delete this project?\nAll notes in this project will be deleted';

  @override
  String get projectEditTitle => 'Edit Project';

  @override
  String get projectEmailInviteTitle => 'Invite by email';

  @override
  String get projectEmailInviteInformation =>
      'The invite is reserved to this address: the person sees it in the app once signed in with that email, verified.';

  @override
  String get projectEmailInviteEmailLabel => 'Email address';

  @override
  String get projectEmailInviteSend => 'Send the invite';

  @override
  String projectEmailInviteSent(String email) {
    return 'Invite sent to $email';
  }

  @override
  String projectEmailInviteSaved(String email) {
    return 'Invite saved for $email: the person sees it in the app once signed in with that address';
  }

  @override
  String get projectEmailAddNow => 'Add now';

  @override
  String get projectEmailAddInformation =>
      'Add now gives the access right away when the address already has an account; otherwise send the invite.';

  @override
  String projectEmailAdded(String email) {
    return '$email has access to the project now';
  }

  @override
  String projectEmailNoAccount(String email) {
    return 'No account for $email yet. Send an invite instead? The person sees it once signed in with that address.';
  }

  @override
  String get projectEmailAtSignIn => 'Give it at sign in';

  @override
  String get projectEmailAtSignInInformation =>
      'Or give the access at sign in: nothing is sent, and there is nothing to accept.';

  @override
  String projectEmailAtSignInSaved(String email) {
    return '$email will have the access once signed in with that address, verified';
  }

  @override
  String get projectEmailInviteStatusAtSignIn => 'Access given at sign in';

  @override
  String get appAdminsTitle => 'App admins';

  @override
  String get appAdminsInformation =>
      'An admin of the app manages every festival and its people; a super admin also makes super admins. An email is added right away when it has an account, invited otherwise.';

  @override
  String get appAdminsAdd => 'Add an admin';

  @override
  String get appAdminsAdmin => 'Admin';

  @override
  String get appAdminsSuperAdmin => 'Super admin';

  @override
  String get appAdminsRemove => 'Remove';

  @override
  String appAdminsRemoveConfirm(String name) {
    return 'Remove $name from the admins?';
  }

  @override
  String get appAdminsYou => 'you';

  @override
  String appAdminsAdded(String email) {
    return '$email is an admin now';
  }

  @override
  String get appAdminsPending => 'Pending invites';

  @override
  String get appAdminsNone => 'None';

  @override
  String get appAdminsEntry => 'App admins';

  @override
  String get appAdminsEntrySubtitle =>
      'Who manages the app, by email or invite';

  @override
  String get projectEmailInviteInvalidEmail => 'Enter a valid email address';

  @override
  String get projectEmailInviteListTitle => 'Email invites';

  @override
  String get projectEmailInviteNone => 'No email invite';

  @override
  String get projectEmailInviteStatusPending => 'Pending';

  @override
  String get projectEmailInviteStatusAccepted => 'Accepted';

  @override
  String get projectEmailInviteStatusDiscarded => 'Declined';

  @override
  String get projectEmailInviteRevoke => 'Remove the invite';

  @override
  String projectEmailInviteRevokeConfirm(String email) {
    return 'Remove the invite sent to $email?';
  }

  @override
  String get projectInviteAccept => 'Accept project invite';

  @override
  String get projectInviteAcceptConfirm =>
      'Are you sure you want to accept this project invite?';

  @override
  String get projectInviteDelete => 'Delete Project invite';

  @override
  String get projectInviteDeleteConfirm =>
      'Are you sure you want to delete this project invite?';

  @override
  String get projectInviteLink => 'Project invite link';

  @override
  String get projectInviteLinkInformation =>
      'Send this link to invite someone to this project';

  @override
  String get projectInviteMessage => 'You have a project invite';

  @override
  String get projectInviteMustBeLoggedIn =>
      'You must be logged in to accept a project invite';

  @override
  String get projectInviteSignInAndAccept => 'Sign in and accept';

  @override
  String get projectInviteNotFound => 'Project invite not found';

  @override
  String get projectInviteTitle => 'Invite';

  @override
  String get projectInviteView => 'View invite';

  @override
  String get projectJoin => 'Join Project';

  @override
  String get projectLeave => 'Leave Project';

  @override
  String get projectLeaveConfirm =>
      'Are you sure you want to leave this project?\nYou won\'t be able to access any notes contained in this project';

  @override
  String get projectNotFound => 'Project not found';

  @override
  String get projectShare => 'Share project';

  @override
  String get projectShareInformation =>
      'Click on the Share button below to invite someone to this project';

  @override
  String get projectTypeLocal => 'Local';

  @override
  String get projectTypeSynced => 'Synced';

  @override
  String get projectViewNotes => 'View notes';

  @override
  String get projectsTitle => 'Projects';

  @override
  String settingCurrentProject(String project) {
    return 'Current project \'$project\'';
  }

  @override
  String get settingManageProject => 'Manage Project';

  @override
  String get settingSwitchProject => 'Switch Project';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get signInButtonLabel => 'Sign in';

  @override
  String get userNotSignedInInfo => 'You are not signed in';

  @override
  String userSignedInInfo(String user) {
    return 'You are signed in as $user';
  }

  @override
  String get userTitle => 'User';

  @override
  String get accessTitle => 'Access';

  @override
  String get accessSubtitle => 'Who can open and edit this project';

  @override
  String get accessAppSubtitle => 'The users of the app and their role';

  @override
  String accessMembers(int count) {
    return 'Members · $count';
  }

  @override
  String get accessAddUser => 'Add a user';

  @override
  String get accessNoUser => 'No user yet';

  @override
  String get accessNoMatch => 'No user matches';

  @override
  String get accessSearchHint => 'Search a user';

  @override
  String get accessYou => 'you';

  @override
  String get accessRoleReader => 'Reader';

  @override
  String get accessRoleEditor => 'Editor';

  @override
  String get accessRoleAdmin => 'Admin';

  @override
  String get accessRoleReaderDetail => 'Reads the content and the reports';

  @override
  String get accessRoleEditorDetail => 'Edits the content';

  @override
  String get accessRoleAdminDetail => 'Also manages the access and the project';

  @override
  String get accessRoleNoneDetail => 'No access: pick a role';

  @override
  String get accessAccountSection => 'Account';

  @override
  String get accessAdvancedSection => 'Advanced';

  @override
  String get accessAppRole => 'App role';

  @override
  String get accessAppRoleHelper => 'Optional, for the roles of the whole app';

  @override
  String get accessCustomRole => 'Custom role';

  @override
  String get accessUserId => 'User ID';

  @override
  String get accessUserIdRequired => 'The user ID is required';

  @override
  String get accessFillFromAccount => 'Fill from the account';

  @override
  String get accessFillNotAllowed => 'Not allowed to read this account';

  @override
  String accessFillUnknown(String userId) {
    return 'Unknown account: $userId';
  }

  @override
  String get accessFillError => 'Cannot read the account';

  @override
  String get accessFillMeAsAdmin => 'Add me as admin';

  @override
  String get accessCopyId => 'Copy the ID';

  @override
  String get accessIdCopied => 'User ID copied';

  @override
  String get accessEdit => 'Edit';

  @override
  String get accessRawData => 'Raw data';

  @override
  String get syncNow => 'Synchronize';

  @override
  String get syncInProgress => 'Synchronizing…';

  @override
  String get syncFailed => 'Synchronization failed, tap to retry';

  @override
  String get exportWrapOn => 'Wrap lines';

  @override
  String get exportWrapOff => 'Do not wrap lines';

  @override
  String get exportDownload => 'Download';

  @override
  String get exportDownloadStarted => 'Download started';

  @override
  String get projectsSubtitle => 'The projects you can open';

  @override
  String get projectsNone => 'No project yet';

  @override
  String get projectNew => 'New project';

  @override
  String get projectIdLabel => 'Project ID';

  @override
  String get projectIdOptionalHint => 'Optional, generated when empty';

  @override
  String get projectUrl => 'Url';

  @override
  String get projectDetailsSection => 'Project';

  @override
  String get projectYourRole => 'Your role';

  @override
  String get projectNotSyncedYet => 'Not synced yet';

  @override
  String get projectUsersTitle => 'Users';

  @override
  String get projectShareInvite => 'Share / invite';

  @override
  String get projectShareInviteDetail => 'Invite by link or by email';

  @override
  String get projectLeaveDetail => 'You will no longer see this project';

  @override
  String get projectDeleteDetail => 'Removes the project for everyone';

  @override
  String get projectInviteRoleInformation => 'The role given by the invite';

  @override
  String get projectInviteGenerate => 'Generate an invite';

  @override
  String get projectInviteIdLabel => 'Invite ID';

  @override
  String get projectInviteAccepted => 'Invite accepted';

  @override
  String get projectInviteRoleEdit => 'The role given, editable by an admin';

  @override
  String get copyButtonLabel => 'Copy';

  @override
  String get linkCopied => 'Link copied';

  @override
  String get accessExistingTitle => 'Already has access';

  @override
  String accessExisting(String name, String role) {
    return '$name already has access: $role.';
  }

  @override
  String accessExistingChangeInformation(String role) {
    return 'Changing it replaces this role with: $role.';
  }

  @override
  String get accessExistingChange => 'Change the access';

  @override
  String get accessRemoveUser => 'Remove the user';

  @override
  String get accessRemoveUserConfirm => 'Remove this user from the project?';

  @override
  String get dashboardHomeTitle => 'Festenao Dashboard';

  @override
  String get dashboardWelcome => 'Welcome to Festenao Dashboard';

  @override
  String get dashboardAccount => 'Account';

  @override
  String get dashboardLogs => 'Logs';

  @override
  String get dashboardLogsDetail => 'Explorer and playground';

  @override
  String get dashboardDebug => 'Debug';

  @override
  String get dashboardYourProjects => 'Your projects';

  @override
  String get editLeaveWithoutSaving =>
      'You have unsaved changes\n\nYou can continue editing by choosing cancel or quit edition and discard your changes';

  @override
  String get projectUrls => 'Urls';

  @override
  String get projectUrlsDetail => 'The addresses opening the project';

  @override
  String get projectUrlsNone =>
      'No url of its own: the project opens at its id';

  @override
  String get projectUrlCurrent => 'Current';

  @override
  String get projectUrlMakeCurrent => 'Make it the current url';

  @override
  String get projectUrlRemove => 'Remove';

  @override
  String projectUrlRemoveConfirm(String url) {
    return 'Remove $url? Its links stop working and anyone may take it.';
  }

  @override
  String get projectUrlAdd => 'Add the url';

  @override
  String get projectUrlNotAllowed =>
      'Only the app admins and the users allowed to choose the urls change them.';

  @override
  String get slugsTitle => 'Urls in use';

  @override
  String get slugsDetail => 'Every /p/ address of the app';

  @override
  String get slugsEmpty => 'No url yet';

  @override
  String get slugAlias => 'Alias';

  @override
  String get slugRelease => 'Release';

  @override
  String slugReleaseConfirm(String url) {
    return 'Release $url? Its links stop working and anyone may take it.';
  }

  @override
  String get entityAccessTitle => 'Access';

  @override
  String get entityAccessEntrySubtitle =>
      'Who can open and edit it, by email or invite';

  @override
  String entityAccessInformation(String name) {
    return 'Who can open and edit $name: a reader reads it, an editor edits its content, an admin also manages this list. A person with an account is added right away, by email or account id; an email without an account is invited.';
  }

  @override
  String get entityAccessMembers => 'People';

  @override
  String get entityAccessAdd => 'Add a person';

  @override
  String get entityAccessEmailOrIdLabel => 'Email or account id';

  @override
  String get entityAccessInvalid => 'Enter an email address or an account id';

  @override
  String entityAccessNoAccountId(String id) {
    return 'No account with the id $id';
  }

  @override
  String entityAccessConfirmAdd(String name, String role) {
    return 'Give $name the role $role?';
  }

  @override
  String get entityAccessGive => 'Give the access';

  @override
  String entityAccessRoleSet(String name, String role) {
    return '$name has the role $role';
  }

  @override
  String get entityAccessRemove => 'Remove the access';

  @override
  String entityAccessRemoveConfirm(String name) {
    return 'Remove the access of $name?';
  }

  @override
  String get entityAccessDisabled => 'Disabled account';

  @override
  String get entityAccessInviteSavedTitle => 'Send the invitation';

  @override
  String entityAccessInviteSavedInfo(String email) {
    return 'The invite is saved but the app sends no email: send this message to $email yourself. The person accepts the invite once signed in with that address.';
  }

  @override
  String entityAccessInviteSubject(String name) {
    return 'Invitation: $name';
  }

  @override
  String entityAccessInviteBody(
    String name,
    String role,
    String email,
    String url,
  ) {
    return 'Hello,\n\nI invite you to $name, as $role.\n\nSign in with $email to accept the invitation:\n$url';
  }

  @override
  String entityAccessInviteBodyNoLink(String name, String role, String email) {
    return 'Hello,\n\nI invite you to $name, as $role.\n\nSign in to the app with $email to accept the invitation.';
  }

  @override
  String get entityAccessOpenMail => 'Open my mail app';

  @override
  String get entityAccessMessageCopied => 'Message copied';

  @override
  String get entityAccessSendInvite => 'Send the invitation';

  @override
  String get appUsersPublishers => 'Publishers';

  @override
  String get appUsersPublishersInformation =>
      'Allowed to publish the sites of their projects; the admins always are.';

  @override
  String get appUsersPublishOpen =>
      'For now everyone publishes: this right applies once the app requires it.';

  @override
  String get appUsersPublisher => 'Publisher';

  @override
  String get appUsersPublishWithdraw => 'Withdraw publishing';

  @override
  String appUsersPublishWithdrawConfirm(String name) {
    return 'Withdraw publishing from $name?';
  }

  @override
  String appUsersPublishGranted(String name) {
    return '$name may publish now';
  }

  @override
  String get appUsersCreators => 'Creators';

  @override
  String get appUsersCreatorsInformation =>
      'Allowed to create projects, within their create limit; the admins always are.';

  @override
  String get appUsersCreator => 'Creator';

  @override
  String get appUsersCreateWithdraw => 'Withdraw creating';

  @override
  String appUsersCreateWithdrawConfirm(String name) {
    return 'Withdraw creating from $name? Their projects stay theirs.';
  }

  @override
  String appUsersCreateGranted(String name) {
    return '$name may create projects now';
  }

  @override
  String get verifiedEmailRequiredTitle => 'Verify your email';

  @override
  String get verifiedEmailRequiredMessage =>
      'This needs a verified email: confirm your address with the link of a verification email, then try again.';

  @override
  String get verifiedEmailRequiredVerifyButton => 'Verify my email';
}
