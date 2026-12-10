import 'package:festenao_common_flutter/app_screens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

enum _Lang { en, fr }

void main() {
  group('FestenaoSplashScreen', () {
    testWidgets('starting', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: FestenaoSplashScreen(logo: Icon(Icons.edit), title: 'My app'),
        ),
      );
      expect(find.text('My app'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('could not start', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: FestenaoSplashScreen(
            logo: Icon(Icons.edit),
            title: 'My app',
            error: 'no firebase',
            errorTitle: 'Could not start',
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Could not start'), findsOneWidget);
      expect(find.text('no firebase'), findsOneWidget);
    });

    // The logo in the middle of the screen, across as well as down, as
    // the web splash of tekaly_app_splash.js puts it.
    for (var size in const [Size(1280, 800), Size(412, 915)]) {
      testWidgets('centerLogo, $size', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        const logoKey = ValueKey('logo');
        await tester.pumpWidget(
          const MaterialApp(
            home: FestenaoSplashScreen(
              logo: SizedBox.square(key: logoKey, dimension: 96),
              title: 'My app',
              centerLogo: true,
            ),
          ),
        );
        expect(tester.getCenter(find.byKey(logoKey)), size.center(Offset.zero));
      });
    }
  });

  testWidgets('FestenaoAboutScreen', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: FestenaoAboutScreen(
          title: 'About',
          header: Text('My app'),
          text: 'What it is',
          setting: Text('A setting'),
          versionText: 'Version 1.0.0',
          actions: FestenaoLicensesButton(
            label: 'Licences',
            applicationName: 'My app',
          ),
        ),
      ),
    );
    for (var text in [
      'About',
      'My app',
      'What it is',
      'A setting',
      'Version 1.0.0',
      'Licences',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    await tester.tap(find.text('Licences'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
  });

  testWidgets('FestenaoAboutScreen maxWidth: centered', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: FestenaoAboutScreen(
          title: 'About',
          header: Text('My app'),
          text: 'What it is',
          versionText: 'Version 1.0.0',
          actions: SizedBox(),
          maxWidth: 600,
        ),
      ),
    );
    // (1200 - 600) / 2 on each side.
    expect(tester.getTopLeft(find.text('My app')).dx, 300);
  });

  testWidgets('FestenaoLanguageSetting', (tester) async {
    _Lang? chosen = _Lang.en;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => FestenaoLanguageSetting<_Lang>(
              title: 'Language',
              automaticLabel: 'Automatic',
              value: chosen,
              values: _Lang.values,
              name: (lang) => switch (lang) {
                _Lang.en => 'English',
                _Lang.fr => 'Français',
              },
              onChanged: (lang) => setState(() => chosen = lang),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Language'), findsOneWidget);
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Français').last);
    await tester.pumpAndSettle();
    expect(chosen, _Lang.fr);
  });
}
