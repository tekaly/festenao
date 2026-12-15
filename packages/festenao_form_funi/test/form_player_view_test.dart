// jaspr_test's component tester: the VM only.
@TestOn('vm')
library;

import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_funi/demo.dart';
import 'package:festenao_form_funi/festenao_form_funi.dart';
import 'package:funi_ui/funi_ui_material.dart'
    show MaterialApp, Padding, EdgeInsets, Scaffold, SingleChildScrollView;
import 'package:funi_ui/funi_ui_renderer.dart'
    show FuniMemoryPlatformServices, funiPlatformServices;
import 'package:funi_ui_jaspr/funi_ui_jaspr.dart';
import 'package:jaspr/jaspr.dart' show DomComponent;
import 'package:jaspr_test/jaspr_test.dart';

/// The button showing [text].
Finder _button(String text) =>
    find.ancestor(of: find.text(text), matching: find.tag('button')).first;

void _pumpPlayer(
  ComponentTester tester,
  FormPlayerController controller, {
  FormPlayerSend? onSend,
  void Function()? onStart,
}) => tester.pumpComponent(
  funiUiJaspr.component(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FormPlayerView(
              controller: controller,
              onSend: onSend,
              onStart: onStart,
            ),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  setUpAll(initFormBuilders);

  testComponents('one question per screen, to the thank you', (tester) async {
    var controller = FormPlayerController(form: formPlayerDemoForm());
    var sends = 0;
    var starts = 0;
    List<CvFormAnswer>? sent;
    _pumpPlayer(
      tester,
      controller,
      onSend: (answers) async {
        if (++sends == 1) {
          throw StateError('offline');
        }
        sent = answers;
      },
      onStart: () => starts++,
    );
    await tester.pump();
    // The start screen.
    expect(find.text('Venir au festival'), findsOneComponent);
    expect(
      find.text('Quelques questions pour organiser les trajets.'),
      findsOneComponent,
    );
    expect(starts, 0);
    await tester.click(_button('Commencer'));
    await tester.pump();
    expect(starts, 1);

    // The first question, required: refused empty.
    expect(find.text('Votre prénom *'), findsOneComponent);
    expect(find.text('1 / 6'), findsOneComponent);
    expect(find.text('Retour'), findsNothing);
    await tester.click(_button('Suivant'));
    await tester.pump();
    expect(find.text('Une réponse est attendue.'), findsOneComponent);
    controller.setAnswer('name', CvFormAnswer()..text.v = 'Sacha');
    await tester.pump();
    expect(find.text('Une réponse est attendue.'), findsNothing);
    await tester.click(_button('Suivant'));
    await tester.pump();

    // A choice, its radios; the car brings two more questions.
    expect(find.text('Comment venez-vous ? *'), findsOneComponent);
    expect(find.text('En train'), findsOneComponent);
    expect(find.text('Précisez'), findsNothing);
    controller.setAnswer('transport', CvFormAnswer()..choiceId.v = 'other');
    await tester.pump();
    // The free value of the other choice (its label, drawn twice in html:
    // the label and the notch of the outline).
    expect(find.text('Précisez'), findsComponents);
    controller.setAnswer('transport', CvFormAnswer()..choiceId.v = 'car');
    await tester.pump();
    expect(find.text('2 / 7'), findsOneComponent);
    await tester.click(_button('Suivant'));
    await tester.pump();
    expect(find.text("Pouvez-vous emmener quelqu'un ? *"), findsOneComponent);
    expect(find.text('Oui'), findsOneComponent);
    controller.setAnswer('pool', CvFormAnswer()..boolValue.v = true);
    await tester.pump();
    await tester.click(_button('Suivant'));
    await tester.pump();

    // An integer with its presets and its bounds.
    expect(find.text('Combien de places libres ? *'), findsOneComponent);
    controller.setAnswer('seats', CvFormAnswer()..intValue.v = 12);
    await tester.pump();
    await tester.click(_button('Suivant'));
    await tester.pump();
    expect(find.text('Au plus 8.'), findsOneComponent);
    controller.setAnswer('seats', CvFormAnswer()..intValue.v = 3);
    await tester.pump();
    await tester.click(_button('Suivant'));
    await tester.pump();

    // A date, several choices, an information, a remark: all optional.
    expect(find.text('Quel jour arrivez-vous ?'), findsOneComponent);
    expect(find.text('Choisir une date'), findsOneComponent);
    await tester.click(_button('Suivant'));
    await tester.pump();
    expect(find.text('Samedi'), findsOneComponent);
    controller.setAnswer('days', CvFormAnswer()..choiceIds.v = ['sun', 'fri']);
    await tester.pump();
    await tester.click(_button('Suivant'));
    await tester.pump();
    expect(find.text('Presque fini'), findsOneComponent);
    expect(
      find.text('Le parking ouvre le vendredi à 14 h.'),
      findsOneComponent,
    );
    // Its text is markdown: a strong part, a link opened in a new tab.
    expect(
      (find
                  .ancestor(
                    of: find.text('suivez les panneaux'),
                    matching: find.tag('span'),
                  )
                  .evaluate()
                  .first
                  .component
              as DomComponent)
          .styles
          ?.properties['font-weight'],
      '700',
    );
    var services = funiPlatformServices;
    addTearDown(() => funiPlatformServices = services);
    var memory = funiPlatformServices = FuniMemoryPlatformServices();
    await tester.click(
      find.ancestor(of: find.text('le plan'), matching: find.tag('span')).first,
    );
    expect(memory.launchedUrls, [Uri.parse('https://example.com/plan')]);
    await tester.click(_button('Suivant'));
    await tester.pump();
    expect(find.text('Une remarque ?'), findsOneComponent);
    // Back and forth.
    await tester.click(_button('Retour'));
    await tester.pump();
    expect(find.text('Presque fini'), findsOneComponent);
    await tester.click(_button('Suivant'));
    await tester.pump();
    await tester.click(_button('Suivant'));
    await tester.pump();

    // The end: a failed send can be tried again.
    expect(find.text('Vos réponses sont prêtes.'), findsOneComponent);
    expect(find.text('8 / 8'), findsOneComponent);
    await tester.click(_button('Envoyer'));
    await tester.pump();
    await tester.pump();
    expect(sends, 1);
    expect(find.textContaining("L'envoi n'a pas abouti"), findsOneComponent);
    await tester.click(_button('Envoyer'));
    await tester.pump();
    await tester.pump();
    expect(sends, 2);
    expect(
      [for (var answer in sent!) answer.toMap()],
      [
        {'id': 'name', 'text': 'Sacha'},
        {'id': 'transport', 'choiceId': 'car'},
        {'id': 'pool', 'bool': true},
        {'id': 'seats', 'int': 3},
        {
          'id': 'days',
          'choiceIds': ['fri', 'sun'],
        },
      ],
    );
    expect(
      find.text('Merci ! Nous revenons vers vous pour les trajets.'),
      findsOneComponent,
    );
    expect(find.text('Envoyer'), findsNothing);
  });

  testComponents('one page: every question, the errors at the send', (
    tester,
  ) async {
    var controller = FormPlayerController(
      form: formPlayerDemoForm(layout: formLayoutPage),
    );
    List<CvFormAnswer>? sent;
    tester.pumpComponent(
      funiUiJaspr.component(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: FormPlayerView(
                controller: controller,
                skipStart: true,
                onSend: (answers) async => sent = answers,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    // Every question that shows, no start screen, no counter.
    expect(find.text('Commencer'), findsNothing);
    expect(find.text('Votre prénom *'), findsOneComponent);
    expect(find.text('Comment venez-vous ? *'), findsOneComponent);
    expect(find.text('Une remarque ?'), findsOneComponent);
    expect(find.text("Pouvez-vous emmener quelqu'un ? *"), findsNothing);
    expect(find.text('Suivant'), findsNothing);

    await tester.click(_button('Envoyer'));
    await tester.pump();
    expect(sent, isNull);
    expect(find.text('Une réponse est attendue.'), findsNComponents(2));

    controller.setAnswer('name', CvFormAnswer()..text.v = 'Sacha');
    controller.setAnswer('transport', CvFormAnswer()..choiceId.v = 'car');
    await tester.pump();
    // The question the car brings, on the same page.
    expect(find.text("Pouvez-vous emmener quelqu'un ? *"), findsOneComponent);
    controller.setAnswer('pool', CvFormAnswer()..boolValue.v = false);
    await tester.pump();
    await tester.click(_button('Envoyer'));
    await tester.pump();
    await tester.pump();
    expect(
      [for (var answer in sent!) answer.id.v],
      ['name', 'transport', 'pool'],
    );
    expect(
      find.text('Merci ! Nous revenons vers vous pour les trajets.'),
      findsOneComponent,
    );
  });
}
