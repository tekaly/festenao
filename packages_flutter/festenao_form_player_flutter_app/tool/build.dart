/// Creates web/ (not kept in git) to run the page of the forms by Flutter
/// in a browser (`flutter run -d chrome`), and builds it in build/web.
///
/// `dart run tool/build.dart [--web-folder-only]` (`--web-folder-only`:
/// web/ only). The page shipped is festenao_form_player_jaspr_app's.
library;

import 'dart:io';

import 'package:dev_build/shell.dart';
import 'package:funi_ui_flutter/build.dart';

/// Only creates web/.
const webFolderOnlyOption = '--web-folder-only';

/// The head of its page.
const webHead = FuniFlutterWebHead(
  title: 'Formulaire',
  description: 'A form of a festenao project.',
  noIndex: true,
  themeColor: '#2E7D5B',
);

Future<void> main(List<String> arguments) async {
  final unknown = arguments.where(
    (argument) => argument != webFolderOnlyOption,
  );
  if (unknown.isNotEmpty) {
    stderr.writeln('Unknown arguments: ${unknown.join(' ')}');
    exit(64);
  }
  await ensureFuniFlutterWeb(head: webHead, create: _createWeb);
  if (arguments.contains(webFolderOnlyOption)) {
    return;
  }
  // In the folder of the page on its hosts: /f/<project>/<form>.
  await Shell().run('flutter build web --release --wasm --base-href /f/');
  stdout.writeln('build/web');
}

/// A throwaway Flutter project of this app's name, web only: its web/ is
/// the app's.
Future<void> _createWeb(String project) async {
  await Shell().run(
    'flutter create --no-pub --platforms web --org com.tekaly.festenao '
    '--project-name festenao_form_player_flutter_app ${shellArgument(project)}',
  );
}
