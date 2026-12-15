import 'package:festenao_form_common/festenao_form_api.dart'
    show
        formReportMessageMaxLength,
        formReportReasonOffensive,
        formReportReasonOther,
        formReportReasonScam,
        formReportReasonSpam,
        formReportReasons;
import 'package:funi_ui/funi_ui_material.dart';
import 'package:funi_ui/link.dart';

import 'form_player_api.dart';

/// The texts of the about screen of the page (what the form is, what the
/// page keeps, reporting the form, the organizer's link), in the language
/// of the form once read, of the browser before: [FormPlayerAboutStrings.of].
class FormPlayerAboutStrings {
  /// The discreet link below a form opening the about screen.
  final String aboutLink;

  /// The title of the about screen.
  final String aboutTitle;

  /// The button going back to the form.
  final String back;

  /// Who made the form, when the app hosting it has a name: `{site}`
  /// stands for it.
  final String madeWithSite;

  /// Who made the form, the app hosting it unnamed.
  final String made;

  /// The title of what the page keeps on the device.
  final String deviceTitle;

  /// What the page keeps on the device.
  final String deviceText;

  /// The title of the report part.
  final String reportTitle;

  /// What a report is for.
  final String reportText;

  /// The reason [formReportReasonScam].
  final String reasonScam;

  /// The reason [formReportReasonOffensive].
  final String reasonOffensive;

  /// The reason [formReportReasonSpam].
  final String reasonSpam;

  /// The reason [formReportReasonOther].
  final String reasonOther;

  /// The label of the optional message of a report.
  final String reportMessage;

  /// The button sending the report.
  final String reportSend;

  /// Shown once the report is sent.
  final String reportSent;

  /// Shown when the report could not be sent.
  final String reportError;

  /// The discreet link to where the organizer manages the form.
  final String adminLink;

  /// The texts of an about screen; see [fr] and [en].
  const FormPlayerAboutStrings({
    required this.aboutLink,
    required this.aboutTitle,
    required this.back,
    required this.madeWithSite,
    required this.made,
    required this.deviceTitle,
    required this.deviceText,
    required this.reportTitle,
    required this.reportText,
    required this.reasonScam,
    required this.reasonOffensive,
    required this.reasonSpam,
    required this.reasonOther,
    required this.reportMessage,
    required this.reportSend,
    required this.reportSent,
    required this.reportError,
    required this.adminLink,
  });

  /// French.
  static const fr = FormPlayerAboutStrings(
    aboutLink: 'À propos de ce formulaire',
    aboutTitle: 'À propos de ce formulaire',
    back: 'Retour au formulaire',
    madeWithSite:
        'Ce formulaire a été créé par son organisateur avec {site}. Vos '
        "réponses vont à cet organisateur ; {site} ne fait qu'héberger le "
        'formulaire.',
    made:
        'Ce formulaire a été créé par son organisateur : vos réponses vont '
        'à cet organisateur.',
    deviceTitle: 'Ce que cette page garde sur votre appareil',
    deviceText:
        'Un identifiant au hasard (une réponse envoyée deux fois ne compte '
        "qu'une fois), les formulaires ouverts (pour les afficher sans "
        'connexion) et les réponses pas encore envoyées. Rien de plus.',
    reportTitle: 'Signaler ce formulaire',
    reportText:
        'Ce formulaire demande un mot de passe ou des coordonnées '
        'bancaires, ou son contenu est choquant ? Signalez-le.',
    reasonScam: 'Arnaque ou hameçonnage (mot de passe, paiement…)',
    reasonOffensive: 'Contenu choquant, haineux ou illégal',
    reasonSpam: 'Publicité ou spam',
    reasonOther: 'Autre chose',
    reportMessage: 'Précisez (facultatif)',
    reportSend: 'Envoyer le signalement',
    reportSent: 'Merci : votre signalement est envoyé.',
    reportError: "Le signalement n'a pas pu être envoyé. Réessayez.",
    adminLink: 'Organisateur ? Gérer ce formulaire',
  );

  /// English.
  static const en = FormPlayerAboutStrings(
    aboutLink: 'About this form',
    aboutTitle: 'About this form',
    back: 'Back to the form',
    madeWithSite:
        'This form was made by its organizer with {site}. Your answers go '
        'to its organizer; {site} only hosts the form.',
    made: 'This form was made by its organizer: your answers go to them.',
    deviceTitle: 'What this page keeps on your device',
    deviceText:
        'A random id (an answer sent twice counts once), the forms opened '
        '(to show them without a connection) and the answers not sent yet. '
        'Nothing else.',
    reportTitle: 'Report this form',
    reportText:
        'Does this form ask for a password or payment details, or is its '
        'content offensive? Report it.',
    reasonScam: 'Scam or phishing (password, payment…)',
    reasonOffensive: 'Offensive, hateful or illegal content',
    reasonSpam: 'Advertising or spam',
    reasonOther: 'Something else',
    reportMessage: 'Details (optional)',
    reportSend: 'Send the report',
    reportSent: 'Thank you: your report was sent.',
    reportError: 'The report could not be sent. Try again.',
    adminLink: 'Organizer? Manage this form',
  );

  /// The texts of the language [languageCode] (`fr`, `en`), English for
  /// another one.
  static FormPlayerAboutStrings of(String? languageCode) =>
      languageCode == 'fr' ? fr : en;

  /// The text of the reason [reason] (one of [formReportReasons]).
  String reasonText(String reason) => switch (reason) {
    formReportReasonScam => reasonScam,
    formReportReasonOffensive => reasonOffensive,
    formReportReasonSpam => reasonSpam,
    _ => reasonOther,
  };
}

/// The about screen of a form: who made it and where the answers go, what
/// the page keeps on the device, reporting it (when [reportApi] is given
/// and the form exists), and the discreet link of its organizer
/// ([adminUri]).
class FormPlayerAboutView extends StatefulWidget {
  /// The texts.
  final FormPlayerAboutStrings strings;

  /// The name of the form, none when null (a form not found).
  final String? formName;

  /// The name of the app hosting the forms, none when null.
  final String? siteName;

  /// Where the organizer manages the form, no link when null.
  final Uri? adminUri;

  /// The server taking the report, no report when null.
  final FormPlayerReportApi? reportApi;

  /// The project of the form.
  final String projectId;

  /// The form.
  final String formId;

  /// The respondent id of the device.
  final String respondentId;

  /// Goes back to the form.
  final void Function() onBack;

  /// The about screen of the form [formId] of the project [projectId].
  const FormPlayerAboutView({
    super.key,
    required this.strings,
    required this.projectId,
    required this.formId,
    required this.respondentId,
    required this.onBack,
    this.formName,
    this.siteName,
    this.adminUri,
    this.reportApi,
  });

  @override
  State<FormPlayerAboutView> createState() => _FormPlayerAboutViewState();
}

enum _ReportState { idle, sending, sent, failed }

class _FormPlayerAboutViewState extends State<FormPlayerAboutView> {
  String? _reason;
  late final _message = TextEditingController();
  var _state = _ReportState.idle;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _sendReport() async {
    var api = widget.reportApi;
    var reason = _reason;
    if (api == null || reason == null) {
      return;
    }
    setState(() => _state = _ReportState.sending);
    var message = _message.text.trim();
    try {
      await api.report(
        projectId: widget.projectId,
        formId: widget.formId,
        uid: widget.respondentId,
        reason: reason,
        message: message.isEmpty
            ? null
            : (message.length > formReportMessageMaxLength
                  ? message.substring(0, formReportMessageMaxLength)
                  : message),
      );
      if (mounted) {
        setState(() => _state = _ReportState.sent);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _state = _ReportState.failed);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    var strings = widget.strings;
    var theme = Theme.of(context);
    var textTheme = theme.textTheme;
    var colorScheme = theme.colorScheme;
    var site = widget.siteName;
    var formName = widget.formName;
    var adminUri = widget.adminUri;
    var reportable = widget.reportApi != null && formName != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const ValueKey('form_about_back'),
            onPressed: widget.onBack,
            child: Text(strings.back),
          ),
        ),
        const SizedBox(height: 8),
        Text(strings.aboutTitle, style: textTheme.headlineSmall),
        if (formName != null && formName.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(formName, style: textTheme.titleMedium),
        ],
        const SizedBox(height: 12),
        Text(
          site == null || site.isEmpty
              ? strings.made
              : strings.madeWithSite.replaceAll('{site}', site),
          style: textTheme.bodyLarge,
        ),
        const SizedBox(height: 20),
        Text(strings.deviceTitle, style: textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(strings.deviceText, style: textTheme.bodyMedium),
        if (reportable) ...[
          const SizedBox(height: 20),
          Text(strings.reportTitle, style: textTheme.titleMedium),
          const SizedBox(height: 4),
          if (_state == _ReportState.sent)
            Text(strings.reportSent, style: textTheme.bodyLarge)
          else ...[
            Text(strings.reportText, style: textTheme.bodyMedium),
            const SizedBox(height: 8),
            RadioGroup<String>(
              groupValue: _reason,
              onChanged: (value) => setState(() => _reason = value),
              child: Column(
                children: [
                  for (var reason in formReportReasons)
                    RadioListTile<String>(
                      value: reason,
                      title: Text(strings.reasonText(reason)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('form_report_message'),
              controller: _message,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: strings.reportMessage,
                border: const OutlineInputBorder(),
              ),
            ),
            if (_state == _ReportState.failed) ...[
              const SizedBox(height: 8),
              Text(
                strings.reportError,
                style: textTheme.bodyMedium.copyWith(color: colorScheme.error),
              ),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                key: const ValueKey('form_report_send'),
                onPressed: _reason == null || _state == _ReportState.sending
                    ? null
                    : _sendReport,
                child: Text(strings.reportSend),
              ),
            ),
          ],
        ],
        if (adminUri != null) ...[
          const SizedBox(height: 32),
          Link(
            uri: adminUri,
            builder: (context, followLink) {
              var text = Text(
                strings.adminLink,
                style: textTheme.bodySmall.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              );
              return followLink == null
                  ? text
                  : InkWell(
                      key: const ValueKey('form_about_admin'),
                      onTap: followLink,
                      child: text,
                    );
            },
          ),
        ],
      ],
    );
  }
}
