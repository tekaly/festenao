/// Builds the page in build/jaspr, for a server or for the demo:
///
/// ```sh
/// dart run tool/build.dart --api <url of the command function> --app <app>
///     [--data-id <id>] [--base-href /<folder>/]
///     [--site-name <name>] [--admin <url, {project} and {form}>]
/// dart run tool/build.dart        # no server: the demo forms
/// ```
///
/// The server goes in the `<meta>` tags of the page (`festenao-form-api`,
/// `festenao-form-app`, `festenao-form-data-id`; for its about screen
/// `festenao-form-site-name`, `festenao-form-admin`), the folder in its
/// `<base href>` (`/f/` by default: a form at `/f/<project>/<form>`): one
/// build per host and flavor, the same code. The deploy is the host's own
/// tool: it puts the build in the folder, serves `index.html` for any path
/// below it.
library;

import 'dart:io';

import 'package:args/args.dart';
import 'package:dev_build/shell.dart';
import 'package:festenao_form_player/festenao_form_player.dart';
import 'package:funi_ui_jaspr/build.dart';
import 'package:path/path.dart';

/// Where jaspr writes the site.
const _buildPath = 'build/jaspr';

Future<void> main(List<String> arguments) async {
  var parser = ArgParser()
    ..addOption(
      'api',
      help: 'The url of the api of the server (its http command function).',
    )
    ..addOption('app', help: 'The app id the server serves.')
    ..addOption(
      'data-id',
      help: 'The data id of the forms in a project, when not "form".',
    )
    ..addOption(
      'base-href',
      help: 'The folder the page is served from.',
      defaultsTo: '/f/',
    )
    ..addOption(
      'site-name',
      help: 'The name of the app hosting the forms, said by the about screen.',
    )
    ..addOption(
      'admin',
      help:
          'The url where the organizer manages a form, {project} and {form} '
          'standing for its ids: the link of the about screen.',
    )
    ..addFlag('help', abbr: 'h', negatable: false, help: 'This help.');
  ArgResults results;
  try {
    results = parser.parse(arguments);
  } on FormatException catch (e) {
    stderr
      ..writeln(e.message)
      ..writeln(parser.usage);
    exit(64);
  }
  if (results.flag('help')) {
    stdout.writeln(parser.usage);
    return;
  }
  if (results.rest.isNotEmpty) {
    stderr
      ..writeln('Unknown arguments: ${results.rest.join(' ')}')
      ..writeln(parser.usage);
    exit(64);
  }
  var api = results.option('api');
  var app = results.option('app');
  FormPlayerConfig? config;
  if (api != null || app != null) {
    config = FormPlayerConfig.fromMeta(
      (name) => switch (name) {
        formPlayerMetaApi => api,
        formPlayerMetaApp => app,
        formPlayerMetaDataId => results.option('data-id'),
        formPlayerMetaSiteName => results.option('site-name'),
        formPlayerMetaAdmin => results.option('admin'),
        _ => null,
      },
    );
    if (config == null) {
      stderr.writeln('--api (an absolute url) and --app go together.');
      exit(64);
    }
  } else {
    for (var option in ['data-id', 'site-name', 'admin']) {
      if (results.option(option) != null) {
        stderr.writeln('--$option needs --api and --app.');
        exit(64);
      }
    }
  }
  var baseHref = results.option('base-href')!;
  if (!baseHref.startsWith('/') || !baseHref.endsWith('/')) {
    stderr.writeln('--base-href is a folder: /, or /<folder>/.');
    exit(64);
  }

  await Shell().run('dart run jaspr_cli:jaspr build');
  // The Dart sources and build_runner's leftovers out.
  await pruneFuniJasprBuild(buildPath: _buildPath);
  var index = File(join(_buildPath, 'index.html'));
  index.writeAsStringSync(
    formPlayerPageHtml(
      index.readAsStringSync(),
      config: config,
      baseHref: baseHref,
    ),
  );
  stdout.writeln(
    '$_buildPath, at $baseHref: '
    '${config == null ? 'the demo forms (no server)' : '${config.app} on ${config.apiUri}'}',
  );
}
