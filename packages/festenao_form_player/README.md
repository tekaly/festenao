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
keeps: sent again with the same id and time, an answer stays one entry, with
the last answers sent. The server takes a correction for a day: later the page
sends it as a new entry.

The page keeps on the device (`FormPlayerLocal`, a `KvStore` of
tekartik_prefs, the local storage of the browser; in memory when none is
given):

- each form it read: when the server is out of reach, the form opens as
  last read, with a note;
- the answers sent and not acknowledged yet (`FormPlayerPendingEntry`, one
  per form), kept before each send. A send that fails (the network) says
  they stay on the device; the next visit of their form sends them at the
  opening (then the thank you), or shows them ready to send when the server
  is still out of reach; the next visit of the page sends those of the
  other forms. Refused because the form changed, they are shown on the
  form to be checked; the form closed or gone, they are dropped.

## The about screen

Below a form (open, closed, sent or missing), a discreet *About this form*
opens its about screen (`FormPlayerAboutView`, the answers kept meanwhile):

- who made it: its organizer, with the app named by
  `<meta name="festenao-form-site-name">` (`FormSpot`) when given, and
  where the answers go;
- what the page keeps on the device;
- *Report this form* (a scam, offensive, spam, something else, a message)
  when the api takes reports (`FormPlayerReportApi`: the client of a
  server, `form/report` of festenao_form_common, and the demo); not for a
  missing form;
- *Organizer? Manage this form*, a plain link to
  `<meta name="festenao-form-admin">`, `{project}` and `{form}` standing
  for the ids (`https://formspotapp.web.app/form/{form}`), when given.

The build writes both metas (`tool/build.dart --site-name --admin`,
festenao_support `buildFestenaoFormPage(siteName:, adminUrl:)`).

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

## Outside the workspace

This package and its two runners are not members of the festenao workspace:
each has its own git-ignored `pubspec_overrides.yaml` pointing at the local
checkouts. A new dependency that is not pushed yet
(`tekartik_gsheet_api_utils`, 2026-12-15) needs its path in all three, or
their `pub get` fails, and so does the build of an app that ships this page.
