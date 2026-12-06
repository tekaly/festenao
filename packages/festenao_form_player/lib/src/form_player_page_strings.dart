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
    demoForms: 'Demo forms',
  );

  /// The texts of the language [languageCode] (`fr`, `en`), English for
  /// another one.
  static FormPlayerPageStrings of(String? languageCode) =>
      languageCode == 'fr' ? fr : en;
}
