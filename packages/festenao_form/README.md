## Forms (festenao_form)

The pure Dart core of the festenao forms (tkform): what a form is, how its
answers are checked, and the state of someone answering it. No Flutter, no
firebase: the same code runs in a player (Flutter or a web page), in an
editor and on the server.

- `CvFormDefinition` (`CvFormDefinitionMixin` for a stored record): texts,
  status, schedule, layout, questions, version.
- `CvFormQuestion`: `id`, `type` (`text`, `int`, `bool`, `choice`,
  `choice_multi`, `date`, `information`), `required`, `choices`, bounds,
  `conditions` ("show when an earlier question has this choice").
- `CvFormAnswer`: the answer to one question.
- `formShownQuestions`, `formValidateAnswers`, `formDefinitionIssues`: the
  conditions, the validation shared by the player and the server, the checks
  of an editor.
- `FormPlayerController`: one question per screen (`current`, `next`,
  `back`) or one page (`shownQuestions`, `validate`), then `entryAnswers`.

Setup `pubspec.yaml`:

```yaml
  festenao_form:
    git:
      url: https://github.com/tekaly/festenao
      path: packages/festenao_form
    version: '>=0.1.0'
```

Details and examples: `skills/festenao-form/SKILL.md`.
