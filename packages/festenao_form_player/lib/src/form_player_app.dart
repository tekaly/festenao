import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_api.dart'
    show ApiFormAddEntryResultExt, ApiFormGetResult;
import 'package:festenao_form_funi/festenao_form_funi.dart';
import 'package:funi_ui/funi_ui_material.dart';
import 'package:funi_ui/link.dart';

import 'form_player_api.dart';
import 'form_player_page_strings.dart';
import 'form_player_route.dart';

/// The seed color of the default theme of the page.
const formPlayerSeedColor = Color(0xFF2E7D5B);

/// The widest the column of a form gets.
const formPlayerMaxWidth = 560.0;

/// The public page of the forms of a server: `<projectId>/<formId>` in
/// the folder of the page (`/f/` on its hosts) reads the form through [api], plays it (the funi player,
/// `FormPlayerView`) and sends its answers; any other url says it leads to
/// no form (and lists the demo forms when [api] is the demo). The url is
/// only read, never changed.
class FormPlayerApp extends StatefulWidget {
  /// The server of the forms.
  final FormPlayerApi api;

  /// The id of the respondent, kept by the device (see
  /// `formPlayerNewRespondentId`).
  final String respondentId;

  /// The title of the page until a form is read (then the form's name).
  final String title;

  /// The theme, a light one from [formPlayerSeedColor] when null.
  final ThemeData? theme;

  /// The dark theme, from [formPlayerSeedColor] when null and [theme] too.
  final ThemeData? darkTheme;

  /// The language of the page before a form is read (the form's then),
  /// the device's when null.
  final Locale? locale;

  /// The page of the forms of [api], for the respondent [respondentId].
  const FormPlayerApp({
    super.key,
    required this.api,
    required this.respondentId,
    this.title = 'Form',
    this.theme,
    this.darkTheme,
    this.locale,
  });

  @override
  State<FormPlayerApp> createState() => _FormPlayerAppState();
}

class _FormPlayerAppState extends State<FormPlayerApp> {
  late final _delegate = _FormPlayerRouterDelegate(this);
  String? _formName;

  void _setFormName(String? name) {
    if (mounted && name != _formName) {
      setState(() => _formName = name);
    }
  }

  @override
  void dispose() {
    _delegate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var theme = widget.theme;
    var name = _formName;
    return MaterialApp.router(
      title: (name == null || name.isEmpty) ? widget.title : name,
      theme:
          theme ??
          ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: formPlayerSeedColor),
          ),
      darkTheme:
          widget.darkTheme ??
          (theme != null
              ? null
              : ThemeData(
                  colorScheme: ColorScheme.fromSeed(
                    seedColor: formPlayerSeedColor,
                    brightness: Brightness.dark,
                  ),
                )),
      locale: widget.locale,
      supportedLocales: const [Locale('en'), Locale('fr')],
      routerDelegate: _delegate,
      routeInformationParser: const FormPlayerRouteParser(),
    );
  }
}

/// The page of the route of the url. No navigation inside the page: a url
/// typed in (or back, forward) is the only change.
class _FormPlayerRouterDelegate extends RouterDelegate<FormPlayerRoute>
    with ChangeNotifier {
  final _FormPlayerAppState _app;
  var _route = const FormPlayerRoute.none();

  _FormPlayerRouterDelegate(this._app);

  @override
  FormPlayerRoute get currentConfiguration => _route;

  @override
  Future<void> setNewRoutePath(FormPlayerRoute configuration) {
    _route = configuration;
    return SynchronousFuture<void>(null);
  }

  @override
  Future<bool> popRoute() => SynchronousFuture(false);

  @override
  Widget build(BuildContext context) {
    var route = _route;
    var app = _app.widget;
    if (!route.isForm) {
      return _NoFormPage(demo: app.api is FormPlayerApiDemo);
    }
    return _FormPage(
      key: ValueKey(route),
      api: app.api,
      projectId: route.projectId!,
      formId: route.formId!,
      respondentId: app.respondentId,
      onFormName: _app._setFormName,
    );
  }
}

/// The column of the page: the width of the window, [formPlayerMaxWidth]
/// at most, scrolled.
class _PageFrame extends StatelessWidget {
  final Widget child;

  const _PageFrame({required this.child});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SingleChildScrollView(
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: formPlayerMaxWidth),
          padding: const EdgeInsets.all(20),
          child: child,
        ),
      ),
    ),
  );
}

/// The language of the device, as the app resolved it.
String _deviceLanguage(BuildContext context) =>
    Localizations.localeOf(context).languageCode;

/// A url naming no form: says so, and lists the demo forms of a page
/// without a server.
class _NoFormPage extends StatelessWidget {
  final bool demo;

  const _NoFormPage({required this.demo});

  @override
  Widget build(BuildContext context) {
    var strings = FormPlayerPageStrings.of(_deviceLanguage(context));
    var textTheme = Theme.of(context).textTheme;
    var linkStyle = textTheme.bodyLarge.copyWith(
      color: Theme.of(context).colorScheme.primary,
    );
    return _PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(strings.noForm, style: textTheme.bodyLarge),
          if (demo) ...[
            const SizedBox(height: 24),
            Text(strings.demoForms, style: textTheme.titleMedium),
            for (var formId in formPlayerDemoFormIds)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Link(
                  uri: FormPlayerRoute.form(
                    formPlayerDemoProjectId,
                    formId,
                  ).uri,
                  builder: (context, followLink) {
                    var text = Text(
                      '$formPlayerDemoProjectId/$formId',
                      style: linkStyle,
                    );
                    return followLink == null
                        ? text
                        : InkWell(onTap: followLink, child: text);
                  },
                ),
              ),
          ],
        ],
      ),
    );
  }
}

enum _LoadState { loading, notFound, error, ready }

/// The answers were refused: the form changed meanwhile (the page reads it
/// again and asks to check them).
class _FormChangedException implements Exception {}

/// A form: read, played, sent.
class _FormPage extends StatefulWidget {
  final FormPlayerApi api;
  final String projectId;
  final String formId;
  final String respondentId;
  final ValueChanged<String?> onFormName;

  const _FormPage({
    super.key,
    required this.api,
    required this.projectId,
    required this.formId,
    required this.respondentId,
    required this.onFormName,
  });

  @override
  State<_FormPage> createState() => _FormPageState();
}

class _FormPageState extends State<_FormPage> {
  var _state = _LoadState.loading;
  ApiFormGetResult? _result;

  /// The answers of an open form.
  FormPlayerController? _controller;

  /// A new player for each form read (its key).
  var _generation = 0;

  /// The answers were refused, the form read again.
  var _formChanged = false;

  /// The time of the answers being sent: the same at each try, so a retry
  /// stays one entry.
  DateTime? _userTimestamp;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<ApiFormGetResult> _getForm() =>
      widget.api.getForm(projectId: widget.projectId, formId: widget.formId);

  Future<void> _load() async {
    _LoadState state;
    ApiFormGetResult? result;
    try {
      result = await _getForm();
      state = _LoadState.ready;
    } on FormPlayerNotFoundException {
      state = _LoadState.notFound;
    } catch (_) {
      state = _LoadState.error;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _state = state;
      if (result != null) {
        _show(result);
      }
    });
  }

  /// The form of [result], its player given [answers] when open.
  void _show(ApiFormGetResult result, {List<CvFormAnswer>? answers}) {
    _result = result;
    _controller?.dispose();
    var form = result.form.v;
    _controller = (result.open.v ?? false) && form != null
        ? FormPlayerController(form: form, answers: answers)
        : null;
    _generation++;
    widget.onFormName(form?.name.v);
  }

  void _retry() {
    setState(() => _state = _LoadState.loading);
    _load();
  }

  Future<void> _send(List<CvFormAnswer> answers) async {
    var form = _result!.form.v!;
    var userTimestamp = _userTimestamp ??= DateTime.now();
    var result = await widget.api.addEntry(
      projectId: widget.projectId,
      formId: widget.formId,
      uid: widget.respondentId,
      userTimestamp: userTimestamp,
      answers: answers,
      formVersion: form.version.v,
    );
    if (result.isStored) {
      _userTimestamp = null;
      return;
    }
    // Refused: the form changed while the answers were given. Read it
    // again, keep what was given, show what is missing now.
    var given = _controller?.givenAnswers ?? answers;
    var fresh = await _getForm();
    if (mounted) {
      setState(() {
        _show(fresh, answers: given);
        _controller?.validate();
        _formChanged = true;
        _userTimestamp = null;
      });
    }
    // The player shown is a new one: this one stays as it is.
    throw _FormChangedException();
  }

  @override
  Widget build(BuildContext context) {
    var form = _result?.form.v;
    var language = form?.effectiveLanguage ?? _deviceLanguage(context);
    var strings = FormPlayerPageStrings.of(language);
    var textTheme = Theme.of(context).textTheme;
    Widget message(String text) => Text(text, style: textTheme.bodyLarge);
    Widget child;
    switch (_state) {
      case _LoadState.loading:
        child = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 24),
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            message(strings.loading),
          ],
        );
      case _LoadState.notFound:
        child = message(strings.notFound);
      case _LoadState.error:
        child = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            message(strings.loadError),
            const SizedBox(height: 16),
            FilledButton(onPressed: _retry, child: Text(strings.retry)),
          ],
        );
      case _LoadState.ready:
        var controller = _controller;
        if (controller == null || form == null) {
          child = _closed(context, form, strings);
        } else {
          child = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_formChanged) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    strings.formChanged,
                    style: textTheme.bodyMedium.copyWith(
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              FormPlayerView(
                key: ValueKey('form_player_$_generation'),
                controller: controller,
                onSend: _send,
                skipStart: _formChanged,
              ),
            ],
          );
        }
    }
    return _PageFrame(child: child);
  }

  /// A form that takes no answers: its name, its description, and whether
  /// it opens later or is closed.
  Widget _closed(
    BuildContext context,
    CvFormDefinitionMixin? form,
    FormPlayerPageStrings strings,
  ) {
    var textTheme = Theme.of(context).textTheme;
    var openAt = DateTime.tryParse(form?.openAt.v ?? '');
    var notYetOpen =
        form?.effectiveStatus == formStatusOpen &&
        openAt != null &&
        openAt.isAfter(DateTime.now());
    var playerStrings = FormPlayerStrings.of(
      form?.effectiveLanguage ?? formLanguageDefault,
    );
    var description = form?.description.v;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(form?.name.v ?? '', style: textTheme.headlineSmall),
        if (description != null && description.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(description, style: textTheme.bodyLarge),
        ],
        const SizedBox(height: 12),
        Text(
          notYetOpen ? strings.notYetOpen : playerStrings.closed,
          style: textTheme.bodyLarge,
        ),
      ],
    );
  }
}
