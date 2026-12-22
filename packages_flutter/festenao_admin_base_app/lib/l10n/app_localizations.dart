// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
  ];

  /// Accept button label
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get acceptButtonLabel;

  /// App version
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get appVersion;

  /// Cancel button label
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelButtonLabel;

  /// Content markdown info message
  ///
  /// In en, this message translates to:
  /// **'Content in markdown format'**
  String get contentMarkdownInfo;

  /// Create project info message
  ///
  /// In en, this message translates to:
  /// **'Create a project to start storing your notes, local projects are stored on your device, synced projects are stored in the cloud'**
  String get createProjectInfo;

  /// Create project title
  ///
  /// In en, this message translates to:
  /// **'Create Project'**
  String get createProjectTitle;

  /// Delete button label
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteButtonLabel;

  /// Edit discard changes
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get editDiscardChanges;

  /// Edit save changes
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get editSaveChanges;

  /// Unsaved changes title
  ///
  /// In en, this message translates to:
  /// **'Unsaved changes'**
  String get editUnsavedChangesTitle;

  /// Edit unsaved changes
  ///
  /// In en, this message translates to:
  /// **'You have unsaved changes\n\nYou can continue editing by choosing cancel or quit edition, saving or discarding your changes'**
  String get editYouHaveUnsavedChanges;

  /// Email label
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get emailLabel;

  /// App title
  ///
  /// In en, this message translates to:
  /// **'Festenao'**
  String get festenaoTitle;

  /// Copied to clipboard
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get genericCopied;

  /// Delete button label
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leaveButtonLabel;

  /// Local project title
  ///
  /// In en, this message translates to:
  /// **'Local Project'**
  String get localProjectTitle;

  /// Manage project title
  ///
  /// In en, this message translates to:
  /// **'Manage Project'**
  String get manageProjectTitle;

  /// Manage projects title
  ///
  /// In en, this message translates to:
  /// **'Manage Projects'**
  String get manageProjectsTitle;

  /// Markdown guide asset
  ///
  /// In en, this message translates to:
  /// **'markdown_guide_en.md'**
  String get markdownGuideAsset;

  /// Markdown guide title
  ///
  /// In en, this message translates to:
  /// **'Markdown Guide'**
  String get markdownGuideTitle;

  /// Name label
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get nameLabel;

  /// Name required error message
  ///
  /// In en, this message translates to:
  /// **'Name is required'**
  String get nameRequired;

  /// Info message when user is not signed in
  ///
  /// In en, this message translates to:
  /// **'You are not signed in'**
  String get notSignedInInfo;

  /// Note content hint
  ///
  /// In en, this message translates to:
  /// **'Note content'**
  String get noteContentHint;

  /// Note content label
  ///
  /// In en, this message translates to:
  /// **'Content'**
  String get noteContentLabel;

  /// Create note title
  ///
  /// In en, this message translates to:
  /// **'Create Note'**
  String get noteCreateTitle;

  /// Delete note
  ///
  /// In en, this message translates to:
  /// **'Delete Note'**
  String get noteDelete;

  /// Delete note confirmation message
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this note?'**
  String get noteDeleteConfirm;

  /// Note description hint
  ///
  /// In en, this message translates to:
  /// **'Note description'**
  String get noteDescriptionHint;

  /// Note description label
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get noteDescriptionLabel;

  /// Edit note title
  ///
  /// In en, this message translates to:
  /// **'Edit Note'**
  String get noteEditTitle;

  /// Note title hint
  ///
  /// In en, this message translates to:
  /// **'Note title'**
  String get noteTitleHint;

  /// Note title label
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get noteTitleLabel;

  /// Other notes
  ///
  /// In en, this message translates to:
  /// **'Other notes'**
  String get notesOthers;

  /// Pinned notes
  ///
  /// In en, this message translates to:
  /// **'Pinned notes'**
  String get notesPinned;

  /// Notes title
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notesTitle;

  /// Operation failed
  ///
  /// In en, this message translates to:
  /// **'Operation failed\nPlease try again'**
  String get operationFailed;

  /// Privacy policy
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyPolicy;

  /// Pending email invites title
  ///
  /// In en, this message translates to:
  /// **'Invitations'**
  String get pendingEmailInvitesTitle;

  /// Pending email invites addressed to the user email
  ///
  /// In en, this message translates to:
  /// **'For {email}'**
  String pendingEmailInviteFor(String email);

  /// Pending email invite accept action
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get pendingEmailInviteAccept;

  /// Pending email invite accept confirmation message
  ///
  /// In en, this message translates to:
  /// **'Join {entity} with the proposed access?'**
  String pendingEmailInviteAcceptConfirm(String entity);

  /// Pending email invite accepted message
  ///
  /// In en, this message translates to:
  /// **'Invite accepted'**
  String get pendingEmailInviteAccepted;

  /// Pending email invite decline action
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get pendingEmailInviteDecline;

  /// Pending email invite decline confirmation message
  ///
  /// In en, this message translates to:
  /// **'Decline the invite to {entity}?'**
  String pendingEmailInviteDeclineConfirm(String entity);

  /// Pending email invite declined message
  ///
  /// In en, this message translates to:
  /// **'Invite declined'**
  String get pendingEmailInviteDeclined;

  /// Project access admin
  ///
  /// In en, this message translates to:
  /// **'Admin access'**
  String get projectAccessAdmin;

  /// No access
  ///
  /// In en, this message translates to:
  /// **'No access'**
  String get projectAccessNone;

  /// Project access read
  ///
  /// In en, this message translates to:
  /// **'Reader access'**
  String get projectAccessRead;

  /// User project access role
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get projectAccessRole;

  /// No description provided for @projectAccessWrite.
  ///
  /// In en, this message translates to:
  /// **'Editor access'**
  String get projectAccessWrite;

  /// Project default name
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get projectDefaultName;

  /// Delete project
  ///
  /// In en, this message translates to:
  /// **'Delete Project'**
  String get projectDelete;

  /// Delete project confirmation message
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this project?\nAll notes in this project will be deleted'**
  String get projectDeleteConfirm;

  /// Edit Project title
  ///
  /// In en, this message translates to:
  /// **'Edit Project'**
  String get projectEditTitle;

  /// Email invite section title
  ///
  /// In en, this message translates to:
  /// **'Invite by email'**
  String get projectEmailInviteTitle;

  /// Email invite section information
  ///
  /// In en, this message translates to:
  /// **'The invite is reserved to this address: the person sees it in the app once signed in with that email, verified.'**
  String get projectEmailInviteInformation;

  /// Email invite address field label
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get projectEmailInviteEmailLabel;

  /// Email invite send button
  ///
  /// In en, this message translates to:
  /// **'Send the invite'**
  String get projectEmailInviteSend;

  /// Email invite sent message
  ///
  /// In en, this message translates to:
  /// **'Invite sent to {email}'**
  String projectEmailInviteSent(String email);

  /// Email invite saved message, when no mail is sent
  ///
  /// In en, this message translates to:
  /// **'Invite saved for {email}: the person sees it in the app once signed in with that address'**
  String projectEmailInviteSaved(String email);

  /// Button giving the access to the email right away, when it has an account (no invite)
  ///
  /// In en, this message translates to:
  /// **'Add now'**
  String get projectEmailAddNow;

  /// How adding an email right away differs from inviting it
  ///
  /// In en, this message translates to:
  /// **'Add now gives the access right away when the address already has an account; otherwise send the invite.'**
  String get projectEmailAddInformation;

  /// Message once an email with an account was given the access right away
  ///
  /// In en, this message translates to:
  /// **'{email} has access to the project now'**
  String projectEmailAdded(String email);

  /// Asked when adding an email right away: it has no account, invite it instead
  ///
  /// In en, this message translates to:
  /// **'No account for {email} yet. Send an invite instead? The person sees it once signed in with that address.'**
  String projectEmailNoAccount(String email);

  /// Button giving an email without an account its access when the person signs in, nothing sent nor accepted
  ///
  /// In en, this message translates to:
  /// **'Give it at sign in'**
  String get projectEmailAtSignIn;

  /// Explains the button giving the access at sign in, below the invite proposed to an email without an account
  ///
  /// In en, this message translates to:
  /// **'Or give the access at sign in: nothing is sent, and there is nothing to accept.'**
  String get projectEmailAtSignInInformation;

  /// Message once the access of an email without an account is prepared, given when the person signs in
  ///
  /// In en, this message translates to:
  /// **'{email} will have the access once signed in with that address, verified'**
  String projectEmailAtSignInSaved(String email);

  /// Status of an email whose access is given when the person signs in, without an invite to accept
  ///
  /// In en, this message translates to:
  /// **'Access given at sign in'**
  String get projectEmailInviteStatusAtSignIn;

  /// Title of the screen of the app admins
  ///
  /// In en, this message translates to:
  /// **'App admins'**
  String get appAdminsTitle;

  /// How the app admins screen works
  ///
  /// In en, this message translates to:
  /// **'An admin of the app manages every festival and its people; a super admin also makes super admins. An email is added right away when it has an account, invited otherwise.'**
  String get appAdminsInformation;

  /// Button opening the dialog adding an admin by email
  ///
  /// In en, this message translates to:
  /// **'Add an admin'**
  String get appAdminsAdd;

  /// The admin access of the app
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get appAdminsAdmin;

  /// The super admin access of the app
  ///
  /// In en, this message translates to:
  /// **'Super admin'**
  String get appAdminsSuperAdmin;

  /// Removes the access of an admin
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get appAdminsRemove;

  /// Asked before removing an admin
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from the admins?'**
  String appAdminsRemoveConfirm(String name);

  /// Marks the signed in user in the admins list
  ///
  /// In en, this message translates to:
  /// **'you'**
  String get appAdminsYou;

  /// Message once an email with an account was made an admin
  ///
  /// In en, this message translates to:
  /// **'{email} is an admin now'**
  String appAdminsAdded(String email);

  /// Title of the pending invites of the app admins screen
  ///
  /// In en, this message translates to:
  /// **'Pending invites'**
  String get appAdminsPending;

  /// No pending invite
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get appAdminsNone;

  /// Entry opening the app admins screen
  ///
  /// In en, this message translates to:
  /// **'App admins'**
  String get appAdminsEntry;

  /// Subtitle of the entry opening the app admins screen
  ///
  /// In en, this message translates to:
  /// **'Who manages the app, by email or invite'**
  String get appAdminsEntrySubtitle;

  /// Email invite invalid address message
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address'**
  String get projectEmailInviteInvalidEmail;

  /// Email invites list title
  ///
  /// In en, this message translates to:
  /// **'Email invites'**
  String get projectEmailInviteListTitle;

  /// Email invites empty list
  ///
  /// In en, this message translates to:
  /// **'No email invite'**
  String get projectEmailInviteNone;

  /// Email invite status: waiting for the invitee
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get projectEmailInviteStatusPending;

  /// Email invite status: accepted
  ///
  /// In en, this message translates to:
  /// **'Accepted'**
  String get projectEmailInviteStatusAccepted;

  /// Email invite status: discarded by the invitee
  ///
  /// In en, this message translates to:
  /// **'Declined'**
  String get projectEmailInviteStatusDiscarded;

  /// Email invite revoke action
  ///
  /// In en, this message translates to:
  /// **'Remove the invite'**
  String get projectEmailInviteRevoke;

  /// Email invite revoke confirmation message
  ///
  /// In en, this message translates to:
  /// **'Remove the invite sent to {email}?'**
  String projectEmailInviteRevokeConfirm(String email);

  /// Accept project
  ///
  /// In en, this message translates to:
  /// **'Accept project invite'**
  String get projectInviteAccept;

  /// Accept project invite confirmation message
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to accept this project invite?'**
  String get projectInviteAcceptConfirm;

  /// Delete project invite
  ///
  /// In en, this message translates to:
  /// **'Delete Project invite'**
  String get projectInviteDelete;

  /// Delete project invite confirmation message
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this project invite?'**
  String get projectInviteDeleteConfirm;

  /// Project invite link
  ///
  /// In en, this message translates to:
  /// **'Project invite link'**
  String get projectInviteLink;

  /// Project invite link information
  ///
  /// In en, this message translates to:
  /// **'Send this link to invite someone to this project'**
  String get projectInviteLinkInformation;

  /// Project invite message
  ///
  /// In en, this message translates to:
  /// **'You have a project invite'**
  String get projectInviteMessage;

  /// Project invite not logged in message
  ///
  /// In en, this message translates to:
  /// **'You must be logged in to accept a project invite'**
  String get projectInviteMustBeLoggedIn;

  /// Project invite, signed out: opens the sign in, then accepts the invite
  ///
  /// In en, this message translates to:
  /// **'Sign in and accept'**
  String get projectInviteSignInAndAccept;

  /// Project invite not found
  ///
  /// In en, this message translates to:
  /// **'Project invite not found'**
  String get projectInviteNotFound;

  /// Project invite title
  ///
  /// In en, this message translates to:
  /// **'Invite'**
  String get projectInviteTitle;

  /// View invite
  ///
  /// In en, this message translates to:
  /// **'View invite'**
  String get projectInviteView;

  /// Join project button label
  ///
  /// In en, this message translates to:
  /// **'Join Project'**
  String get projectJoin;

  /// Leave project
  ///
  /// In en, this message translates to:
  /// **'Leave Project'**
  String get projectLeave;

  /// Leave project confirmation message
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to leave this project?\nYou won\'t be able to access any notes contained in this project'**
  String get projectLeaveConfirm;

  /// Project not found
  ///
  /// In en, this message translates to:
  /// **'Project not found'**
  String get projectNotFound;

  /// Share project
  ///
  /// In en, this message translates to:
  /// **'Share project'**
  String get projectShare;

  /// Project share information
  ///
  /// In en, this message translates to:
  /// **'Click on the Share button below to invite someone to this project'**
  String get projectShareInformation;

  /// Local project type
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get projectTypeLocal;

  /// Synced project type
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get projectTypeSynced;

  /// View notes
  ///
  /// In en, this message translates to:
  /// **'View notes'**
  String get projectViewNotes;

  /// Projects title
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get projectsTitle;

  /// Current project setting
  ///
  /// In en, this message translates to:
  /// **'Current project \'{project}\''**
  String settingCurrentProject(String project);

  /// Manage current project
  ///
  /// In en, this message translates to:
  /// **'Manage Project'**
  String get settingManageProject;

  /// Switch current project
  ///
  /// In en, this message translates to:
  /// **'Switch Project'**
  String get settingSwitchProject;

  /// Settings title
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// Sign in button label
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInButtonLabel;

  /// User not signed in info message
  ///
  /// In en, this message translates to:
  /// **'You are not signed in'**
  String get userNotSignedInInfo;

  /// User sign in info message
  ///
  /// In en, this message translates to:
  /// **'You are signed in as {user}'**
  String userSignedInInfo(String user);

  /// User title
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get userTitle;

  /// Title of the access screens
  ///
  /// In en, this message translates to:
  /// **'Access'**
  String get accessTitle;

  /// Subtitle of the project access screen
  ///
  /// In en, this message translates to:
  /// **'Who can open and edit this project'**
  String get accessSubtitle;

  /// Subtitle of the app access screen
  ///
  /// In en, this message translates to:
  /// **'The users of the app and their role'**
  String get accessAppSubtitle;

  /// Section title of the members, with their count
  ///
  /// In en, this message translates to:
  /// **'Members · {count}'**
  String accessMembers(int count);

  /// Button adding a user access
  ///
  /// In en, this message translates to:
  /// **'Add a user'**
  String get accessAddUser;

  /// Empty list of users
  ///
  /// In en, this message translates to:
  /// **'No user yet'**
  String get accessNoUser;

  /// Search with no result
  ///
  /// In en, this message translates to:
  /// **'No user matches'**
  String get accessNoMatch;

  /// Hint of the user search field
  ///
  /// In en, this message translates to:
  /// **'Search a user'**
  String get accessSearchHint;

  /// Tag of the signed in user in a list
  ///
  /// In en, this message translates to:
  /// **'you'**
  String get accessYou;

  /// Short label of the reader role
  ///
  /// In en, this message translates to:
  /// **'Reader'**
  String get accessRoleReader;

  /// Short label of the editor role
  ///
  /// In en, this message translates to:
  /// **'Editor'**
  String get accessRoleEditor;

  /// Short label of the admin role
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get accessRoleAdmin;

  /// What the reader role allows
  ///
  /// In en, this message translates to:
  /// **'Reads the content and the reports'**
  String get accessRoleReaderDetail;

  /// What the editor role allows
  ///
  /// In en, this message translates to:
  /// **'Edits the content'**
  String get accessRoleEditorDetail;

  /// What the admin role allows
  ///
  /// In en, this message translates to:
  /// **'Also manages the access and the project'**
  String get accessRoleAdminDetail;

  /// No role selected yet
  ///
  /// In en, this message translates to:
  /// **'No access: pick a role'**
  String get accessRoleNoneDetail;

  /// Section of the account fields
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accessAccountSection;

  /// Section of the advanced fields
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get accessAdvancedSection;

  /// Label of the app wide role
  ///
  /// In en, this message translates to:
  /// **'App role'**
  String get accessAppRole;

  /// Helper of the app wide role
  ///
  /// In en, this message translates to:
  /// **'Optional, for the roles of the whole app'**
  String get accessAppRoleHelper;

  /// Label of the free role field
  ///
  /// In en, this message translates to:
  /// **'Custom role'**
  String get accessCustomRole;

  /// Label of the user id
  ///
  /// In en, this message translates to:
  /// **'User ID'**
  String get accessUserId;

  /// User id validation
  ///
  /// In en, this message translates to:
  /// **'The user ID is required'**
  String get accessUserIdRequired;

  /// Button filling the name and email from the account
  ///
  /// In en, this message translates to:
  /// **'Fill from the account'**
  String get accessFillFromAccount;

  /// Refused account read
  ///
  /// In en, this message translates to:
  /// **'Not allowed to read this account'**
  String get accessFillNotAllowed;

  /// Unknown account
  ///
  /// In en, this message translates to:
  /// **'Unknown account: {userId}'**
  String accessFillUnknown(String userId);

  /// Other account read failure
  ///
  /// In en, this message translates to:
  /// **'Cannot read the account'**
  String get accessFillError;

  /// Button filling the form with the signed in user as admin
  ///
  /// In en, this message translates to:
  /// **'Add me as admin'**
  String get accessFillMeAsAdmin;

  /// Button copying the user id
  ///
  /// In en, this message translates to:
  /// **'Copy the ID'**
  String get accessCopyId;

  /// Snack bar after copying the user id
  ///
  /// In en, this message translates to:
  /// **'User ID copied'**
  String get accessIdCopied;

  /// Button editing an access
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get accessEdit;

  /// Title of the raw record
  ///
  /// In en, this message translates to:
  /// **'Raw data'**
  String get accessRawData;

  /// Button synchronizing the content now
  ///
  /// In en, this message translates to:
  /// **'Synchronize'**
  String get syncNow;

  /// Tooltip while the content synchronizes
  ///
  /// In en, this message translates to:
  /// **'Synchronizing…'**
  String get syncInProgress;

  /// Tooltip after a failed synchronization
  ///
  /// In en, this message translates to:
  /// **'Synchronization failed, tap to retry'**
  String get syncFailed;

  /// Button turning line wrap on in a text export
  ///
  /// In en, this message translates to:
  /// **'Wrap lines'**
  String get exportWrapOn;

  /// Button turning line wrap off in a text export
  ///
  /// In en, this message translates to:
  /// **'Do not wrap lines'**
  String get exportWrapOff;

  /// Button downloading a text export
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get exportDownload;

  /// Snack bar once a download started
  ///
  /// In en, this message translates to:
  /// **'Download started'**
  String get exportDownloadStarted;

  /// Subtitle of the projects screen
  ///
  /// In en, this message translates to:
  /// **'The projects you can open'**
  String get projectsSubtitle;

  /// Empty list of projects
  ///
  /// In en, this message translates to:
  /// **'No project yet'**
  String get projectsNone;

  /// Button creating a project, title of its screen
  ///
  /// In en, this message translates to:
  /// **'New project'**
  String get projectNew;

  /// Label of the project id field
  ///
  /// In en, this message translates to:
  /// **'Project ID'**
  String get projectIdLabel;

  /// Hint of the project id field when creating a project
  ///
  /// In en, this message translates to:
  /// **'Optional, generated when empty'**
  String get projectIdOptionalHint;

  /// Label of the url of a project
  ///
  /// In en, this message translates to:
  /// **'Url'**
  String get projectUrl;

  /// Section of the project details (id, url)
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get projectDetailsSection;

  /// Label of the role of the signed in user on the project
  ///
  /// In en, this message translates to:
  /// **'Your role'**
  String get projectYourRole;

  /// Pill of a project known from firestore only
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get projectNotSyncedYet;

  /// Title of the users screen and of its row on the project screen
  ///
  /// In en, this message translates to:
  /// **'Users'**
  String get projectUsersTitle;

  /// Row opening the share screen
  ///
  /// In en, this message translates to:
  /// **'Share / invite'**
  String get projectShareInvite;

  /// Line under the share row
  ///
  /// In en, this message translates to:
  /// **'Invite by link or by email'**
  String get projectShareInviteDetail;

  /// Line under the leave row
  ///
  /// In en, this message translates to:
  /// **'You will no longer see this project'**
  String get projectLeaveDetail;

  /// Line under the delete row
  ///
  /// In en, this message translates to:
  /// **'Removes the project for everyone'**
  String get projectDeleteDetail;

  /// Above the role choice of a new invite
  ///
  /// In en, this message translates to:
  /// **'The role given by the invite'**
  String get projectInviteRoleInformation;

  /// Button creating an invite link
  ///
  /// In en, this message translates to:
  /// **'Generate an invite'**
  String get projectInviteGenerate;

  /// Label of the invite id
  ///
  /// In en, this message translates to:
  /// **'Invite ID'**
  String get projectInviteIdLabel;

  /// Shown once an invite was accepted
  ///
  /// In en, this message translates to:
  /// **'Invite accepted'**
  String get projectInviteAccepted;

  /// Above the role choice of an existing invite an admin can change
  ///
  /// In en, this message translates to:
  /// **'The role given, editable by an admin'**
  String get projectInviteRoleEdit;

  /// Copy button
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copyButtonLabel;

  /// Snack bar after copying a link
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get linkCopied;

  /// Title of the warning shown when adding a person who has an access already
  ///
  /// In en, this message translates to:
  /// **'Already has access'**
  String get accessExistingTitle;

  /// A person being added has an access already, with its role
  ///
  /// In en, this message translates to:
  /// **'{name} already has access: {role}.'**
  String accessExisting(String name, String role);

  /// What changing the access a person already has does
  ///
  /// In en, this message translates to:
  /// **'Changing it replaces this role with: {role}.'**
  String accessExistingChangeInformation(String role);

  /// Button changing the access a person already has
  ///
  /// In en, this message translates to:
  /// **'Change the access'**
  String get accessExistingChange;

  /// Title of the dialog removing a user access
  ///
  /// In en, this message translates to:
  /// **'Remove the user'**
  String get accessRemoveUser;

  /// Content of the dialog removing a user access
  ///
  /// In en, this message translates to:
  /// **'Remove this user from the project?'**
  String get accessRemoveUserConfirm;

  /// Title of the dashboard home page
  ///
  /// In en, this message translates to:
  /// **'Festenao Dashboard'**
  String get dashboardHomeTitle;

  /// Header of the dashboard home page
  ///
  /// In en, this message translates to:
  /// **'Welcome to Festenao Dashboard'**
  String get dashboardWelcome;

  /// Tooltip of the account button of the home page
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get dashboardAccount;

  /// Row opening the logs explorer
  ///
  /// In en, this message translates to:
  /// **'Logs'**
  String get dashboardLogs;

  /// Line under the logs row
  ///
  /// In en, this message translates to:
  /// **'Explorer and playground'**
  String get dashboardLogsDetail;

  /// Row opening the debug screen (debug builds)
  ///
  /// In en, this message translates to:
  /// **'Debug'**
  String get dashboardDebug;

  /// Section of the projects of the signed in user on the home page
  ///
  /// In en, this message translates to:
  /// **'Your projects'**
  String get dashboardYourProjects;

  /// Unsaved changes dialog content when the screen cannot save from the dialog
  ///
  /// In en, this message translates to:
  /// **'You have unsaved changes\n\nYou can continue editing by choosing cancel or quit edition and discard your changes'**
  String get editLeaveWithoutSaving;

  /// Section and screen title of the urls of a project (/p/<slug>)
  ///
  /// In en, this message translates to:
  /// **'Urls'**
  String get projectUrls;

  /// Subtitle of the project urls row
  ///
  /// In en, this message translates to:
  /// **'The addresses opening the project'**
  String get projectUrlsDetail;

  /// Shown when a project has no slug
  ///
  /// In en, this message translates to:
  /// **'No url of its own: the project opens at its id'**
  String get projectUrlsNone;

  /// Pill of the current (canonical) url of a project
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get projectUrlCurrent;

  /// Menu action making an url the canonical one
  ///
  /// In en, this message translates to:
  /// **'Make it the current url'**
  String get projectUrlMakeCurrent;

  /// Menu action removing an url of a project
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get projectUrlRemove;

  /// Confirmation before removing an url
  ///
  /// In en, this message translates to:
  /// **'Remove {url}? Its links stop working and anyone may take it.'**
  String projectUrlRemoveConfirm(String url);

  /// Button adding the typed url to a project
  ///
  /// In en, this message translates to:
  /// **'Add the url'**
  String get projectUrlAdd;

  /// Shown to a user without the slug right
  ///
  /// In en, this message translates to:
  /// **'Only the app admins and the users allowed to choose the urls change them.'**
  String get projectUrlNotAllowed;

  /// Title of the app admin screen listing every slug
  ///
  /// In en, this message translates to:
  /// **'Urls in use'**
  String get slugsTitle;

  /// Subtitle of the row opening the urls in use
  ///
  /// In en, this message translates to:
  /// **'Every /p/ address of the app'**
  String get slugsDetail;

  /// Empty list of slugs
  ///
  /// In en, this message translates to:
  /// **'No url yet'**
  String get slugsEmpty;

  /// Pill of a slug that is not the current url of its entity
  ///
  /// In en, this message translates to:
  /// **'Alias'**
  String get slugAlias;

  /// Action deleting a slug
  ///
  /// In en, this message translates to:
  /// **'Release'**
  String get slugRelease;

  /// Confirmation before releasing a slug
  ///
  /// In en, this message translates to:
  /// **'Release {url}? Its links stop working and anyone may take it.'**
  String slugReleaseConfirm(String url);

  /// Title of the screen managing who has an access to a project
  ///
  /// In en, this message translates to:
  /// **'Access'**
  String get entityAccessTitle;

  /// Subtitle of the entry opening the access screen
  ///
  /// In en, this message translates to:
  /// **'Who can open and edit it, by email or invite'**
  String get entityAccessEntrySubtitle;

  /// Information at the top of the access screen
  ///
  /// In en, this message translates to:
  /// **'Who can open and edit {name}: a reader reads it, an editor edits its content, an admin also manages this list. A person with an account is added right away, by email or account id; an email without an account is invited.'**
  String entityAccessInformation(String name);

  /// Section listing the people who have an access
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get entityAccessMembers;

  /// Button adding a person to a project
  ///
  /// In en, this message translates to:
  /// **'Add a person'**
  String get entityAccessAdd;

  /// Field of the person to add: an email, or the id of an account
  ///
  /// In en, this message translates to:
  /// **'Email or account id'**
  String get entityAccessEmailOrIdLabel;

  /// Error when the field of the person to add is empty
  ///
  /// In en, this message translates to:
  /// **'Enter an email address or an account id'**
  String get entityAccessInvalid;

  /// Error when adding an account id that does not exist
  ///
  /// In en, this message translates to:
  /// **'No account with the id {id}'**
  String entityAccessNoAccountId(String id);

  /// Confirmation before giving an access to an account found by its id
  ///
  /// In en, this message translates to:
  /// **'Give {name} the role {role}?'**
  String entityAccessConfirmAdd(String name, String role);

  /// Button of the confirmation giving an access
  ///
  /// In en, this message translates to:
  /// **'Give the access'**
  String get entityAccessGive;

  /// Message once a person was given an access or a new role
  ///
  /// In en, this message translates to:
  /// **'{name} has the role {role}'**
  String entityAccessRoleSet(String name, String role);

  /// Menu action removing the access of a person
  ///
  /// In en, this message translates to:
  /// **'Remove the access'**
  String get entityAccessRemove;

  /// Confirmation before removing the access of a person
  ///
  /// In en, this message translates to:
  /// **'Remove the access of {name}?'**
  String entityAccessRemoveConfirm(String name);

  /// Badge of a person whose account is disabled
  ///
  /// In en, this message translates to:
  /// **'Disabled account'**
  String get entityAccessDisabled;

  /// Title of the dialog giving the invitation message to send
  ///
  /// In en, this message translates to:
  /// **'Send the invitation'**
  String get entityAccessInviteSavedTitle;

  /// Explains that the invite must be sent by the admin
  ///
  /// In en, this message translates to:
  /// **'The invite is saved but the app sends no email: send this message to {email} yourself. The person accepts the invite once signed in with that address.'**
  String entityAccessInviteSavedInfo(String email);

  /// Subject of the invitation message
  ///
  /// In en, this message translates to:
  /// **'Invitation: {name}'**
  String entityAccessInviteSubject(String name);

  /// Body of the invitation message, with the url of the app
  ///
  /// In en, this message translates to:
  /// **'Hello,\n\nI invite you to {name}, as {role}.\n\nSign in with {email} to accept the invitation:\n{url}'**
  String entityAccessInviteBody(
    String name,
    String role,
    String email,
    String url,
  );

  /// Body of the invitation message, without the url of the app
  ///
  /// In en, this message translates to:
  /// **'Hello,\n\nI invite you to {name}, as {role}.\n\nSign in to the app with {email} to accept the invitation.'**
  String entityAccessInviteBodyNoLink(String name, String role, String email);

  /// Button opening the mail app with the invitation message
  ///
  /// In en, this message translates to:
  /// **'Open my mail app'**
  String get entityAccessOpenMail;

  /// Message once the invitation message is copied
  ///
  /// In en, this message translates to:
  /// **'Message copied'**
  String get entityAccessMessageCopied;

  /// Action of a pending invite: the message to send
  ///
  /// In en, this message translates to:
  /// **'Send the invitation'**
  String get entityAccessSendInvite;

  /// Section of the app admins screen listing the users allowed to publish
  ///
  /// In en, this message translates to:
  /// **'Publishers'**
  String get appUsersPublishers;

  /// Information of the publishers section
  ///
  /// In en, this message translates to:
  /// **'Allowed to publish the sites of their projects; the admins always are.'**
  String get appUsersPublishersInformation;

  /// Note when the app does not require the publish right yet
  ///
  /// In en, this message translates to:
  /// **'For now everyone publishes: this right applies once the app requires it.'**
  String get appUsersPublishOpen;

  /// The grant allowing a user to publish
  ///
  /// In en, this message translates to:
  /// **'Publisher'**
  String get appUsersPublisher;

  /// Menu action withdrawing the publish right
  ///
  /// In en, this message translates to:
  /// **'Withdraw publishing'**
  String get appUsersPublishWithdraw;

  /// Confirmation before withdrawing the publish right
  ///
  /// In en, this message translates to:
  /// **'Withdraw publishing from {name}?'**
  String appUsersPublishWithdrawConfirm(String name);

  /// Message once a user may publish
  ///
  /// In en, this message translates to:
  /// **'{name} may publish now'**
  String appUsersPublishGranted(String name);

  /// Section of the app admins screen listing the users allowed to create projects
  ///
  /// In en, this message translates to:
  /// **'Creators'**
  String get appUsersCreators;

  /// Information of the creators section
  ///
  /// In en, this message translates to:
  /// **'Allowed to create projects, within their create limit; the admins always are.'**
  String get appUsersCreatorsInformation;

  /// The grant allowing a user to create projects
  ///
  /// In en, this message translates to:
  /// **'Creator'**
  String get appUsersCreator;

  /// Menu action withdrawing the create right
  ///
  /// In en, this message translates to:
  /// **'Withdraw creating'**
  String get appUsersCreateWithdraw;

  /// Confirmation before withdrawing the create right
  ///
  /// In en, this message translates to:
  /// **'Withdraw creating from {name}? Their projects stay theirs.'**
  String appUsersCreateWithdrawConfirm(String name);

  /// Message once a user may create projects
  ///
  /// In en, this message translates to:
  /// **'{name} may create projects now'**
  String appUsersCreateGranted(String name);

  /// Title of the dialog shown when the server needs a verified email (create, join, accept an invite)
  ///
  /// In en, this message translates to:
  /// **'Verify your email'**
  String get verifiedEmailRequiredTitle;

  /// Message of the dialog shown when the server needs a verified email
  ///
  /// In en, this message translates to:
  /// **'This needs a verified email: confirm your address with the link of a verification email, then try again.'**
  String get verifiedEmailRequiredMessage;

  /// Button opening the email verification screen (send the email again, check)
  ///
  /// In en, this message translates to:
  /// **'Verify my email'**
  String get verifiedEmailRequiredVerifyButton;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
