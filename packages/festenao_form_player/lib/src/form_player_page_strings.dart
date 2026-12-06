/// The texts of the page around the player (loading, a missing form, an
/// error), in the language of the form once read, of the browser before:
/// [FormPlayerPageStrings.of]. The texts of the player itself are
/// `FormPlayerStrings` (festenao_form_funi).
class FormPlayerPageStrings {
  /// Shown while the form loads.
  final String loading;

  /// Shown at an address that names no form.
  final String noForm;

  /// Shown for a form that does not exist, or no longer.
  final String notFound;

  /// Shown when the form could not be read, above [retry].
  final String loadError;

  /// The button that reads the form again.
  final String retry;

  /// Shown for a form that opens later.
  final String notYetOpen;

  /// Shown above the questions when the answers were refused because the
  /// form changed while they were given.
  final String formChanged;

  /// Shown above the answers kept on the device that are not sent yet (the
  /// network failed).
  final String notSent;

  /// Shown when the answers kept on the device from an earlier visit were
  /// just sent.
  final String sentEarlier;

  /// Shown above a form read from the device, the server out of reach.
  final String offline;

  /// The title of the list of the demo forms (a page without a server).
  final String demoForms;

  /// The texts of a page; see [fr] and [en].
  const FormPlayerPageStrings({
    required this.loading,
    required this.noForm,
    required this.notFound,
    required this.loadError,
    required this.retry,
    required this.notYetOpen,
    required this.formChanged,
    required this.notSent,
    required this.sentEarlier,
    required this.offline,
    required this.demoForms,
  });

  /// French.
  static const fr = FormPlayerPageStrings(
    loading: 'Chargement…',
    noForm: 'Cette adresse ne mène à aucun formulaire.',
    notFound: "Ce formulaire n'existe pas ou n'est plus en ligne.",
    loadError:
        "Le formulaire n'a pas pu être chargé. Vérifiez la connexion et "
        'réessayez.',
    retry: 'Réessayer',
    notYetOpen: "Ce formulaire n'est pas encore ouvert.",
    formChanged:
        'Le formulaire a changé pendant que vous répondiez : vérifiez vos '
        'réponses, puis envoyez-les de nouveau.',
    notSent:
        'Vos réponses ne sont pas encore envoyées. Elles restent sur cet '
        'appareil : envoyez-les quand la connexion revient, ou rouvrez cette '
        'page plus tard.',
    sentEarlier:
        'Les réponses gardées sur cet appareil lors de votre dernière visite '
        'viennent de partir.',
    offline:
        'Pas de connexion : voici le formulaire tel que cet appareil '
        "l'a gardé.",
    demoForms: 'Formulaires de démonstration',
  );

  /// English.
  static const en = FormPlayerPageStrings(
    loading: 'Loading…',
    noForm: 'This address leads to no form.',
    notFound: 'This form does not exist or is no longer online.',
    loadError: 'The form could not be loaded. Check the connection and retry.',
    retry: 'Retry',
    notYetOpen: 'This form is not open yet.',
    formChanged:
        'The form changed while you were answering: check your answers, '
        'then send them again.',
    notSent:
        'Your answers are not sent yet. They stay on this device: send them '
        'when the connection is back, or open this page again later.',
    sentEarlier:
        'The answers kept on this device at your last visit have just been '
        'sent.',
    offline: 'No connection: here is the form as this device kept it.',
    demoForms: 'Demo forms',
  );

  /// The texts of the language [languageCode] (`fr`, `en`), English for
  /// another one.
  static FormPlayerPageStrings of(String? languageCode) =>
      languageCode == 'fr' ? fr : en;
}
