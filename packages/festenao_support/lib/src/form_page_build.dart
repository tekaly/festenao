import 'dart:io';
import 'dart:isolate';

import 'package:dev_build/shell.dart';
import 'package:path/path.dart';

/// The folder of the page of the forms in the site of an app, its base
/// href (`/f/`): a form is answered at `/f/<project>/<form>`, the hosting
/// rewriting `/f/**` to `/f/index.html`.
const festenaoFormPageFolder = 'f';

/// The jaspr app of the page of the forms
/// (`packages/festenao_form_player_jaspr_app`) in the festenao checkout
/// this package comes from: the local checkout when a
/// `pubspec_overrides.yaml` points there, the git checkout of the pub cache
/// otherwise.
Future<String> festenaoFormPageAppPath() async {
  var libUri = await Isolate.resolvePackageUri(
    Uri.parse('package:festenao_support/festenao_form_page.dart'),
  );
  if (libUri == null) {
    throw StateError('package:festenao_support not resolved');
  }
  // <festenao>/packages/festenao_support/lib/festenao_form_page.dart
  var packagesPath = dirname(dirname(dirname(libUri.toFilePath())));
  return join(packagesPath, 'festenao_form_player_jaspr_app');
}

/// Builds the page of the forms for the server [api] (the url of its http
/// command function) serving [app], and copies it to
/// `<publicPath>/<folder>/` (the hosted folder of the site of the app),
/// replacing what was there.
///
/// [appPath] is the jaspr app of the page, [festenaoFormPageAppPath] by
/// default; [folder] the folder of the page in the site, its base href
/// ([festenaoFormPageFolder] by default).
///
/// The about screen of a form says [siteName] (the name of the app,
/// `FormSpot`) and links to [adminUrl], where its organizer manages it
/// (`{project}` and `{form}` standing for its ids,
/// `https://formspotapp.web.app/form/{form}`): neither when null.
Future<void> buildFestenaoFormPage({
  required String publicPath,
  required Uri api,
  required String app,
  String folder = festenaoFormPageFolder,
  String? appPath,
  String? siteName,
  String? adminUrl,
}) async {
  appPath ??= await festenaoFormPageAppPath();
  if (!File(join(appPath, 'tool', 'build.dart')).existsSync()) {
    throw StateError('No page app in $appPath (tool/build.dart)');
  }
  var build = [
    'run',
    'tool/build.dart',
    '--api',
    api.toString(),
    '--app',
    app,
    '--base-href',
    '/$folder/',
    if (siteName != null) ...['--site-name', siteName],
    if (adminUrl != null) ...['--admin', adminUrl],
  ];
  await Shell(workingDirectory: appPath).run('''
dart pub get
dart ${shellArguments(build)}
''');
  var target = Directory(join(publicPath, folder));
  if (target.existsSync()) {
    await target.delete(recursive: true);
  }
  await _copyDirectory(Directory(join(appPath, 'build', 'jaspr')), target);
}

Future<void> _copyDirectory(Directory source, Directory target) async {
  await target.create(recursive: true);
  await for (var entity in source.list(followLinks: false)) {
    var to = join(target.path, basename(entity.path));
    if (entity is Directory) {
      await _copyDirectory(entity, Directory(to));
    } else if (entity is File) {
      await entity.copy(to);
    }
  }
}
