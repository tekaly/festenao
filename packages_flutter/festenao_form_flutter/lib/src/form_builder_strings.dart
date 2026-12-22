import 'package:festenao_form/festenao_form.dart';
import 'package:material_ui/material_ui.dart';

/// The texts of the form builder, in English and in French (the language
/// of the app, not the one of a form).
class FormBuilderStrings {
  /// The language of the texts: `fr`, anything else is English.
  final String languageCode;

  /// The texts in the language [languageCode].
  const FormBuilderStrings(this.languageCode);

  /// The texts in the language of the app ([Localizations]), English
  /// without one.
  factory FormBuilderStrings.of(BuildContext context) => FormBuilderStrings(
    Localizations.maybeLocaleOf(context)?.languageCode ?? 'en',
  );

  String _t(String en, String fr) => languageCode == 'fr' ? fr : en;

  /// The title of the list of forms.
  String get forms => _t('Forms', 'Formulaires');

  /// A form without a name.
  String get unnamed => _t('Untitled form', 'Formulaire sans nom');

  /// The list is empty.
  String get noForm => _t(
    'No form yet. Create one to ask your questions.',
    'Aucun formulaire. Créez-en un pour poser vos questions.',
  );

  /// The button creating a form.
  String get newForm => _t('New form', 'Nouveau formulaire');

  /// The edit action.
  String get edit => _t('Edit', 'Modifier');

  /// The save action.
  String get save => _t('Save', 'Enregistrer');

  /// The cancel action.
  String get cancel => _t('Cancel', 'Annuler');

  /// The confirm action of a dialog.
  String get ok => _t('OK', 'OK');

  /// The delete action.
  String get delete => _t('Delete', 'Supprimer');

  /// The duplicate action.
  String get duplicate => _t('Duplicate', 'Dupliquer');

  /// The preview action: the form as a respondent sees it.
  String get preview => _t('Preview', 'Aperçu');

  /// The close action of a dialog.
  String get close => _t('Close', 'Fermer');

  /// The tab of the questions.
  String get questions => _t('Questions', 'Questions');

  /// The tab of the settings.
  String get settings => _t('Settings', 'Paramètres');

  /// The tab of the results.
  String get results => _t('Answers', 'Réponses');

  /// The form was not found (deleted on another device).
  String get formNotFound =>
      _t('This form no longer exists.', "Ce formulaire n'existe plus.");

  /// The form has no question.
  String get noQuestion =>
      _t('No question yet.', 'Aucune question pour le moment.');

  /// The button adding a question.
  String get addQuestion => _t('Add a question', 'Ajouter une question');

  /// The title of the picker of the type of a new question.
  String get pickType => _t('Type of question', 'Type de question');

  /// The name of the question [type].
  String typeName(String? type) => switch (type) {
    formQuestionTypeText => _t('Text', 'Texte'),
    formQuestionTypeInt => _t('Number', 'Nombre'),
    formQuestionTypeBool => _t('Yes or no', 'Oui ou non'),
    formQuestionTypeChoice => _t('One choice', 'Un choix'),
    formQuestionTypeChoiceMulti => _t('Several choices', 'Plusieurs choix'),
    formQuestionTypeDate => _t('Date', 'Date'),
    formQuestionTypeInformation => _t('Information', 'Information'),
    _ => _t('Unknown type', 'Type inconnu'),
  };

  /// What the question [type] asks, under its name in the picker.
  String typeHelp(String? type) => switch (type) {
    formQuestionTypeText => _t(
      'A free answer, short or long, or an email',
      'Une réponse libre, courte ou longue, ou un email',
    ),
    formQuestionTypeInt => _t(
      'A whole number, with bounds',
      'Un nombre entier, avec des bornes',
    ),
    formQuestionTypeBool => _t('Yes or no', 'Oui ou non'),
    formQuestionTypeChoice => _t(
      'One answer among several',
      'Une réponse parmi plusieurs',
    ),
    formQuestionTypeChoiceMulti => _t(
      'Any number of answers among several',
      'Autant de réponses que voulu parmi plusieurs',
    ),
    formQuestionTypeDate => _t('A day', 'Un jour'),
    formQuestionTypeInformation => _t(
      'A text to read, without answer',
      'Un texte à lire, sans réponse',
    ),
    _ => '',
  };

  /// The name of the form [status].
  String statusName(String? status) => switch (status) {
    formStatusOpen => _t('Open', 'Ouvert'),
    formStatusClosed => _t('Closed', 'Fermé'),
    _ => _t('Draft', 'Brouillon'),
  };

  /// What the form [status] means.
  String statusHelp(String? status) => switch (status) {
    formStatusOpen => _t(
      'Anyone with the link can answer.',
      'Toute personne qui a le lien peut répondre.',
    ),
    formStatusClosed => _t(
      'No more answers are taken; the ones received are kept.',
      'Plus aucune réponse; celles reçues sont conservées.',
    ),
    _ => _t(
      'Not visible yet: only you see it.',
      'Pas encore visible: vous seul le voyez.',
    ),
  };

  /// The address of the form its respondents open.
  String get formLink => _t('Link of the form', 'Lien du formulaire');

  /// The link of a form not open yet, or closed.
  String get formLinkNotOpen => _t(
    'Answers are taken once the form is open.',
    'Les réponses sont prises une fois le formulaire ouvert.',
  );

  /// The action copying the link.
  String get formLinkCopy => _t('Copy the link', 'Copier le lien');

  /// The link was copied.
  String get formLinkCopied => _t('Link copied', 'Lien copié');

  /// The action showing the QR code of the link.
  String get formLinkQr => _t('QR code', 'QR code');

  /// The action opening a form.
  String get openForm => _t('Open the form', 'Ouvrir le formulaire');

  /// The action closing a form.
  String get closeForm => _t('Close the form', 'Fermer le formulaire');

  /// The action opening a closed form again.
  String get reopenForm => _t('Open again', 'Rouvrir');

  /// A form with issues cannot be opened.
  String get fixBeforeOpen => _t(
    'Fix the questions below before opening the form.',
    "Corrigez les questions ci-dessous avant d'ouvrir le formulaire.",
  );

  /// The name of a form.
  String get name => _t('Name', 'Nom');

  /// The name of a form is needed.
  String get nameRequired => _t('Give it a name.', 'Donnez-lui un nom.');

  /// The welcome text of a form.
  String get welcome => _t('Welcome text', "Texte d'accueil");

  /// The description of a form.
  String get description => _t('Description', 'Description');

  /// The thank you text of a form.
  String get thankYou => _t('Thank you text', 'Texte de remerciement');

  /// Under a text the player shows as markdown (the welcome, the
  /// description, the thank you, an information).
  String get markdownHelper => _t(
    'Markdown: **bold**, *italic*, [link](https://…), - list',
    'Markdown : **gras**, *italique*, [lien](https://…), - liste',
  );

  /// The status of a form.
  String get status => _t('Status', 'Statut');

  /// The language of a form.
  String get language => _t('Language of the form', 'Langue du formulaire');

  /// The name of the language [code] of a form.
  String languageName(String? code) =>
      code == 'en' ? _t('English', 'Anglais') : _t('French', 'Français');

  /// The layout of a form.
  String get layout => _t('Layout', 'Présentation');

  /// The name of the form [layout].
  String layoutName(String? layout) => layout == formLayoutPage
      ? _t('All questions on one page', 'Toutes les questions sur une page')
      : _t('One question per screen', 'Une question par écran');

  /// When a form starts taking answers.
  String get openAt => _t('Opens on', 'Ouvre le');

  /// When a form stops taking answers.
  String get closeAt => _t('Closes on', 'Ferme le');

  /// No date set.
  String get noDate => _t('Not set', 'Non défini');

  /// The action removing a date.
  String get clear => _t('Clear', 'Effacer');

  /// The version of a form.
  String get version => _t('Version', 'Version');

  /// When a form was last changed.
  String get updated => _t('Last change', 'Dernière modification');

  /// The title of the editor of a new question.
  String get newQuestion => _t('New question', 'Nouvelle question');

  /// The title of the editor of a question.
  String get question => _t('Question', 'Question');

  /// The type of a question.
  String get type => _t('Type', 'Type');

  /// The id and the type are locked.
  String get locked => _t(
    'The form is open: the identifier and the type of an existing question '
        'no longer change.',
    "Le formulaire est ouvert: l'identifiant et le type d'une question "
        'existante ne changent plus.',
  );

  /// The text of a question.
  String get questionText => _t('Question', 'Question');

  /// The text of an information.
  String get informationText => _t('Text', 'Texte');

  /// The text of a question is needed.
  String get textRequired => _t('Write the question.', 'Écrivez la question.');

  /// The optional heading of a question.
  String get title => _t('Heading (optional)', 'Titre (facultatif)');

  /// The optional hint of a question.
  String get hint => _t('Help text (optional)', "Texte d'aide (facultatif)");

  /// The switch making an answer required.
  String get required => _t('An answer is required', 'Réponse obligatoire');

  /// The mark of a required question in a list.
  String get requiredShort => _t('Required', 'Obligatoire');

  /// The format of a text answer.
  String get textFormat => _t('Answer', 'Réponse');

  /// The name of the text [format] (null: one line).
  String textFormatName(String? format) => switch (format) {
    formTextFormatMultiline => _t('Several lines', 'Plusieurs lignes'),
    formTextFormatEmail => _t('Email', 'Email'),
    _ => _t('One line', 'Une ligne'),
  };

  /// The lowest number accepted.
  String get intMin => _t('Minimum', 'Minimum');

  /// The highest number accepted.
  String get intMax => _t('Maximum', 'Maximum');

  /// The numbers offered as buttons.
  String get intPresets =>
      _t('Suggested values (1, 2, 3)', 'Valeurs proposées (1, 2, 3)');

  /// A field holds something else than a whole number.
  String get notANumber => _t('A whole number.', 'Un nombre entier.');

  /// The minimum is over the maximum.
  String get rangeError =>
      _t('The minimum is over the maximum.', 'Le minimum dépasse le maximum.');

  /// The first day accepted.
  String get dateMin => _t('Not before', 'Pas avant le');

  /// The last day accepted.
  String get dateMax => _t('Not after', 'Pas après le');

  /// The choices of a question.
  String get choices => _t('Choices', 'Choix');

  /// The text of a choice.
  String get choiceText => _t('Choice', 'Choix');

  /// The button adding a choice.
  String get addChoice => _t('Add a choice', 'Ajouter un choix');

  /// The toggle of a choice asking to specify (other).
  String get choiceOther => _t('Ask to specify', 'Demander de préciser');

  /// A choice question needs choices.
  String get choicesRequired => _t(
    'Add at least one choice with a text.',
    'Ajoutez au moins un choix avec un texte.',
  );

  /// The section of the conditions.
  String get showIf => _t('Show if', 'Afficher si');

  /// A question without condition.
  String get alwaysShown => _t('Always shown', 'Toujours affichée');

  /// The button adding a condition.
  String get addCondition => _t('Add a condition', 'Ajouter une condition');

  /// No earlier question a condition could look at.
  String get noConditionSource => _t(
    'No question before this one to depend on.',
    'Aucune question avant celle-ci dont dépendre.',
  );

  /// The question a condition looks at.
  String get conditionQuestion => _t('Question', 'Question');

  /// A condition met by any answer.
  String get anyAnswer => _t('has an answer', 'a une réponse');

  /// Several conditions: any of them shows the question.
  String get conditionsOr => _t(
    'Shown when any of these holds.',
    "Affichée dès que l'une est remplie.",
  );

  /// The answer yes.
  String get yes => _t('Yes', 'Oui');

  /// The answer no.
  String get no => _t('No', 'Non');

  /// The advanced section of a question.
  String get advanced => _t('Advanced', 'Avancé');

  /// The identifier of a question.
  String get id => _t('Identifier', 'Identifiant');

  /// What an identifier is for.
  String get idHelp => _t(
    'Names the answer in the exports. Letters, digits, _ and -.',
    'Nomme la réponse dans les exports. Lettres, chiffres, _ et -.',
  );

  /// An identifier that is not valid.
  String get idInvalid => _t(
    'Letters, digits, _ and - only, 40 at most.',
    'Lettres, chiffres, _ et - seulement, 40 au plus.',
  );

  /// An identifier another question has.
  String get idTaken => _t(
    'Another question has this identifier.',
    'Une autre question a cet identifiant.',
  );

  /// The tags of a question.
  String get tags =>
      _t('Tags (email, phone...)', 'Étiquettes (email, phone...)');

  /// The column of a question in a sheet.
  String get sheetColumn => _t('Sheet column', 'Colonne de la feuille');

  /// The dialog asking what to do with unsaved changes.
  String get unsavedTitle =>
      _t('Unsaved changes', 'Modifications non enregistrées');

  /// The text of the unsaved changes dialog.
  String get unsavedText =>
      _t('Leave without saving?', 'Quitter sans enregistrer ?');

  /// The action leaving without saving.
  String get discard => _t('Discard', 'Abandonner');

  /// The action staying on the screen.
  String get stay => _t('Stay', 'Rester');

  /// The confirmation of the deletion of the form [name].
  String deleteFormConfirm(String name) => _t(
    'Delete the form "$name"? Its answers stay on the server.',
    'Supprimer le formulaire « $name » ? Ses réponses restent sur le serveur.',
  );

  /// The confirmation of the deletion of a question.
  String get deleteQuestionConfirm =>
      _t('Delete this question?', 'Supprimer cette question ?');

  /// An open form cannot be saved with issues.
  String get openWithIssues => _t(
    'An open form cannot be saved with these problems. Fix them, or set it '
        'back to draft.',
    'Un formulaire ouvert ne peut pas être enregistré avec ces problèmes. '
        'Corrigez-les, ou repassez-le en brouillon.',
  );

  /// The count of questions of a form.
  String questionCount(int count) => switch (count) {
    0 => _t('No question', 'Aucune question'),
    1 => _t('1 question', '1 question'),
    _ => _t('$count questions', '$count questions'),
  };

  /// The message of the definition issue [code] ([choiceId] when it is
  /// about a choice).
  String issue(String code, {String? choiceId}) => switch (code) {
    formIssueQuestionIdMissing => _t(
      'The question has no identifier.',
      "La question n'a pas d'identifiant.",
    ),
    formIssueQuestionIdInvalid => idInvalid,
    formIssueQuestionIdDuplicate => idTaken,
    formIssueTypeUnknown => _t(
      'The type of the question is unknown.',
      'Le type de la question est inconnu.',
    ),
    formIssueChoicesMissing => _t(
      'The question has no choice.',
      "La question n'a aucun choix.",
    ),
    formIssueChoiceIdMissing => _t(
      'A choice has no identifier.',
      "Un choix n'a pas d'identifiant.",
    ),
    formIssueChoiceIdDuplicate => _t(
      'Two choices have the identifier "$choiceId".',
      'Deux choix ont l\'identifiant « $choiceId ».',
    ),
    formIssueConditionQuestion => _t(
      'A condition depends on a question that is missing or placed after.',
      "Une condition dépend d'une question absente ou placée après.",
    ),
    formIssueConditionChoice => _t(
      'A condition depends on a choice that no longer exists.',
      "Une condition dépend d'un choix qui n'existe plus.",
    ),
    formIssueRange => rangeError,
    _ => code,
  };

  /// The entries could not be read.
  String get resultsError => _t(
    'The answers could not be read.',
    "Les réponses n'ont pas pu être lues.",
  );

  /// The retry action.
  String get retry => _t('Try again', 'Réessayer');

  /// No entry yet.
  String get noEntry => _t('No answer yet.', 'Aucune réponse pour le moment.');

  /// The count of entries.
  String entryCount(int count) => switch (count) {
    0 => noEntry,
    1 => _t('1 answer', '1 réponse'),
    _ => _t('$count answers', '$count réponses'),
  };

  /// The section of the summary.
  String get summary => _t('Summary', 'Résumé');

  /// The section of the entries.
  String get entries => _t('Each answer', 'Chaque réponse');

  /// The toggle showing the test entries.
  String get showTests =>
      _t('Show the test answers', 'Afficher les réponses de test');

  /// The mark of a test entry.
  String get test => _t('Test', 'Test');

  /// The count of answers of a question.
  String answered(int count) =>
      _t('$count answered', '$count ${count > 1 ? 'réponses' : 'réponse'}');

  /// The average of a number question.
  String get average => _t('Average', 'Moyenne');

  /// The sum of a number question.
  String get total => _t('Total', 'Total');

  /// The confirmation of the deletion of an entry.
  String get deleteEntryConfirm =>
      _t('Delete this answer?', 'Supprimer cette réponse ?');

  /// The deletion of an entry whose Google sheet is written on demand.
  String get deleteEntrySheet => _t(
    'Its row stays in the linked spreadsheet until you press "$sheetSync".',
    'Sa ligne reste dans la feuille liée tant que vous ne touchez pas '
        '« $sheetSync ».',
  );

  /// An entry of a version of the form that is not the current one.
  String entryVersion(int? version) =>
      _t('Form version $version', 'Version $version du formulaire');

  /// The note of the preview: nothing is sent.
  String get previewNote =>
      _t('A preview: nothing is sent.', "Un aperçu: rien n'est envoyé.");

  /// The refresh action.
  String get refresh => _t('Refresh', 'Actualiser');

  /// The csv export of the answers.
  String get exportCsv => _t('Export as csv', 'Exporter en csv');

  /// The csv export is ready (its file name).
  String exportCsvDone(String filename) =>
      _t('Exported: $filename', 'Exporté : $filename');

  /// The csv export failed.
  String get exportCsvError => _t(
    'The answers could not be exported.',
    "Les réponses n'ont pas pu être exportées.",
  );

  /// The title of the Google Sheets section.
  String get sheetTitle => _t('Google Sheets', 'Google Sheets');

  /// No spreadsheet linked yet.
  String get sheetNone => _t(
    'Keep the answers in a Google spreadsheet of yours, updated by the server.',
    'Gardez les réponses dans une feuille Google Sheets à vous, tenue à '
        'jour par le serveur.',
  );

  /// The link action.
  String get sheetLink => _t('Link a spreadsheet', 'Lier une feuille');

  /// The open action of the spreadsheet.
  String get sheetOpen => _t('Open', 'Ouvrir');

  /// The sync action.
  String get sheetSync => _t('Write again', 'Synchroniser');

  /// The settings action.
  String get sheetSettings => _t('Settings', 'Réglages');

  /// The unlink action.
  String get sheetUnlink => _t('Unlink', 'Délier');

  /// The confirmation of the unlink.
  String get sheetUnlinkConfirm => _t(
    'Unlink this spreadsheet? It keeps what it holds; new answers are no '
        'longer written there.',
    'Délier cette feuille ? Elle garde ce qu’elle contient ; les nouvelles '
        'réponses n’y sont plus écrites.',
  );

  /// The first step of the link: create the spreadsheet.
  String get sheetStepCreate => _t(
    '1. Create a spreadsheet in Google Sheets (sheets.new).',
    '1. Créez une feuille dans Google Sheets (sheets.new).',
  );

  /// The second step: share it with the server.
  String get sheetStepShare => _t(
    '2. Share it, as an editor, with this address:',
    '2. Partagez-la, en tant qu’éditeur, avec cette adresse :',
  );

  /// The third step: paste its link.
  String get sheetStepPaste =>
      _t('3. Paste its link here.', '3. Collez son lien ici.');

  /// The address is copied.
  String get sheetAddressCopied => _t('Address copied', 'Adresse copiée');

  /// The field of the link of the spreadsheet.
  String get sheetUrl => _t('Link of the spreadsheet', 'Lien de la feuille');

  /// The link is not one of a spreadsheet.
  String get sheetUrlInvalid => _t(
    'Not the link of a Google spreadsheet.',
    "Ce n'est pas le lien d'une feuille Google Sheets.",
  );

  /// The field of the tab.
  String get sheetTab => _t('Tab', 'Onglet');

  /// The help of the tab field.
  String sheetTabHint(String tab) => _t(
    '"$tab" when empty. Created when missing, rewritten at each sync: keep '
        'your own work in other tabs.',
    '« $tab » si vide. Créé s’il manque, réécrit à chaque synchronisation : '
        'gardez votre travail dans d’autres onglets.',
  );

  /// The toggle adding each new answer at once.
  String get sheetAuto => _t(
    'Add each new answer at once',
    'Ajouter chaque nouvelle réponse aussitôt',
  );

  /// The tab and the spreadsheet linked.
  String sheetLinked(String title, String tab) =>
      _t('$title, tab "$tab"', '$title, onglet « $tab »');

  /// Each new answer is added.
  String get sheetAutoOn =>
      _t('Each new answer is added.', 'Chaque nouvelle réponse est ajoutée.');

  /// The answers are written on demand.
  String get sheetAutoOff =>
      _t('Written when you sync.', 'Écrites quand vous synchronisez.');

  /// The last write (its time, its rows).
  String sheetSynced(String time, int rows) => _t(
    'Last written $time, $rows ${rows == 1 ? 'answer' : 'answers'}',
    'Écrite le $time, $rows ${rows > 1 ? 'réponses' : 'réponse'}',
  );

  /// The last write failed.
  String sheetFailed(String error) =>
      _t('Last write failed: $error', 'Dernière écriture échouée : $error');

  /// The spreadsheet is not shared with the server.
  String sheetNotShared(String? address) => _t(
    'The spreadsheet is not shared with ${address ?? 'the server'} as an '
        'editor.',
    "La feuille n'est pas partagée avec ${address ?? 'le serveur'} en tant "
        'qu’éditeur.',
  );

  /// The spreadsheet is linked to another form.
  String get sheetTaken => _t(
    'This spreadsheet is linked to another form.',
    'Cette feuille est déjà liée à un autre formulaire.',
  );

  /// No such spreadsheet.
  String get sheetNotFound => _t(
    'Spreadsheet not found: check its link.',
    'Feuille introuvable : vérifiez son lien.',
  );

  /// Google Sheets could not be reached.
  String get sheetUnavailable => _t(
    'Google Sheets could not be reached, try again later.',
    "Google Sheets n'a pas pu être joint, réessayez plus tard.",
  );

  /// The answers were written.
  String get sheetWritten => _t('Answers written', 'Réponses écrites');

  /// The title of the reports of the forms.
  String get reports => _t('Reports', 'Signalements');

  /// No report (to handle).
  String get noReport =>
      _t('No report to handle.', 'Aucun signalement à traiter.');

  /// The reports could not be read.
  String get reportsError => _t(
    'The reports could not be read.',
    "Les signalements n'ont pas pu être lus.",
  );

  /// The switch showing the reports already handled.
  String get showHandled => _t('Handled too', 'Traités aussi');

  /// A report handled.
  String get reportHandled => _t('Handled', 'Traité');

  /// A report to handle.
  String get reportToHandle => _t('To handle', 'À traiter');

  /// The action marking a report handled.
  String get markHandled => _t('Mark handled', 'Marquer traité');

  /// The action marking a report to handle again.
  String get markToHandle => _t('To handle again', 'À traiter de nouveau');

  /// A report could not be changed.
  String get reportSetError => _t(
    'The report could not be changed.',
    "Le signalement n'a pas pu être modifié.",
  );

  /// The text of the reason [reason] of a report (one of
  /// `formReportReasons`), the reason itself when unknown.
  String reportReason(String? reason) => switch (reason) {
    'scam' => _t(
      'Scam or phishing (password, payment…)',
      'Arnaque ou hameçonnage (mot de passe, paiement…)',
    ),
    'offensive' => _t(
      'Offensive, hateful or illegal content',
      'Contenu choquant, haineux ou illégal',
    ),
    'spam' => _t('Advertising or spam', 'Publicité ou spam'),
    'other' => _t('Something else', 'Autre chose'),
    _ => reason ?? '',
  };
}
