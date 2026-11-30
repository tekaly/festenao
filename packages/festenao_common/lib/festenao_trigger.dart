/// The trigger stub of a festenao app: [FestenaoTriggerApp] (one daily `cron`
/// schedule by default) and the tkcms trigger library it is built on, for
/// the schedules and task functions the Dart runtime cannot deploy yet (a
/// Node app holding only triggers, calling the Dart functions of the app).
///
/// A lean library (the tkcms server and the trigger types only): what a Node
/// stub imports. [festenao_server.dart] re-exports it.
library;

export 'package:tkcms_common/tkcms_trigger.dart'
    show
        ApiCronQuery,
        ApiTriggerInfo,
        TkCmsCronTriggerDef,
        TkCmsIdentityTokenProvider,
        TkCmsTaskForwarderDef,
        TkCmsTriggerApp,
        TkCmsTriggerAppMixin,
        TkCmsTriggerException,
        apiTriggerKindSchedule,
        apiTriggerKindTask,
        tkCmsCallCron,
        tkCmsHandleForwardedTask,
        tkCmsTaskForwarder;

export 'server/festenao_trigger_app.dart';
