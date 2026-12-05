import 'package:festenao_form/festenao_form.dart';
import 'package:test/test.dart';

void main() {
  test('a survey of the first model, read with the new names', () {
    var form = formDefinitionFromSurveyMap({
      'name': 'Trajets',
      'description': 'Comment venez-vous ?',
      'welcome': 'Bienvenue',
      'spreadsheetId': 'not part of a definition',
      'questions': {
        'questions': [
          {
            'id': 'transport',
            'sheetColumn': 'Transport',
            'text': 'Votre moyen de transport',
            'hint': 'Le principal',
            'answerType': 'choice',
            'answerChoices': [
              {'id': 'car', 'text': 'Voiture', 'sheetValue': 'voiture'},
              {'id': 'other', 'text': 'Autre', 'otherAnswerType': 'text'},
            ],
          },
          {
            'id': 'seats',
            'text': 'Places libres',
            'answerType': 'int',
            'answerEmptyAllowed': true,
            'answerIntMin': 0,
            'answerIntMax': 8,
            'answerIntPresets': [1, 2, 3],
            'conditions': {
              'list': [
                {'questionId': 'transport', 'answerChoiceId': 'car'},
              ],
            },
          },
        ],
      },
    });
    expect(form.toMap(), {
      'name': 'Trajets',
      'welcome': 'Bienvenue',
      'description': 'Comment venez-vous ?',
      'questions': [
        {
          'id': 'transport',
          'type': 'choice',
          'text': 'Votre moyen de transport',
          'hint': 'Le principal',
          'required': true,
          'choices': [
            {'id': 'car', 'text': 'Voiture', 'sheetValue': 'voiture'},
            {'id': 'other', 'text': 'Autre', 'otherType': 'text'},
          ],
          'sheetColumn': 'Transport',
        },
        {
          'id': 'seats',
          'type': 'int',
          'text': 'Places libres',
          'intMin': 0,
          'intMax': 8,
          'intPresets': [1, 2, 3],
          'conditions': [
            {'questionId': 'transport', 'choiceId': 'car'},
          ],
        },
      ],
    });
    // It runs as it did: the seats only for the car.
    expect(formDefinitionIssues(form), isEmpty);
    var shown = formShownQuestions(
      form,
      formAnswersById([
        CvFormAnswer()
          ..id.v = 'transport'
          ..choiceId.v = 'car',
      ]),
    );
    expect([for (var question in shown) question.id.v], ['transport', 'seats']);
  });

  test('a survey without questions', () {
    expect(formDefinitionFromSurveyMap({'name': 'Vide'}).toMap(), {
      'name': 'Vide',
      'questions': <Object?>[],
    });
  });
}
