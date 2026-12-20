/// The fonts of the sites, served from this package: one copy of each file
/// for every site, instead of one in each site's `web/fonts/`.
///
/// No jaspr import: a site tool (`tool/site_tool.dart`) reads
/// [festenaoJasprFontsFolder] through `package:festenao_jaspr/fonts.dart`.
library;

/// The folder of the font files of this package in a site build, relative
/// to the site root: `jaspr build` writes the `lib/` of every package under
/// `packages/<package>/`, and `jaspr serve` serves it there.
///
/// The site keeps it in its build: `JasprSite(packageAssets:
/// [festenaoJasprFontsFolder])` of tekartik_jaspr_build, which otherwise
/// deletes `packages/`.
const festenaoJasprFontsFolder = 'packages/festenao_jaspr/fonts/';

/// A font file of a site and the `@font-face` rule declaring it.
class SiteFont {
  /// The family the css asks for (`Poppins`).
  final String family;

  /// The url of the file, relative to the `<base href>` of the pages
  /// (`packages/festenao_jaspr/fonts/poppins/poppins-regular.woff2`); also
  /// the `href` of a preload link (`siteDocument(preloadFonts:)`).
  final String path;

  /// The css `font-weight` of the file (400 regular, 700 bold).
  final int weight;

  /// The end of the weights the file stands for, null for [weight] alone:
  /// with 700, a semi bold file (600) also draws the bold texts
  /// (`font-weight: 600 700`), no second file downloaded.
  final int? weightMax;

  /// The css `font-style` of the file: `normal` or `italic`.
  final String style;

  /// A font file of [family] at [path], of [weight] (up to [weightMax]) and
  /// [style].
  const SiteFont(
    this.family,
    this.path, {
    this.weight = 400,
    this.weightMax,
    this.style = 'normal',
  });

  /// The same file standing for the weights [weight] to [weightMax]
  /// (`sitePoppinsSemiBold.upTo(700)`).
  SiteFont upTo(int weightMax) => SiteFont(
    family,
    path,
    weight: weight,
    weightMax: weightMax,
    style: style,
  );

  /// The same file at [prefix] followed by [path]: `withPrefix('/')` for a
  /// site without a `<base href>` whose pages also live in folders
  /// (`/fr/`), where a relative url would point below the page
  /// (`/fr/packages/...`).
  SiteFont withPrefix(String prefix) => SiteFont(
    family,
    '$prefix$path',
    weight: weight,
    weightMax: weightMax,
    style: style,
  );

  /// The css `font-weight` of the rule: `600`, or a range (`600 700`).
  String get fontWeightCss => weightMax == null || weightMax == weight
      ? '$weight'
      : '$weight $weightMax';

  /// The css `format()` of the file, from its extension (`woff2`, `woff`,
  /// `truetype`, `opentype`), null for another one.
  String? get format => switch (path.split('.').last.toLowerCase()) {
    'woff2' => 'woff2',
    'woff' => 'woff',
    'ttf' => 'truetype',
    'otf' => 'opentype',
    _ => null,
  };

  /// The `@font-face` rule of the file, its text shown at once in a
  /// fallback font while it loads when [display] is `swap`.
  String fontFaceCss({String display = 'swap'}) {
    var format = this.format;
    return '@font-face {\n'
        "  font-family: '$family';\n"
        '  font-style: $style;\n'
        '  font-weight: $fontWeightCss;\n'
        '  font-display: $display;\n'
        "  src: url('$path')${format == null ? '' : " format('$format')"};\n"
        '}\n';
  }

  @override
  String toString() => 'SiteFont($family $fontWeightCss $style, $path)';
}

/// The `@font-face` rules of [fonts], for the stylesheet of the pages
/// (`siteDocument(fonts:)` inlines them): the browser downloads a file the
/// first time a text needs it. [display] is the css `font-display`.
String siteFontFaceCss(Iterable<SiteFont> fonts, {String display = 'swap'}) =>
    fonts.map((font) => font.fontFaceCss(display: display)).join();

/// The family of the sites: Poppins (SIL Open Font License,
/// `fonts/poppins/OFL.txt` next to the files).
const sitePoppinsFamily = 'Poppins';

const _poppins = '${festenaoJasprFontsFolder}poppins';

/// Poppins regular (400), the subset of the sites (woff2, 8 KB).
const sitePoppinsRegular = SiteFont(
  sitePoppinsFamily,
  '$_poppins/poppins-regular.woff2',
);

/// Poppins semi bold (600), the subset of the sites (woff2, 8 KB).
const sitePoppinsSemiBold = SiteFont(
  sitePoppinsFamily,
  '$_poppins/poppins-semibold.woff2',
  weight: 600,
);

/// Poppins bold (700), the subset of the sites (woff2, 8 KB).
const sitePoppinsBold = SiteFont(
  sitePoppinsFamily,
  '$_poppins/poppins-bold.woff2',
  weight: 700,
);

/// Poppins extra bold (800), the subset of the sites (woff2, 8 KB).
const sitePoppinsExtraBold = SiteFont(
  sitePoppinsFamily,
  '$_poppins/poppins-extrabold.woff2',
  weight: 800,
);

/// The four Poppins files: regular, semi bold, bold and extra bold. A rule
/// costs nothing until a text uses its weight: a site can declare them all.
const sitePoppinsFonts = [
  sitePoppinsRegular,
  sitePoppinsSemiBold,
  sitePoppinsBold,
  sitePoppinsExtraBold,
];
