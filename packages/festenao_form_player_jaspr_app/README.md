# festenao_form_player_jaspr_app

The page of the forms (`../festenao_form_player`) as html, run by jaspr in
client mode: a static folder to host anywhere. The page is in its own
folder of the site (its `<base href>`, `/f/` by default) and each form at
its path below it, `/f/<project>/<form>`: the host serves `index.html` for
every path below that folder (a Firebase hosting rewrite of `/f/**` to
`/f/index.html`).

Build it in `build/jaspr`:

```sh
# For a server: the url of its http command function, its app.
dart run tool/build.dart --api <url> --app <app> [--data-id <id>] \
    [--base-href /<folder>/]
# Without a server: the demo forms.
dart run tool/build.dart
```

The server goes in the `<meta>` tags of the page, the folder in its
`<base href>`: one build per host and flavor. The deploy is the host's own
tool. Until a form gives its name, the tab shows the title of the html
(`Formulaire`).

The local storage of the site holds the respondent id
(`festenao_form.respondent`), the forms read and the answers not sent yet
(`festenao_form/<key>`, tekartik_prefs_browser).

To try a build on this machine, `dart run tool/serve.dart [--port 8090]`
serves it as its host does (`index.html` below its folder); with the local
form server of `../festenao_form_player` (`tool/serve.dart`), build it for
that server first (the api url and app it prints).

`build.yaml` asks for fine dart2js modules: build_web_compilers refuses a
module reaching `dart:io`, and the default modules are a whole package.
The page imports the client side of the form api only
(`festenao_form_common/festenao_form_api.dart`).

To develop it, run it by Flutter:
`../../packages_flutter/festenao_form_player_flutter_app`.
