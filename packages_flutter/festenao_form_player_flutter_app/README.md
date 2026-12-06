# festenao_form_player_flutter_app

The page of the forms (`../../packages/festenao_form_player`) run by
Flutter: the host target to develop and debug it (`flutter run -d linux`,
hot reload, DevTools). The page shipped is
`../../packages/festenao_form_player_jaspr_app`.

Without `--dart-define`s it plays the demo forms; for a server (the local
one of `festenao_form_player`, `tool/serve.dart`, prints its values):

```sh
flutter run -d linux \
    --dart-define=FESTENAO_FORM_API=<url of the command function> \
    --dart-define=FESTENAO_FORM_APP=<app> \
    [--dart-define=FESTENAO_FORM_DATA_ID=<id>] [--route /<project>/<form>]
```

A form is at `<project>/<form>` in the folder of the page: `--route` on a
desktop; on the web, the path below the base href (`/f/` on the hosts of
the page, `/f/<project>/<form>`).

The platform folders are not kept in git: create the one to run on first
(`flutter create --platforms linux .`); `dart run tool/build.dart
--web-folder-only` creates `web/` (`dart run tool/build.dart` builds the
web version in `build/web`, base href `/f/`).
