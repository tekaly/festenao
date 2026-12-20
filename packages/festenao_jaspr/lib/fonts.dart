/// The fonts of the sites, served from this package
/// (`packages/festenao_jaspr/fonts/`).
///
/// No jaspr import: also for the site tools, which keep
/// [festenaoJasprFontsFolder] in the build (tekartik_jaspr_build
/// `JasprSite(packageAssets:)`).
library;

export 'src/site_font.dart'
    show
        SiteFont,
        festenaoJasprFontsFolder,
        siteFontFaceCss,
        sitePoppinsBold,
        sitePoppinsExtraBold,
        sitePoppinsFamily,
        sitePoppinsFonts,
        sitePoppinsRegular,
        sitePoppinsSemiBold;
