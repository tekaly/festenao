/// Serves the build of the page (build/jaspr, `dart run tool/build.dart`)
/// on this machine, as its host does: a file at its path, `index.html` for
/// any other path below the folder of the page (its `<base href>`, `/f/`:
/// `/f/<project>/<form>`); `/` leads to the folder.
///
/// ```sh
/// dart run tool/serve.dart [--port 8090]
/// ```
library;

import 'dart:io';

import 'package:args/args.dart';
import 'package:path/path.dart';

/// Where jaspr writes the site.
const _buildPath = 'build/jaspr';

const _contentTypes = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.ico': 'image/x-icon',
  '.woff2': 'font/woff2',
};

Future<void> main(List<String> arguments) async {
  var parser = ArgParser()
    ..addOption('port', defaultsTo: '8090', help: 'The http port.')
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
  var port = int.tryParse(results.option('port')!);
  var root = Directory(_buildPath).absolute;
  if (port == null || results.rest.isNotEmpty) {
    stderr.writeln(parser.usage);
    exit(64);
  }
  if (!File(join(root.path, 'index.html')).existsSync()) {
    stderr.writeln('No $_buildPath/index.html: dart run tool/build.dart');
    exit(1);
  }
  var index = File(join(root.path, 'index.html'));
  // The folder of the page, as its build wrote it.
  var base =
      RegExp(
        r'<base href="([^"]*)">',
      ).firstMatch(index.readAsStringSync())?.group(1) ??
      '/';
  var server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  stdout.writeln(
    'http://localhost:${server.port}$base ($_buildPath, '
    'index.html for any other path below $base)',
  );
  await for (var request in server) {
    var path = request.uri.path;
    if (!path.startsWith(base)) {
      // Out of the folder of the page: its root leads to it.
      if (path == '/') {
        await request.response.redirect(Uri(path: base));
      } else {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      }
      continue;
    }
    var segments = Uri(
      path: path.substring(base.length),
    ).pathSegments.where((s) => s.isNotEmpty);
    var file = File(joinAll([root.path, ...segments]));
    // Never a file out of the build (a `..` segment).
    if (segments.contains('..') ||
        !isWithin(root.path, file.path) ||
        !file.existsSync()) {
      file = index;
    }
    request.response.headers.set(
      HttpHeaders.contentTypeHeader,
      _contentTypes[extension(file.path)] ?? 'application/octet-stream',
    );
    await request.response.addStream(file.openRead());
    await request.response.close();
  }
}
