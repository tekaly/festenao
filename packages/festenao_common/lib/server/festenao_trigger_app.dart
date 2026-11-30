import 'package:tkcms_common/tkcms_flavor.dart' show FlavorContext;
import 'package:tkcms_common/tkcms_trigger.dart';

/// The schedule of the default trigger of a [FestenaoTriggerApp]: every day
/// at 03:00 ([festenaoTriggerCronTimeZone]).
const festenaoTriggerCronSchedule = '0 3 * * *';

/// The time zone of [festenaoTriggerCronSchedule].
const festenaoTriggerCronTimeZone = 'Europe/Paris';

/// The timeout in seconds of the default trigger of a [FestenaoTriggerApp]:
/// it waits for the answer of the `cron` command, so the timeout of the Dart
/// command function plus 60 s. The template's Dart command function declares
/// none, the platform default (60 s): 120. An app whose Dart command
/// function declares a longer one passes its own `cronTriggers`.
const festenaoTriggerCronTimeoutSeconds = 120;

/// The trigger stub of a festenao app: a server app holding only triggers
/// (schedules calling the `cron` command of the app's Dart command function,
/// see `FestenaoServerApp.onCronCommand`), for what the Dart runtime cannot
/// deploy yet. Runtime agnostic, built to Node in its own functions codebase.
///
/// By default one schedule ([festenaoDefaultCronTrigger]): the `cron`
/// function (name `cron${flavorContext.ifNotProdFlavor}`) runs every day at
/// 03:00 Europe/Paris and calls the `cron` command at `cronCommandUri` (the
/// url of the Dart command function of the flavor, e.g. `commanddartv2dev`:
/// its Cloud Run url, a Dart function's `cloudfunctions.net` url answers a
/// 404).
///
/// A [TkCmsTriggerApp], not a `TkAppCmsServerAppBase`: its own command
/// functions (`commandv2<flavor>`, `callcommandv2<flavor>`, the names of
/// every server app) answer the base commands and `info` (with the triggers
/// listed) only, never the `app-user/*` ones, which would act on the project
/// of the stub without the hooks of the app server. It holds no other logic.
class FestenaoTriggerApp extends TkCmsTriggerApp {
  /// A trigger app in [context] for [app] (`festenao` by default, the
  /// `cronApp` sent with each `cron` command), calling the `cron` command at
  /// [cronCommandUri].
  ///
  /// [cronTriggers] replaces the default trigger
  /// ([festenaoDefaultCronTrigger]) when given (an empty list for none);
  /// [taskForwarders] declares task functions, none by default.
  /// [httpClientFactory] gives the clients of the calls
  /// (`httpClientFactoryUniversal` by default: pass the Node one on Node),
  /// [version] is told by `info`.
  FestenaoTriggerApp({
    required super.context,
    required super.cronCommandUri,
    String? app,
    List<TkCmsCronTriggerDef>? cronTriggers,
    super.taskForwarders,
    super.httpClientFactory,
    super.version,
  }) : super(
         cronApp: app ?? 'festenao',
         cronTriggers:
             cronTriggers ??
             [festenaoDefaultCronTrigger(context.flavorContext)],
       );
}

/// The default schedule of a [FestenaoTriggerApp] of [flavorContext]:
/// `cron` (`crondev` in dev) every day at 03:00 Europe/Paris, calling the
/// single cron work of the app, waiting [festenaoTriggerCronTimeoutSeconds]
/// at most.
TkCmsCronTriggerDef festenaoDefaultCronTrigger(FlavorContext flavorContext) =>
    TkCmsCronTriggerDef(
      name: 'cron${flavorContext.ifNotProdFlavor}',
      schedule: festenaoTriggerCronSchedule,
      timeZone: festenaoTriggerCronTimeZone,
      timeoutSeconds: festenaoTriggerCronTimeoutSeconds,
    );
