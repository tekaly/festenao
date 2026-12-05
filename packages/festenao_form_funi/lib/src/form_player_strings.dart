import 'package:festenao_form/festenao_form.dart';

/// The texts of the player around a form (its buttons, its errors), in the
/// language of the form: [FormPlayerStrings.of].
class FormPlayerStrings {
  /// The button that leaves the start screen.
  final String start;

  /// The button to the next question.
  final String next;

  /// The button to the previous question.
  final String back;

  /// The button that sends the answers.
  final String send;

  /// Shown while the answers are sent.
  final String sending;

  /// Shown when sending failed, above the button to try again.
  final String sendError;

  /// Shown above the send button once every question is passed.
  final String ready;

  /// The answer yes of a yes or no question.
  final String yes;

  /// The answer no of a yes or no question.
  final String no;

  /// The label of the free value of an "other" choice.
  final String other;

  /// The button that opens the date picker when no day is picked.
  final String pickDate;

  /// Shown once the answers are sent, when the form has no text for it.
  final String thankYou;

  /// Shown for a form that does not take answers.
  final String closed;

  /// The message of an error not listed in [errors].
  final String invalid;

  /// The message of each error code (`formAnswerError*`); `{limit}` is
  /// replaced by the bound of the error.
  final Map<String, String> errors;

  /// The texts of a player; see [fr] and [en].
  const FormPlayerStrings({
    required this.start,
    required this.next,
    required this.back,
    required this.send,
    required this.sending,
    required this.sendError,
    required this.ready,
    required this.yes,
    required this.no,
    required this.other,
    required this.pickDate,
    required this.thankYou,
    required this.closed,
    required this.invalid,
    required this.errors,
  });

  /// French.
  static const fr = FormPlayerStrings(
    start: 'Commencer',
    next: 'Suivant',
    back: 'Retour',
    send: 'Envoyer',
    sending: 'Envoi…',
    sendError: "L'envoi n'a pas abouti. Vérifiez la connexion et réessayez.",
    ready: 'Vos réponses sont prêtes.',
    yes: 'Oui',
    no: 'Non',
    other: 'Précisez',
    pickDate: 'Choisir une date',
    thankYou: 'Merci, vos réponses sont enregistrées.',
    closed: "Ce formulaire n'accepte plus de réponses.",
    invalid: 'Réponse non valide.',
    errors: {
      formAnswerErrorRequired: 'Une réponse est attendue.',
      formAnswerErrorOtherRequired: 'Précisez votre réponse.',
      formAnswerErrorChoice: "Ce choix n'existe plus.",
      formAnswerErrorTooLow: 'Au moins {limit}.',
      formAnswerErrorTooHigh: 'Au plus {limit}.',
      formAnswerErrorTooLong: '{limit} caractères au plus.',
      formAnswerErrorFormat: "Le format n'est pas le bon.",
      formAnswerErrorTooEarly: 'Pas avant le {limit}.',
      formAnswerErrorTooLate: 'Pas après le {limit}.',
    },
  );

  /// English.
  static const en = FormPlayerStrings(
    start: 'Start',
    next: 'Next',
    back: 'Back',
    send: 'Send',
    sending: 'Sending…',
    sendError: 'Sending failed. Check the connection and try again.',
    ready: 'Your answers are ready.',
    yes: 'Yes',
    no: 'No',
    other: 'Please specify',
    pickDate: 'Pick a date',
    thankYou: 'Thank you, your answers are saved.',
    closed: 'This form no longer takes answers.',
    invalid: 'Invalid answer.',
    errors: {
      formAnswerErrorRequired: 'An answer is needed.',
      formAnswerErrorOtherRequired: 'Please specify your answer.',
      formAnswerErrorChoice: 'This choice no longer exists.',
      formAnswerErrorTooLow: 'At least {limit}.',
      formAnswerErrorTooHigh: 'At most {limit}.',
      formAnswerErrorTooLong: '{limit} characters at most.',
      formAnswerErrorFormat: 'The format is not the expected one.',
      formAnswerErrorTooEarly: 'Not before {limit}.',
      formAnswerErrorTooLate: 'Not after {limit}.',
    },
  );

  /// The texts of [language] (`fr`, `en`), French for any other.
  static FormPlayerStrings of(String? language) => language == 'en' ? en : fr;

  /// The message of [error], its bound in place of `{limit}`.
  String error(FormAnswerError error) => (errors[error.code] ?? invalid)
      .replaceAll('{limit}', '${error.limit ?? error.dateLimit ?? ''}');
}
