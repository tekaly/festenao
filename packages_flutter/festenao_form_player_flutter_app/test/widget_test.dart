// The page of the forms run by Flutter, on the demo forms: the list of the
// page without a form, a link followed (its url reported), a form answered
// and sent, a closed one opened by its url.
import 'package:festenao_form_player/festenao_form_player.dart';
import 'package:flutter/services.dart'
    show MethodCall, SystemChannels, TextInputAction;
import 'package:flutter/widgets.dart' show EditableText, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:funi_ui/funi_ui_material.dart' show Locale;
import 'package:funi_ui_flutter/funi_ui_flutter.dart';

/// A navigation message of the platform (a url opened).
Future<void> _platform(WidgetTester tester, MethodCall call) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    SystemChannels.navigation.codec.encodeMethodCall(call),
    (_) {},
  );
  await tester.pumpAndSettle();
}

/// Taps [finder] and settles; a link goes through the navigation channel
/// of the engine first.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pumpAndSettle();
}

/// Records the urls the app reports.
List<String> _urls(WidgetTester tester) {
  final urls = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.navigation,
    (call) async {
      if (call.method == 'routeInformationUpdated') {
        final arguments = call.arguments as Map<Object?, Object?>;
        urls.add((arguments['uri'] ?? arguments['location']).toString());
      }
      return null;
    },
  );
  return urls;
}

void main() {
  testWidgets('the demo forms: a link, a form sent, a closed one', (
    tester,
  ) async {
    final urls = _urls(tester);
    await tester.binding.setSurfaceSize(const Size(600, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = FormPlayerApiDemo(delay: Duration.zero);
    await tester.pumpWidget(
      funiUiFlutter.widget(
        FormPlayerApp(
          api: api,
          respondentId: formPlayerNewRespondentId(),
          locale: const Locale('fr'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Formulaires de démonstration'), findsOneWidget);

    // The path in the folder of the page (`/f/` on its hosts).
    await _tap(tester, find.text('demo/page'));
    expect(urls.last, '/demo/page');
    expect(find.text('Venir au festival'), findsOneWidget);
    await _tap(tester, find.text('Commencer'));

    // Sent without its required answers: refused on the page.
    await _tap(tester, find.text('Envoyer'));
    expect(find.text('Une réponse est attendue.'), findsNWidgets(2));
    expect(api.entries, isEmpty);

    await tester.enterText(find.byType(EditableText).first, 'Camille');
    await _tap(tester, find.text('En train'));
    await _tap(tester, find.text('Envoyer'));
    expect(
      find.text('Merci ! Nous revenons vers vous pour les trajets.'),
      findsOneWidget,
    );
    expect(api.entries, hasLength(1));

    // A url opened: the closed form.
    await _platform(
      tester,
      const MethodCall('pushRouteInformation', {'location': '/demo/closed'}),
    );
    expect(
      find.text("Ce formulaire n'accepte plus de réponses."),
      findsOneWidget,
    );
  });

  testWidgets('one question per screen: its field focused, enter for next', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(600, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      funiUiFlutter.widget(
        FormPlayerApp(
          api: FormPlayerApiDemo(delay: Duration.zero),
          respondentId: formPlayerNewRespondentId(),
          locale: const Locale('fr'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _tap(tester, find.text('demo/demo'));
    await _tap(tester, find.text('Commencer'));
    expect(find.text('1 / 6'), findsOneWidget);

    // The field of the first question has the focus: enter, empty, is
    // refused.
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(find.text('Une réponse est attendue.'), findsOneWidget);
    expect(find.text('1 / 6'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'Camille');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(find.text('Comment venez-vous ? *'), findsOneWidget);
    expect(find.text('2 / 6'), findsOneWidget);

    // A choice: its button.
    await _tap(tester, find.text('En voiture'));
    await _tap(tester, find.text('Suivant'));
    await _tap(tester, find.text('Oui'));
    await _tap(tester, find.text('Suivant'));

    // A number, focused too.
    expect(find.text('Combien de places libres ? *'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), '2');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(find.text('Quel jour arrivez-vous ?'), findsOneWidget);
    expect(find.text('5 / 8'), findsOneWidget);
  });
}
