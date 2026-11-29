import 'package:festenao_common/test/festenao_test_server_test_runner.dart';
import 'package:test/test.dart';

/// The apps a projects server lists in its `info` answer.
void main() {
  late FestenaoTestServerContext context;
  late FestenaoServerAppTest serverApp;

  setUpAll(() async {
    context = await initFestenaoTestServerContextAllMemory();
    serverApp = context.ffContext.serverApp as FestenaoServerAppTest;
  });
  tearDownAll(() async {
    await context.close();
  });

  test('infoApps lists the app and its project apps', () {
    serverApp.addAppProjectHandler('other-app');
    // The server's own app, already listed first: not repeated.
    serverApp.addAppProjectHandler(serverApp.app);
    expect(serverApp.infoApps, [serverApp.app, 'other-app']);
  });
}
