import 'dart:math';

import 'package:festenao_form_player/festenao_form_player.dart';
import 'package:test/test.dart';

void main() {
  group('route', () {
    test('a form, else none', () {
      FormPlayerRoute route(String url) =>
          FormPlayerRoute.fromUri(Uri.parse(url));
      // The path in the folder of the page (`/f/` on its hosts).
      expect(route('/p1/f1'), const FormPlayerRoute.form('p1', 'f1'));
      expect(route('/p1/f1/'), const FormPlayerRoute.form('p1', 'f1'));
      // The query and the fragment do not matter.
      expect(route('/p1/f1?utm=x#top'), const FormPlayerRoute.form('p1', 'f1'));
      // Decoded ids.
      expect(route('/p%2F1/f%201'), const FormPlayerRoute.form('p/1', 'f 1'));
      for (var url in ['/', '/p1', '/p1/f1/more', '/f/p1/f1']) {
        expect(route(url), const FormPlayerRoute.none(), reason: url);
      }
      expect(route('/').isForm, isFalse);
    });

    test('its path, each id encoded', () {
      expect(const FormPlayerRoute.form('p1', 'f1').uri.toString(), '/p1/f1');
      var odd = const FormPlayerRoute.form('p/1', 'f?1#x');
      expect(odd.uri.toString(), '/p%2F1/f%3F1%23x');
      expect(FormPlayerRoute.fromUri(odd.uri), odd);
      expect(const FormPlayerRoute.none().uri.toString(), '/');
    });
  });

  group('config', () {
    test('read from the metas of the page', () {
      FormPlayerConfig? config(Map<String, String> metas) =>
          FormPlayerConfig.fromMeta((name) => metas[name]);
      var read = config({
        formPlayerMetaApi: ' https://api.example.test/command ',
        formPlayerMetaApp: 'app1',
      })!;
      expect(read.apiUri, Uri.parse('https://api.example.test/command'));
      expect(read.app, 'app1');
      expect(read.dataId, isNull);
      var orga = config({...read.metas, formPlayerMetaDataId: 'orga'})!;
      expect(orga.dataId, 'orga');
      expect(orga.metas, {
        formPlayerMetaApi: 'https://api.example.test/command',
        formPlayerMetaApp: 'app1',
        formPlayerMetaDataId: 'orga',
      });
      // The about screen: the name of the app, the organizer's link.
      var about = config({
        ...read.metas,
        formPlayerMetaSiteName: 'FormSpot',
        formPlayerMetaAdmin: 'https://forms.test/form/{form}',
      })!;
      expect(about.siteName, 'FormSpot');
      expect(about.adminUriTemplate, 'https://forms.test/form/{form}');
      expect(about.metas, {
        formPlayerMetaApi: 'https://api.example.test/command',
        formPlayerMetaApp: 'app1',
        formPlayerMetaSiteName: 'FormSpot',
        formPlayerMetaAdmin: 'https://forms.test/form/{form}',
      });
      expect(
        about.adminUriOf(projectId: 'p1', formId: 'f 1'),
        Uri.parse('https://forms.test/form/f%201'),
      );
      expect(read.adminUriOf(projectId: 'p1', formId: 'f1'), isNull);
      // None, or incomplete: the demo.
      expect(config({}), isNull);
      expect(config({formPlayerMetaApi: 'https://x.test/c'}), isNull);
      expect(config({formPlayerMetaApp: 'app1'}), isNull);
      expect(
        config({formPlayerMetaApi: 'command', formPlayerMetaApp: 'app1'}),
        isNull,
      );
      expect(
        config({formPlayerMetaApi: ' ', formPlayerMetaApp: 'app1'}),
        isNull,
      );
    });
  });

  test('the link of the organizer: its ids encoded, http(s) only', () {
    Uri? uri(String? template) =>
        formPlayerAdminUri(template, projectId: 'p/1', formId: 'f#1');
    expect(
      uri('https://a.test/p/{project}/f/{form}'),
      Uri.parse('https://a.test/p/p%2F1/f/f%231'),
    );
    expect(uri('http://localhost:8080/{form}'), isNotNull);
    expect(uri(null), isNull);
    expect(uri(''), isNull);
    expect(uri('javascript:alert(1)'), isNull);
    expect(uri('/relative/{form}'), isNull);
  });

  test('the page of a build: its server, its folder', () {
    const page = '''<!DOCTYPE html>
<html lang="fr">
<head>
  <base href="/">
  <meta charset="utf-8">
  <title>Formulaire</title>
</head>
<body></body>
</html>
''';
    var config = FormPlayerConfig(
      apiUri: Uri.parse('https://api.example.test/command?a=1&b="2"'),
      app: 'app1',
      dataId: 'orga',
    );
    var built = formPlayerPageHtml(page, config: config, baseHref: '/forms/');
    expect(built, contains('<base href="/forms/">'));
    expect(built, isNot(contains('<base href="/">')));
    expect(
      built,
      contains(
        '  <meta name="festenao-form-api" '
        'content="https://api.example.test/command?a=1&amp;b=%222%22">\n'
        '  <meta name="festenao-form-app" content="app1">\n'
        '  <meta name="festenao-form-data-id" content="orga">\n'
        '</head>',
      ),
    );
    // What the page reads back.
    String? meta(String name) => RegExp('<meta name="$name" content="([^"]*)">')
        .firstMatch(built)
        ?.group(1)
        ?.replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"');
    var read = FormPlayerConfig.fromMeta(meta)!;
    expect(read.metas, config.metas);
    // Built again for another server: one set of tags.
    var rebuilt = formPlayerPageHtml(
      built,
      config: FormPlayerConfig(apiUri: Uri.parse('https://b.test/c'), app: 'b'),
    );
    expect(RegExp('festenao-form-api').allMatches(rebuilt), hasLength(1));
    expect(rebuilt, isNot(contains('festenao-form-data-id')));
    expect(rebuilt, contains('<base href="/forms/">'));
    // A page without a base: added.
    expect(
      formPlayerPageHtml('<html><head></head></html>', baseHref: '/'),
      '<html><head>\n  <base href="/"></head></html>',
    );
    expect(
      () => formPlayerPageHtml(page, baseHref: 'forms'),
      throwsArgumentError,
    );
  });

  test('respondent ids', () {
    var id = formPlayerNewRespondentId();
    expect(id, hasLength(formPlayerRespondentIdLength));
    expect(formPlayerIsRespondentId(id), isTrue);
    expect(formPlayerNewRespondentId(), isNot(id));
    expect(
      formPlayerNewRespondentId(Random(1)),
      formPlayerNewRespondentId(Random(1)),
    );
    for (var kept in [null, '', 'short', '${id}x', '${id.substring(1)}-']) {
      expect(formPlayerIsRespondentId(kept), isFalse, reason: kept);
    }
  });
}
