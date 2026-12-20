# festenao_jaspr

Shared [jaspr](https://jaspr.site) components of the festenao and youpi
static sites (jaspr `mode: static`): what every site page needs, the design
left to each site.

- `SiteLang` and `Tr`: English (default, at the root) and French (under
  `/fr/`), a text in both or it does not compile.
- `SiteHead` from `SiteHeadData`: title, description, canonical, `hreflang`
  pairs plus `x-default`, robots noindex, OpenGraph, Twitter, JSON-LD.
- `LanguageLink`: the link to the other language that also sets the
  `firebase-language-override` cookie, so that Firebase Hosting i18n
  rewrites keep serving the chosen language.
- `FaqList` (native `details`, `open:` for the first ones), `rich` (`**bold**` and `[text](url)`),
  `siteImage` (sized, lazy, 2x), `StoreBadges`, `jsonLdScript`.
- The fonts of the sites, served from this package (`lib/fonts/`, one copy
  for every site): `sitePoppinsFonts` (Poppins 400, 600, 700 and 800, woff2,
  OFL), `SiteFont`, `siteFontFaceCss`; `package:festenao_jaspr/fonts.dart`
  has them without jaspr, for the site tools.
- `package:festenao_jaspr/server.dart` (server only, `dart:io`):
  `siteDocument` (theme colour, fonts preload, `@font-face` rules and
  stylesheet inlined) and `MarkdownFile` (legal pages from
  `content/legal/*.md`).

Build and deploy the site with `tekartik_jaspr_build`
(`tekartik/app_build.dart`, `packages/jaspr_build`): it makes the i18n copies
from the `hreflang` links this package writes.

## Setup

```yaml
dependencies:
  festenao_jaspr:
    git:
      url: https://github.com/tekaly/festenao
      path: packages/festenao_jaspr
```

The package depends on `jaspr`, `markdown` and `path` only, on purpose: the
sites are standalone packages resolving `jaspr_builder` (analyzer 12). Never
add festenao_common, tkcms_common or anything pulling the Firebase admin
sdk. It has no `@client` component: an island needs `jaspr_builder` in the
package that declares it, so islands stay in the sites.

## Fonts

A site does not copy the font files in its `web/fonts/`: `jaspr build`
writes the `lib/` of every package under `packages/<package>/` (`jaspr
serve` serves it there too), so the pages use
`packages/festenao_jaspr/fonts/poppins/poppins-regular.woff2`, relative to
their `<base href>`. A site without one, its urls from the root, takes
them with `font.withPrefix('/')`.

```dart
Component document() => siteDocument(
  title: 'Example',
  preloadFonts: [sitePoppinsExtraBold.path, sitePoppinsRegular.path],
  fonts: sitePoppinsFonts,
  body: const App(),
);
```

`tekartik_jaspr_build` deletes the `packages/` folder of the build but the
files the site keeps: its `tool/site_tool.dart` passes
`JasprSite(packageAssets: const [festenaoJasprFontsFolder])`
(`package:festenao_jaspr/fonts.dart`). Hosting caches them a year, as
`/fonts/`.
