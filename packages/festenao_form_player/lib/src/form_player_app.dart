import 'dart:async';

import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_common/festenao_form_api.dart'
    show ApiFormGetResult;
import 'package:festenao_form_funi/festenao_form_funi.dart';
import 'package:funi_ui/funi_ui_material.dart';
import 'package:funi_ui/link.dart';

import 'form_player_about.dart';
import 'form_player_api.dart';
import 'form_player_config.dart';
import 'form_player_local.dart';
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
///
/// Below a form, a discreet link opens its about screen
/// ([FormPlayerAboutView]): who made it and where the answers go
/// ([siteName]), what the page keeps on the device, reporting the form
/// (when [api] is a [FormPlayerReportApi]) and the link of its organizer
/// ([adminUriTemplate]).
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

  /// What the page keeps on the device: the forms read (shown when the
  /// server is out of reach) and the answers not sent yet (sent again at
  /// the next visit). In memory, for this run only, when null.
  final FormPlayerLocal? local;

  /// The name of the app hosting the forms (`FormSpot`), said by the about
  /// screen; none when null.
  final String? siteName;

  /// The url where the organizer of a form manages it, `{project}` and
  /// `{form}` standing for its ids (`FormPlayerConfig.adminUriTemplate`):
  /// the discreet link of the about screen; none when null.
  final String? adminUriTemplate;

  /// The page of the forms of [api], for the respondent [respondentId],
  /// keeping its forms and answers in [local].
  const FormPlayerApp({
    super.key,
    required this.api,
    required this.respondentId,
    this.local,
    this.title = 'Form',
    this.theme,
    this.darkTheme,
    this.locale,
    this.siteName,
    this.adminUriTemplate,
  });

  @override
  State<FormPlayerApp> createState() => _FormPlayerAppState();
}

class _FormPlayerAppState extends State<FormPlayerApp> {
  late final _delegate = _FormPlayerRouterDelegate(this);
  late final FormPlayerLocal _local = widget.local ?? FormPlayerLocal.memory();
  String? _formName;

  /// The answers kept at an earlier visit were sent again (once a run).
  var _pendingSent = false;

  /// Sends again the answers kept at an earlier visit, once a run, but
  /// those of the form of [route] (its page sends them).
  void _sendPendingOnce(FormPlayerRoute route) {
    if (_pendingSent) {
      return;
    }
    _pendingSent = true;
    unawaited(
      _local.sendPending(
        widget.api,
        skip: (entry) =>
            route.isForm &&
            entry.isOf(projectId: route.projectId!, formId: route.formId!),
      ),
    );
  }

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
    _app._sendPendingOnce(configuration);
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
      local: _app._local,
      projectId: route.projectId!,
      formId: route.formId!,
      respondentId: app.respondentId,
      onFormName: _app._setFormName,
      siteName: app.siteName,
      adminUri: formPlayerAdminUri(
        app.adminUriTemplate,
        projectId: route.projectId!,
        formId: route.formId!,
      ),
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

/// A note above the form.
enum _Notice {
  /// The answers were refused, the form changed meanwhile.
  formChanged,

  /// The answers kept on the device are not sent yet.
  notSent,

  /// The answers kept at the last visit were just sent (the thank you).
  sentEarlier,

  /// The form shown is the one the device kept, the server out of reach.
  offline,
}

/// The send is over without the thank you: the answers were refused (the
/// form read again, a new player shown) or the form is gone (the page says
/// so). The player that sent stays as it is.
class _SendHandledException implements Exception {}

/// The answers were not sent ([error]): kept on the device, the player
/// offers to try again.
class _NotSentException implements Exception {
  final Object? error;

  _NotSentException(this.error);

  @override
  String toString() => 'Not sent: $error';
}

/// A form: read, played, sent.
class _FormPage extends StatefulWidget {
  final FormPlayerApi api;
  final FormPlayerLocal local;
  final String projectId;
  final String formId;
  final String respondentId;
  final ValueChanged<String?> onFormName;
  final String? siteName;
  final Uri? adminUri;

  const _FormPage({
    super.key,
    required this.api,
    required this.local,
    required this.projectId,
    required this.formId,
    required this.respondentId,
    required this.onFormName,
    this.siteName,
    this.adminUri,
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

  /// The player opens on the questions: answers were restored.
  var _skipStart = false;

  /// The note above the form, none when null.
  _Notice? _notice;

  /// The respondent id and the time of the answers being sent: those of
  /// the answers kept on the device when restored, the same at each try,
  /// so that a retry stays one entry, its answers corrected or not.
  String? _entryUid;
  DateTime? _userTimestamp;

  /// The about screen is shown in place of the form (the answers stay in
  /// [_controller]).
  var _about = false;

  /// The respondent left the start screen of the player: back from the
  /// about screen, the player opens on the questions.
  var _started = false;

  /// The answers were sent: back from the about screen, the thank you.
  var _sent = false;

  FormPlayerLocal get _local => widget.local;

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

  /// Reads the form (the one the device kept when the server is out of
  /// reach), then sends the answers kept at an earlier visit, if any.
  Future<void> _load() async {
    var projectId = widget.projectId;
    var formId = widget.formId;
    _LoadState state;
    ApiFormGetResult? result;
    var offline = false;
    try {
      result = await _getForm();
      state = _LoadState.ready;
      await _local.writeForm(
        projectId: projectId,
        formId: formId,
        result: result,
      );
    } on FormPlayerNotFoundException {
      state = _LoadState.notFound;
      await _local.forgetForm(projectId: projectId, formId: formId);
    } catch (_) {
      result = await _local.readForm(projectId: projectId, formId: formId);
      offline = result != null;
      state = offline ? _LoadState.ready : _LoadState.error;
    }
    var notice = offline ? _Notice.offline : null;
    FormPlayerPendingEntry? kept;
    var pending = result == null
        ? null
        : await _local.readPendingOf(projectId: projectId, formId: formId);
    if (result != null && pending != null) {
      if (!(result.open.v ?? false)) {
        // Closed: the answers are lost (kept while only the device says so).
        if (!offline) {
          await _local.removePending(pending);
        }
      } else if (offline) {
        kept = pending;
        notice = _Notice.notSent;
      } else {
        switch ((await _local.send(widget.api, pending)).status) {
          case FormPlayerSendStatus.stored:
            notice = _Notice.sentEarlier;
          case FormPlayerSendStatus.refused:
            // To check on the form as it is now, sent as a new entry.
            kept = pending;
            notice = _Notice.formChanged;
          case FormPlayerSendStatus.gone:
            // Closed or deleted since read: shown as read.
            break;
          case FormPlayerSendStatus.failed:
            kept = pending;
            notice = _Notice.notSent;
        }
      }
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _state = state;
      _notice = notice;
      var resend = notice == _Notice.notSent ? kept : null;
      _entryUid = resend?.uid.v;
      _userTimestamp = resend?.userDateTime;
      if (result != null) {
        _show(result, answers: kept?.answers.v, atEnd: resend != null);
        if (notice == _Notice.formChanged) {
          _controller?.validate();
        }
      }
    });
  }

  /// The form of [result], its player given [answers] when open (on its
  /// questions then, past the last one when [atEnd]: ready to send).
  void _show(
    ApiFormGetResult result, {
    List<CvFormAnswer>? answers,
    bool atEnd = false,
  }) {
    _result = result;
    _controller?.dispose();
    var form = result.form.v;
    var controller = _controller = (result.open.v ?? false) && form != null
        ? FormPlayerController(form: form, answers: answers)
        : null;
    if (controller != null && atEnd) {
      while (controller.next()) {}
    }
    _skipStart = answers != null;
    _started = false;
    _sent = false;
    _generation++;
    widget.onFormName(form?.name.v);
  }

  void _retry() {
    setState(() => _state = _LoadState.loading);
    _load();
  }

  Future<void> _send(List<CvFormAnswer> answers) async {
    var form = _result!.form.v!;
    var entry = FormPlayerPendingEntry()
      ..projectId.v = widget.projectId
      ..formId.v = widget.formId
      ..uid.v = _entryUid ?? widget.respondentId
      ..userTimestamp.v = (_userTimestamp ??= DateTime.now())
          .toUtc()
          .toIso8601String()
      ..formVersion.v = form.version.v
      ..answers.v = answers;
    var sent = await _local.send(widget.api, entry);
    switch (sent.status) {
      case FormPlayerSendStatus.stored:
        _entryUid = null;
        _userTimestamp = null;
        _sent = true;
        if (mounted && _notice != null) {
          setState(() => _notice = null);
        }
        return;
      case FormPlayerSendStatus.failed:
        // Kept on the device: the player offers to try again (a new entry
        // if it became one).
        _userTimestamp = entry.userDateTime;
        if (mounted) {
          setState(() => _notice = _Notice.notSent);
        }
        throw _NotSentException(sent.error);
      case FormPlayerSendStatus.gone:
        // Closed or deleted meanwhile: read again, the page says so.
        if (mounted) {
          _retry();
        }
        throw _SendHandledException();
      case FormPlayerSendStatus.refused:
        break;
    }
    // Refused: the form changed while the answers were given. Read it
    // again, keep what was given, show what is missing now.
    var given = _controller?.givenAnswers ?? answers;
    var fresh = await _getForm();
    await _local.writeForm(
      projectId: widget.projectId,
      formId: widget.formId,
      result: fresh,
    );
    if (mounted) {
      setState(() {
        _show(fresh, answers: given);
        _controller?.validate();
        _notice = _Notice.formChanged;
        _entryUid = null;
        _userTimestamp = null;
      });
    }
    // The player shown is a new one: this one stays as it is.
    throw _SendHandledException();
  }

  void _setAbout(bool about) => setState(() => _about = about);

  /// The server taking the reports, none when the api takes none.
  FormPlayerReportApi? get _reportApi {
    var api = widget.api;
    return api is FormPlayerReportApi ? api : null;
  }

  @override
  Widget build(BuildContext context) {
    var form = _result?.form.v;
    var language = form?.effectiveLanguage ?? _deviceLanguage(context);
    var strings = FormPlayerPageStrings.of(language);
    var aboutStrings = FormPlayerAboutStrings.of(language);
    var textTheme = Theme.of(context).textTheme;
    Widget message(String text) => Text(text, style: textTheme.bodyLarge);
    var aboutShown =
        _state == _LoadState.ready || _state == _LoadState.notFound;
    if (_about && aboutShown) {
      return _PageFrame(
        child: FormPlayerAboutView(
          strings: aboutStrings,
          projectId: widget.projectId,
          formId: widget.formId,
          respondentId: widget.respondentId,
          formName: _state == _LoadState.ready ? (form?.name.v ?? '') : null,
          siteName: widget.siteName,
          adminUri: widget.adminUri,
          reportApi: _reportApi,
          onBack: () => _setAbout(false),
        ),
      );
    }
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
        var notice = _notice;
        Widget body;
        if (form != null && (notice == _Notice.sentEarlier || _sent)) {
          body = _thanks(context, form);
        } else if (controller == null || form == null) {
          body = _closed(context, form, strings);
        } else {
          body = FormPlayerView(
            key: ValueKey('form_player_$_generation'),
            controller: controller,
            onSend: _send,
            skipStart: _skipStart || _started,
            onStart: () => _started = true,
          );
        }
        child = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (notice != null) ...[
              _noticeBox(context, notice, strings),
              const SizedBox(height: 16),
            ],
            body,
          ],
        );
    }
    if (aboutShown) {
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          child,
          const SizedBox(height: 40),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const ValueKey('form_about_open'),
              onPressed: () => _setAbout(true),
              child: Text(
                aboutStrings.aboutLink,
                style: textTheme.bodySmall.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ],
      );
    }
    return _PageFrame(child: child);
  }

  /// The box of [notice]: the color of an error when the answers are not
  /// sent.
  Widget _noticeBox(
    BuildContext context,
    _Notice notice,
    FormPlayerPageStrings strings,
  ) {
    var colorScheme = Theme.of(context).colorScheme;
    var warning = notice == _Notice.formChanged || notice == _Notice.notSent;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: warning
            ? colorScheme.errorContainer
            : colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        switch (notice) {
          _Notice.formChanged => strings.formChanged,
          _Notice.notSent => strings.notSent,
          _Notice.sentEarlier => strings.sentEarlier,
          _Notice.offline => strings.offline,
        },
        style: Theme.of(context).textTheme.bodyMedium.copyWith(
          color: warning
              ? colorScheme.onErrorContainer
              : colorScheme.onSecondaryContainer,
        ),
      ),
    );
  }

  /// The thank you of [form], for answers sent at the opening of the page.
  Widget _thanks(BuildContext context, CvFormDefinitionMixin form) {
    var textTheme = Theme.of(context).textTheme;
    var thankYou = form.thankYou.v;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(form.name.v ?? '', style: textTheme.headlineSmall),
        const SizedBox(height: 12),
        if (thankYou == null || thankYou.isEmpty)
          Text(
            FormPlayerStrings.of(form.effectiveLanguage).thankYou,
            style: textTheme.bodyLarge,
          )
        else
          FormPlayerMarkdown(thankYou),
      ],
    );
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
          FormPlayerMarkdown(description),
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
