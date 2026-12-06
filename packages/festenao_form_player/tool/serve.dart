/// A form server on this machine, to run the page of the forms against
/// (Flutter or jaspr) without Firebase nor a deploy:
///
/// ```sh
/// dart run tool/serve.dart [--port 4997]
/// ```
///
/// It prints the arguments of the page, then reads commands: `change
/// <form>` (a required question added, its version bumped: the page of a
/// respondent sees its answers refused, reads it again), `open|close|draft
/// <form>`, `entries <form>`, `quit`. Its Firestore is in memory: nothing
/// is kept.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:festenao_form/festenao_form.dart';

import 'src/form_local_server.dart';

/// The port by default, apart from the 4999 of the other local servers.
const _defaultPort = 4997;

Future<void> main(List<String> arguments) async {
  var parser = ArgParser()
    ..addOption('port', defaultsTo: '$_defaultPort', help: 'The http port.')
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
  if (port == null || results.rest.isNotEmpty) {
    stderr.writeln(parser.usage);
    exit(64);
  }
  var server = await FormLocalServer.start(port: port);
  var api = server.apiUri;
  var app = server.app;
  stdout.writeln(
    '''

Form api: $api (app $app)
Forms: ${[for (var id in formLocalForms().keys) '/f/${server.projectId}/$id'].join(', ')} (Flutter: --route /${server.projectId}/<form>)
  (draft: not found; soon: open in a week)

Flutter (packages_flutter/festenao_form_player_flutter_app):
  flutter run -d linux --dart-define=FESTENAO_FORM_API=$api --dart-define=FESTENAO_FORM_APP=$app
jaspr (packages/festenao_form_player_jaspr_app):
  dart run tool/build.dart --api $api --app $app && dart run tool/serve.dart

Commands: change <form>, open <form>, close <form>, draft <form>, entries <form>, quit''',
  );

  var lines = stdin.transform(utf8.decoder).transform(const LineSplitter());
  await for (var line in lines) {
    var words = line.trim().split(RegExp(r'\s+'));
    var command = words.first;
    var formId = words.length > 1 ? words[1] : null;
    try {
      switch ((command, formId)) {
        case ('quit' || 'exit', _):
          await server.close();
          exit(0);
        case ('change', var formId?):
          var form = await server.changeForm(formId);
          stdout.writeln(
            form == null
                ? 'No form $formId'
                : '$formId: version ${form.version.v}',
          );
        case ('open' || 'close' || 'draft', var formId?):
          var status = switch (command) {
            'open' => formStatusOpen,
            'close' => formStatusClosed,
            _ => formStatusDraft,
          };
          var form = await server.setStatus(formId, status);
          stdout.writeln(form == null ? 'No form $formId' : '$formId: $status');
        case ('entries', var formId?):
          var entries = await server.entries(formId);
          stdout.writeln('$formId: ${entries.length} entries');
          for (var entry in entries) {
            var answers = entry.answers.v ?? <CvFormAnswer>[];
            stdout.writeln(
              '  ${entry.id} (v${entry.formVersion.v}): '
              '${[for (var answer in answers) _answerText(answer)].join(', ')}',
            );
          }
        case ('', _):
          break;
        default:
          stdout.writeln(
            'Commands: change <form>, open <form>, close <form>, '
            'draft <form>, entries <form>, quit',
          );
      }
    } catch (e) {
      stdout.writeln('Error: $e');
    }
  }
  await server.close();
}

/// `id=value` of [answer], the value of its type.
String _answerText(CvFormAnswer answer) {
  var map = answer.toMap()..remove(answer.id.name);
  var value = map.values.length == 1 ? map.values.first : map;
  return '${answer.id.v}=$value';
}
