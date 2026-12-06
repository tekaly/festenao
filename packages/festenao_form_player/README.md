# festenao_form_player

The public page where people fill in a form of a festenao project, as a
funi app (`FormPlayerApp`, pure Dart): one form per url. The page lives in
its own folder of a site, `/f/` on its hosts, and each form is at
`<project>/<form>` in it: `/f/<project>/<form>`. It reads the form from the
server, plays it (`FormPlayerView` of festenao_form_funi), sends the
answers, and when the form changed meanwhile reads it again, keeps the
answers and asks to check them.

Two runners, the same app:

- `../festenao_form_player_jaspr_app`: the page shipped, html run by jaspr.
- `../../packages_flutter/festenao_form_player_flutter_app`: Flutter, to
  develop and debug it.

The server is the form api of festenao_form_common (`FormServerHandler`),
reached over http (`FormPlayerApiClient`). Which server is written in the
page by its build (`<meta name="festenao-form-api">`,
`festenao-form-app`, `festenao-form-data-id`: `FormPlayerConfig`,
`formPlayerPageHtml`), never read from the url: a link cannot send the
answers elsewhere. Without one, the page plays the demo forms
(`FormPlayerApiDemo`, `demo/demo`, `demo/page`, `demo/closed`).

The respondent id (`formPlayerNewRespondentId`) is a random id the device
keeps: sent again with the same id and time, an answer stays one entry.

## A local server

`tool/serve.dart` runs a form server on this machine, in memory: the
festenao server with its form api, the forms of the project `local` (`demo`,
`page`, `closed`, `soon`, `draft`), its answers printed on demand.

```sh
dart run tool/serve.dart [--port 4997]
```

It prints its api url, its app and how to point a runner at it; its
commands (`change <form>`, `open`, `close`, `draft`, `entries <form>`,
`quit`) change a form while a page is open: `change` adds a required
question, as an organizer editing a form someone is answering.
`test/form_local_server_test.dart` drives it over http, as the page does.
