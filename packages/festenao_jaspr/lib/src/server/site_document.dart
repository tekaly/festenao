import 'dart:io';

import 'package:jaspr/dom.dart';
import 'package:jaspr/server.dart';
import 'package:markdown/markdown.dart' show markdownToHtml;

import '../site_font.dart';
import '../site_head.dart';

/// The html of the markdown file at [path], relative to the site package
/// (the current directory of `jaspr build`, `jaspr serve` and the tests).
String markdownFileHtml(String path) =>
    markdownToHtml(File(path).readAsStringSync());

/// The markdown file at [path] rendered in a `div` of [classes] (legal
/// pages from `content/legal/<name>.<lang>.md`).
class MarkdownFile extends StatelessComponent {
  /// The file, relative to the site package.
  final String path;

  /// The css classes of the `div`.
  final String? classes;

  /// A markdown file.
  const MarkdownFile(this.path, {super.key, this.classes});

  @override
  Component build(BuildContext context) =>
      div(classes: classes, [RawText(markdownFileHtml(path))]);
}

/// The document of every page of a static site: theme color, color scheme,
/// [head] (icons...), preloaded fonts, the `@font-face` rules of [fonts]
/// then the stylesheet at [cssPath], inlined in one `style` (the first
/// paint needs no second request), then [body] (the router).
///
/// [preloadFonts]: the urls of the font files the first paint needs
/// (`sitePoppinsRegular.path`), fetched before the css asks for them.
///
/// [fonts]: the font files the stylesheet uses (`sitePoppinsFonts`), served
/// from their package: the site keeps their folder in its build
/// ([festenaoJasprFontsFolder], tekartik_jaspr_build
/// `JasprSite(packageAssets:)`).
///
/// [cssAfterHead]: the stylesheet goes after the tags of the page instead,
/// written by its [SiteHead] (title, description, share tags first): a
/// crawler that reads only the start of a page (WhatsApp's link preview)
/// finds them before the css. Every page must then have a [SiteHead].
Component siteDocument({
  required String title,
  required Component body,
  String? themeColor,
  String? colorScheme,
  List<String> preloadFonts = const [],
  String? cssPath = 'styles/site.css',
  List<Component> head = const [],
  bool cssAfterHead = false,
  List<SiteFont> fonts = const [],
}) {
  var css = [
    if (fonts.isNotEmpty) siteFontFaceCss(fonts),
    if (cssPath != null) File(cssPath).readAsStringSync(),
  ].join();
  var hasCss = cssPath != null || fonts.isNotEmpty;
  return Document(
    title: title,
    head: [
      if (themeColor != null) meta(name: 'theme-color', content: themeColor),
      if (colorScheme != null) meta(name: 'color-scheme', content: colorScheme),
      ...head,
      for (var font in preloadFonts)
        link(
          rel: 'preload',
          href: font,
          as: 'font',
          type: 'font/woff2',
          attributes: const {'crossorigin': ''},
        ),
      if (hasCss && !cssAfterHead)
        Component.element(tag: 'style', children: [RawText(css)]),
    ],
    body: hasCss && cssAfterHead ? SiteInlineCss(css: css, child: body) : body,
  );
}
