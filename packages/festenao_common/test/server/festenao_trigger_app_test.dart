import 'dart:async';

import 'package:festenao_common/festenao_server.dart';
import 'package:test/test.dart';
import 'package:tkcms_common/tkcms_firebase.dart';
import 'package:tkcms_common/tkcms_flavor.dart';

/// The default trigger of a festenao app: its daily `cron`.
void main() {
  final commandUri = Uri.parse(
    'https://commanddartv2dev-abcdefghij-ew.a.run.app',
  );

  late FirebaseContext firebaseContext;

  setUpAll(() async {
    var services = await initFirebaseServicesMemory();
    firebaseContext = await services.initServer();
  });

  FestenaoTriggerApp newApp(
    FlavorContext flavorContext, {
    String? app,
    List<TkCmsCronTriggerDef>? cronTriggers,
  }) => FestenaoTriggerApp(
    context: TkCmsServerAppContext(
      firebaseContext: firebaseContext,
      flavorContext: flavorContext,
    ),
    cronCommandUri: commandUri,
    app: app,
    cronTriggers: cronTriggers,
  );

  test('default cron trigger, per flavor', () {
    var prod = newApp(FlavorContext.prod);
    expect(prod.cronTriggers, hasLength(1));
    var def = prod.cronTriggers.single;
    expect(def.name, 'cron');
    expect(def.schedule, '0 3 * * *');
    expect(def.timeZone, 'Europe/Paris');
    expect(def.cronName, isNull);
    // The schedule waits for the Dart command function (the template
    // declares no timeout: the platform default, 60 s) plus 60 s.
    expect(def.timeoutSeconds, 120);
    expect(festenaoTriggerCronTimeoutSeconds, 120);
    expect(prod.taskForwarders, isEmpty);
    expect(prod.cronCommandUri, commandUri);
    expect(prod.cronApp, 'festenao');
    expect(festenaoTriggerCronSchedule, '0 3 * * *');
    expect(festenaoTriggerCronTimeZone, 'Europe/Paris');

    var dev = newApp(FlavorContext.dev, app: 'my-app');
    expect(dev.cronTriggers.single.name, 'crondev');
    expect(dev.cronApp, 'my-app');
  });

  test('given cron triggers replace the default one', () {
    var app = newApp(
      FlavorContext.dev,
      cronTriggers: const [
        TkCmsCronTriggerDef(
          name: 'croncleandev',
          schedule: 'every 15 minutes',
          cronName: 'clean',
        ),
      ],
    );
    expect(app.cronTriggers.map((def) => def.name), ['croncleandev']);
    expect(
      newApp(FlavorContext.dev, cronTriggers: const []).cronTriggers,
      isEmpty,
    );
  });

  test(
    'info lists the trigger, its functions keep the standard names',
    () async {
      var app = newApp(FlavorContext.dev);
      // The memory functions have no scheduler: the trigger is skipped, logged.
      runZoned(
        app.initFunctions,
        zoneSpecification: ZoneSpecification(print: (_, _, _, _) {}),
      );
      expect(app.command, functionCommandV2Dev);
      expect(app.callCommand, callableFunctionCommandV2Dev);
      var info =
          await app.onGetInfoCommand(ApiRequest(command: commandInfo))
              as ApiGetInfoResult;
      expect(info.triggers.v!.map((trigger) => trigger.toMap()), [
        {
          'kind': 'schedule',
          'name': 'crondev',
          'schedule': '0 3 * * *',
          'timeZone': 'Europe/Paris',
          'target': '$commandUri cron',
        },
      ]);
    },
  );
  test('the stub answers no app-user command', () async {
    var app = newApp(FlavorContext.dev);
    var names = app.commandDefs.map((def) => def.name).toList();
    expect(names, contains(commandInfo));
    expect(names.where((name) => name.startsWith('app-user/')), isEmpty);
    // Refused as an unknown command, never run against the project.
    await expectLater(
      app.onCommand(ApiRequest(command: 'app-user/seen')),
      throwsA(anything),
    );
  });
}
