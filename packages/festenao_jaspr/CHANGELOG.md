## 0.1.3

- The Poppins fonts of the sites, served from the package
  (`packages/festenao_jaspr/fonts/poppins/`, 400, 600, 700 and 800, woff2,
  OFL) instead of a copy in each site: `sitePoppinsFonts`, `SiteFont`,
  `siteFontFaceCss`, `festenaoJasprFontsFolder` (`SiteFont.withPrefix('/')`
  for a site without a `<base href>`, `SiteFont.upTo(700)` for a file
  drawing a range of weights), also in
  `package:festenao_jaspr/fonts.dart` (no jaspr import, for the tools).
- `siteDocument(fonts:)`: their `@font-face` rules inlined before the
  stylesheet, in the same `style`. Opt-in, the default is unchanged.

## 0.1.2

- `siteDocument(cssAfterHead: true)`: the inlined stylesheet after the
  title and the share tags of the page, written by its `SiteHead`
  (`SiteInlineCss`): a WhatsApp link preview reads only the start of a
  page. Opt-in, the default is unchanged.

## 0.1.1

- `FaqList(open:)`: the first questions can start open (chordelio).

## 0.1.0

- Initial version, from the buzzerelio, chordelio and sondelio sites:
  `SiteLang`, `Tr`, `SiteHead`, `LanguageLink` (language cookie),
  `FaqList`, `rich`, `siteImage`, `StoreBadges`, `jsonLdScript`, and on the
  server `siteDocument` and `MarkdownFile`.
