## Forms in a Flutter app (festenao_form_flutter)

The Flutter side of the festenao forms (tkform), on `festenao_form_common`:

- `FormsScreen`: the forms of a project, a row opens one, its edit icon its
  editor, a button creates one.
- `FormScreen`: a form as its organizers read it (its questions, its
  settings, its answers), *Edit*, *Preview*, open and close.
- `FormEditScreen` (`showFormEditor`) and `FormQuestionEditScreen`: the
  editor, its questions (types, choices, bounds, "show if" conditions) and
  its settings; *Save* writes one new version.
- `FormResultsView`: the summary and each answer, read through the api.
- `FormPlayerWidget`, `FormQuestionsWidget`: the player of
  `festenao_form_funi` (the one of the html page) in a Flutter app.

English and French texts, from the locale of the app. The festenao
dashboard mounts these screens under a project (`DashboardFormRouteModule`).

Setup `pubspec.yaml`:

```yaml
  festenao_form_flutter:
    git:
      url: https://github.com/tekaly/festenao
      path: packages_flutter/festenao_form_flutter
```

Screenshots of every screen: `flutter test tool/screenshot_test.dart`.
Details: `skills/festenao-form-flutter/SKILL.md`.
