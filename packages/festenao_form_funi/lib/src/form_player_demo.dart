import 'package:festenao_form/festenao_form.dart';

CvFormQuestionChoice _choice(String id, String text, {String? otherType}) =>
    CvFormQuestionChoice()
      ..id.v = id
      ..text.v = text
      ..otherType.setValue(otherType);

/// A form with a question of each type and two conditions (the car, then
/// the free seats), in French: for a demo, a preview or a test. One
/// question per screen unless [layout] says [formLayoutPage].
CvFormDefinition formPlayerDemoForm({String? layout}) => CvFormDefinition()
  ..name.v = 'Venir au festival'
  ..welcome.v = 'Quelques questions pour organiser les trajets.'
  ..description.v = 'Deux minutes, et vous pouvez *revenir en arrière*.'
  ..thankYou.v = 'Merci ! Nous revenons vers vous pour les trajets.'
  ..status.v = formStatusOpen
  ..layout.setValue(layout)
  ..version.v = 1
  ..questions.v = [
    CvFormQuestion()
      ..id.v = 'name'
      ..type.v = formQuestionTypeText
      ..text.v = 'Votre prénom'
      ..required.v = true,
    CvFormQuestion()
      ..id.v = 'transport'
      ..type.v = formQuestionTypeChoice
      ..text.v = 'Comment venez-vous ?'
      ..required.v = true
      ..choices.v = [
        _choice('car', 'En voiture'),
        _choice('train', 'En train'),
        _choice('bike', 'À vélo'),
        _choice('other', 'Autrement', otherType: formOtherTypeText),
      ],
    CvFormQuestion()
      ..id.v = 'pool'
      ..type.v = formQuestionTypeBool
      ..text.v = 'Pouvez-vous emmener quelqu\'un ?'
      ..required.v = true
      ..conditions.v = [
        CvFormQuestionCondition()
          ..questionId.v = 'transport'
          ..choiceIds.v = ['car'],
      ],
    CvFormQuestion()
      ..id.v = 'seats'
      ..type.v = formQuestionTypeInt
      ..text.v = 'Combien de places libres ?'
      ..required.v = true
      ..intMin.v = 1
      ..intMax.v = 8
      ..intPresets.v = [1, 2, 3, 4]
      ..conditions.v = [
        CvFormQuestionCondition()
          ..questionId.v = 'pool'
          ..boolValue.v = true,
      ],
    CvFormQuestion()
      ..id.v = 'arrival'
      ..type.v = formQuestionTypeDate
      ..text.v = 'Quel jour arrivez-vous ?'
      ..dateMin.v = '2027-07-08'
      ..dateMax.v = '2027-07-11',
    CvFormQuestion()
      ..id.v = 'days'
      ..type.v = formQuestionTypeChoiceMulti
      ..text.v = 'Quels jours êtes-vous là ?'
      ..choices.v = [
        _choice('fri', 'Vendredi'),
        _choice('sat', 'Samedi'),
        _choice('sun', 'Dimanche'),
      ],
    CvFormQuestion()
      ..id.v = 'info'
      ..type.v = formQuestionTypeInformation
      ..title.v = 'Presque fini'
      // Markdown, as every text of a form but those of the questions.
      ..text.v =
          'Le parking ouvre le vendredi à 14 h.\n\n'
          'Pour y venir, **suivez les panneaux** ou voyez '
          '[le plan](https://example.com/plan).',
    CvFormQuestion()
      ..id.v = 'note'
      ..type.v = formQuestionTypeText
      ..textFormat.v = formTextFormatMultiline
      ..text.v = 'Une remarque ?'
      ..hint.v = 'Bagages encombrants, horaires…',
  ];
