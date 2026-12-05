## Form player on funi (festenao_form_funi)

Experimental. The player of a festenao form (`festenao_form`) written once
with funi widgets (`tekaly/funi`, a Flutter-like ui api in pure Dart):

- in a Flutter app: `funiUiFlutter.widget(FormPlayerView(...))`
  (`funi_ui_flutter`);
- as an html page: `funiUiJaspr.component(...)` or `funiUiJaspr.runApp(...)`
  (`funi_ui_jaspr`), a few hundred KB of script instead of a Flutter web
  build.

```dart
var controller = FormPlayerController(form: form);
FormPlayerView(
  controller: controller,
  onSend: (answers) => api.addEntry(answers), // throws: "try again"
);
```

`FormPlayerView` goes from the start screen to the thank you, one question
per screen or on one page as the form says; `FormQuestionView` draws one
question, for a host that lays the questions out itself (after the fixed
sections of a registration form). `FormPlayerStrings` holds the texts of the
player (French, English).

`example/form_player_jaspr_app` is the demo form as a page
(`dart run jaspr_cli:jaspr build`, then serve `build/jaspr`; `?layout=page`
for one page, `?start=0` to skip the start screen).

Not a member of the festenao workspace: funi and its jaspr renderer have
their own constraints (a jaspr beta).

The page centers the player in a container of 560 at most, as a Flutter
screen would. It needs funi_ui_jaspr with its fill fixes of 2026-12-05:
before them the html column was as narrow as its text (a box around a
widget built later did not fill) and `width: double.infinity` failed.
