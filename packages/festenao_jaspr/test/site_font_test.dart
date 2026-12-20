/// The fonts served from this package: their css and their files.
///
/// The vm only: the files are read from `lib/` (`dart:io`).
@TestOn('vm')
library;

import 'dart:io';

import 'package:festenao_jaspr/fonts.dart';
import 'package:path/path.dart';
import 'package:test/test.dart';

void main() {
  test('font face css', () {
    expect(
      siteFontFaceCss([sitePoppinsSemiBold]),
      '@font-face {\n'
      "  font-family: 'Poppins';\n"
      '  font-style: normal;\n'
      '  font-weight: 600;\n'
      '  font-display: swap;\n'
      "  src: url('packages/festenao_jaspr/fonts/poppins/poppins-semibold.woff2')"
      " format('woff2');\n"
      '}\n',
    );
    expect(
      siteFontFaceCss(sitePoppinsFonts, display: 'optional'),
      allOf(
        contains('font-display: optional;'),
        isNot(contains('font-display: swap;')),
      ),
    );
    expect(
      '@font-face'.allMatches(siteFontFaceCss(sitePoppinsFonts)).length,
      4,
    );
  });

  test('with a prefix', () {
    var font = sitePoppinsExtraBold.withPrefix('/');
    expect(
      font.path,
      '/packages/festenao_jaspr/fonts/poppins/poppins-extrabold.woff2',
    );
    expect(font.family, sitePoppinsFamily);
    expect(font.weight, 800);
    expect(font.style, 'normal');
    expect(
      font.fontFaceCss(),
      contains("src: url('/packages/festenao_jaspr/fonts/poppins/"),
    );
    expect(sitePoppinsExtraBold.path, isNot(startsWith('/')));
  });

  test('a weight range', () {
    var font = sitePoppinsSemiBold.upTo(700).withPrefix('/');
    expect(font.weightMax, 700);
    expect(font.fontWeightCss, '600 700');
    expect(font.fontFaceCss(), contains('font-weight: 600 700;'));
    expect(font.path, '/${sitePoppinsSemiBold.path}');
    expect(sitePoppinsSemiBold.fontWeightCss, '600');
    expect(sitePoppinsSemiBold.upTo(600).fontWeightCss, '600');
  });

  test('format from the extension', () {
    expect(const SiteFont('A', 'a.woff2').format, 'woff2');
    expect(const SiteFont('A', 'a.WOFF').format, 'woff');
    expect(const SiteFont('A', 'a.ttf').format, 'truetype');
    expect(const SiteFont('A', 'a.otf').format, 'opentype');
    expect(const SiteFont('A', 'a.eot').format, isNull);
    expect(
      const SiteFont('A', 'a.eot', weight: 700, style: 'italic').fontFaceCss(),
      allOf(
        contains("src: url('a.eot');"),
        contains('font-style: italic;'),
        contains('font-weight: 700;'),
      ),
    );
  });

  test('every font file is in the package, with its license', () {
    expect(festenaoJasprFontsFolder, endsWith('/'));
    for (var font in sitePoppinsFonts) {
      expect(font.path, startsWith(festenaoJasprFontsFolder));
      // packages/festenao_jaspr/<path> is lib/<path> of this package.
      var file = File(
        join('lib', font.path.substring('packages/festenao_jaspr/'.length)),
      );
      expect(file.existsSync(), isTrue, reason: font.path);
      expect(
        File(join(file.parent.path, 'OFL.txt')).existsSync(),
        isTrue,
        reason: 'the license next to ${font.path}',
      );
    }
  });
}
