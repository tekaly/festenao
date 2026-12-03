import 'dart:async';

import 'package:festenao_content_blocks/festenao_content_blocks.dart';
import 'package:material_ui/material_ui.dart';

import 'markdown_widget_plus.dart';

/// Builds an image of a content: [image] its url (`media:<id>` for an
/// image of the media library, [FestenaoContentImage.mediaImageId]) and its
/// alternative text; [aspectRatio] the ratio of its box (a carousel), null
/// for its own; [fit] how it fills the box.
///
/// Returns null for the default: an http(s) image from the network, nothing
/// for an image of the media library (missing).
typedef FestenaoContentImageBuilder = Widget? Function(
  BuildContext context,
  FestenaoContentImage image,
  double? aspectRatio,
  BoxFit fit,
);

/// How the contents below show their images ([imageBuilder]), find their
/// files ([fileResolver]) and follow their links and buttons ([onTapLink]):
/// set once by the app, read by each [FestenaoContentWidget] without its
/// own.
class FestenaoContentScope extends InheritedWidget {
  /// The images of the contents, see [FestenaoContentImageBuilder].
  final FestenaoContentImageBuilder? imageBuilder;

  /// The files of the media library the contents link to (`file:<id>`, a
  /// PDF): their url and label; without it, or for a missing file, a link
  /// keeps its text only and a button is left out.
  final FestenaoContentFileResolver? fileResolver;

  /// Called on a link or a button of a content (its text, its url).
  final MarkdownTapLinkCallback? onTapLink;

  /// The style of the display headings (`## Title {.display}`) on top of
  /// their larger theme one: the display font of the festival
  /// (`fontFamily`).
  final TextStyle? displayTextStyle;

  /// The scope of the contents of [child].
  const FestenaoContentScope({
    super.key,
    this.imageBuilder,
    this.fileResolver,
    this.onTapLink,
    this.displayTextStyle,
    required super.child,
  });

  /// The closest scope, null when none.
  static FestenaoContentScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FestenaoContentScope>();

  @override
  bool updateShouldNotify(FestenaoContentScope oldWidget) =>
      imageBuilder != oldWidget.imageBuilder ||
      fileResolver != oldWidget.fileResolver ||
      onTapLink != oldWidget.onTapLink ||
      displayTextStyle != oldWidget.displayTextStyle;
}

/// The texts of the controls of a carousel, French or English by the
/// locale of the context ([of]).
class FestenaoContentTexts {
  /// The button to the previous image.
  final String previous;

  /// The button to the next image.
  final String next;

  /// The button stopping a carousel that moves by itself.
  final String pause;

  /// The button starting it again.
  final String play;

  /// The label of an image, `{index}` and `{count}` replaced
  /// ([slideLabel]).
  final String slide;

  /// Texts of the carousel.
  const FestenaoContentTexts({
    required this.previous,
    required this.next,
    required this.pause,
    required this.play,
    required this.slide,
  });

  /// In English.
  static const en = FestenaoContentTexts(
    previous: 'Previous image',
    next: 'Next image',
    pause: 'Pause',
    play: 'Play',
    slide: '{index} of {count}',
  );

  /// In French.
  static const fr = FestenaoContentTexts(
    previous: 'Image précédente',
    next: 'Image suivante',
    pause: 'Pause',
    play: 'Lecture',
    slide: '{index} sur {count}',
  );

  /// The texts in the language of [context] (French for `fr`, English
  /// otherwise).
  static FestenaoContentTexts of(BuildContext context) =>
      Localizations.maybeLocaleOf(context)?.languageCode == 'fr' ? fr : en;

  /// The label of the image [index] (from 1) of [count].
  String slideLabel(int index, int count) =>
      slide.replaceAll('{index}', '$index').replaceAll('{count}', '$count');
}

/// Shows the markdown [data] of a content with its `:::` blocks: its text
/// as [FestenaoMarkdownWidget], a carousel as a `PageView` (its arrows, its
/// dots, its autoplay with a pause button), an image beside a text (above
/// it on a narrow screen), buttons, a callout; a block not known shows its
/// body.
///
/// Its images come from [imageBuilder] (an image of the media library:
/// `media:<id>`), its links and buttons call [onTapLink]; both default to
/// those of the [FestenaoContentScope] above.
///
/// A content without a block is one [FestenaoMarkdownWidget].
class FestenaoContentWidget extends StatelessWidget {
  /// The markdown content.
  final String data;

  /// Sizes a content without a block to it (true by default), see
  /// [FestenaoMarkdownWidget.shrinkWrap]; one with blocks always is.
  final bool shrinkWrap;

  /// The text scaler, null for the theme's.
  final TextScaler? textScaler;

  /// Styles on top of the theme ones.
  final MarkdownStyleSheet? styleSheet;

  /// Called on a link or a button, the scope's when null.
  final MarkdownTapLinkCallback? onTapLink;

  /// Builds the images, the scope's when null.
  final FestenaoContentImageBuilder? imageBuilder;

  /// Finds the files (`file:<id>`), the scope's when null.
  final FestenaoContentFileResolver? fileResolver;

  /// The style of the display headings, the scope's when null.
  final TextStyle? displayTextStyle;

  /// A content.
  const FestenaoContentWidget({
    super.key,
    required this.data,
    this.shrinkWrap = true,
    this.textScaler,
    this.styleSheet,
    this.onTapLink,
    this.imageBuilder,
    this.fileResolver,
    this.displayTextStyle,
  });

  @override
  Widget build(BuildContext context) {
    var scope = FestenaoContentScope.maybeOf(context);
    var content = _FestenaoContent(
      imageBuilder: imageBuilder ?? scope?.imageBuilder,
      fileResolver: fileResolver ?? scope?.fileResolver,
      displayTextStyle: displayTextStyle ?? scope?.displayTextStyle,
      onTapLink: onTapLink ?? scope?.onTapLink,
      textScaler: textScaler,
      styleSheet: styleSheet,
    );
    var parts = festenaoContentParts(data);
    if (!parts.any((part) => part is FestenaoBlockPart)) {
      return content.markdown(context, data, shrinkWrap: shrinkWrap);
    }
    var children = <Widget>[];
    for (var part in parts) {
      var child = switch (part) {
        FestenaoTextPart(:var text) =>
          text.trim().isEmpty ? null : content.markdown(context, text),
        FestenaoBlockPart() => content.block(context, part),
      };
      if (child != null) {
        children.add(child);
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 16,
      children: children,
    );
  }
}

/// The builders of the parts of a content.
class _FestenaoContent {
  final FestenaoContentImageBuilder? imageBuilder;
  final FestenaoContentFileResolver? fileResolver;
  final TextStyle? displayTextStyle;
  final MarkdownTapLinkCallback? onTapLink;
  final TextScaler? textScaler;
  final MarkdownStyleSheet? styleSheet;

  _FestenaoContent({
    required this.imageBuilder,
    required this.fileResolver,
    required this.displayTextStyle,
    required this.onTapLink,
    required this.textScaler,
    required this.styleSheet,
  });

  /// [image] in a box of [aspectRatio], null when missing.
  Widget? image(
    BuildContext context,
    FestenaoContentImage image,
    double? aspectRatio,
    BoxFit fit,
  ) {
    var built = imageBuilder?.call(context, image, aspectRatio, fit);
    if (built != null) {
      return built;
    }
    var url = image.url.trim();
    if (image.mediaImageId != null ||
        !(url.startsWith('https://') || url.startsWith('http://'))) {
      return null;
    }
    Widget network = Image.network(
      url,
      fit: fit,
      semanticLabel: image.alt.isEmpty ? null : image.alt,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    if (aspectRatio != null) {
      network = AspectRatio(aspectRatio: aspectRatio, child: network);
    }
    return network;
  }

  /// The markdown [text]: its headings with attributes apart, a display
  /// one (`## Title {.display}`) larger, in the display style.
  Widget markdown(BuildContext context, String text, {bool shrinkWrap = true}) {
    var segments = festenaoTextSegments(text);
    if (segments.every((segment) => segment is FestenaoMarkdownSegment)) {
      return _markdown(context, text, shrinkWrap: shrinkWrap);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        for (var segment in segments)
          switch (segment) {
            FestenaoMarkdownSegment(:var text) =>
              text.trim().isEmpty ? null : _markdown(context, text),
            FestenaoHeadingSegment() => _heading(context, segment),
          },
      ].nonNulls.toList(),
    );
  }

  Widget _heading(BuildContext context, FestenaoHeadingSegment heading) {
    var markdown = heading.toMarkdown();
    if (!heading.isDisplay) {
      return _markdown(context, markdown);
    }
    var textTheme = Theme.of(context).textTheme;
    var style = switch (heading.level) {
      1 => textTheme.displaySmall,
      2 => textTheme.headlineLarge,
      _ => textTheme.headlineMedium,
    };
    style = (style ?? const TextStyle()).merge(displayTextStyle);
    return _markdown(
      context,
      markdown,
      headingStyle: style,
      key: ValueKey('content_display_heading_${heading.id ?? heading.text}'),
    );
  }

  Widget _markdown(
    BuildContext context,
    String text, {
    bool shrinkWrap = true,
    TextStyle? headingStyle,
    Key? key,
  }) {
    var sheet = styleSheet;
    if (headingStyle != null) {
      var headings = MarkdownStyleSheet(
        h1: headingStyle,
        h2: headingStyle,
        h3: headingStyle,
        h4: headingStyle,
        h5: headingStyle,
        h6: headingStyle,
      );
      sheet = sheet?.merge(headings) ?? headings;
    }
    return FestenaoMarkdownWidget(
      key: key,
      // Its links to files: their url and label, or their text only.
      data: festenaoContentResolveFileLinks(text, fileResolver),
      shrinkWrap: shrinkWrap,
      textScaler: textScaler,
      styleSheet: sheet,
      onTapLink: onTapLink,
      imageBuilder: (uri, title, alt) =>
          image(
            context,
            FestenaoContentImage(
              url: uri.toString(),
              alt: alt ?? '',
              title: title,
            ),
            null,
            BoxFit.contain,
          ) ??
          const SizedBox.shrink(),
    );
  }

  Widget? block(BuildContext context, FestenaoBlockPart part) =>
      switch (part.name) {
        festenaoBlockCarousel => _carousel(context, part),
        festenaoBlockSplit => _split(context, part),
        festenaoBlockButtons => _buttons(context, part),
        festenaoBlockCallout => _callout(context, part),
        _ => part.body.trim().isEmpty ? null : markdown(context, part.body),
      };

  Widget? _carousel(BuildContext context, FestenaoBlockPart part) {
    var block = FestenaoCarouselBlock.of(part);
    var slides = <(FestenaoContentImage, Widget)>[
      for (var contentImage in block.images)
        if (image(
              context,
              contentImage,
              block.ratio,
              block.fit == 'contain' ? BoxFit.contain : BoxFit.cover,
            )
            case var widget?)
          (contentImage, widget),
    ];
    if (slides.isEmpty) {
      return null;
    }
    return FestenaoContentCarousel(
      ratio: block.ratio,
      autoplay: block.autoplay,
      slides: [for (var (_, widget) in slides) widget],
      captions: [for (var (contentImage, _) in slides) contentImage.alt],
    );
  }

  Widget _split(BuildContext context, FestenaoBlockPart part) {
    var block = FestenaoSplitBlock.of(part);
    var text = markdown(context, block.body);
    var splitImage = switch (block.image) {
      var contentImage? => image(context, contentImage, null, BoxFit.cover),
      null => null,
    };
    if (splitImage == null) {
      return text;
    }
    var picture = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: splitImage,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 560) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [picture, text],
          );
        }
        var (imageFlex, textFlex) = switch (block.width) {
          '1/2' => (1, 1),
          '2/5' => (2, 3),
          _ => (1, 2),
        };
        var children = [
          Expanded(flex: imageFlex, child: picture),
          const SizedBox(width: 16),
          Expanded(flex: textFlex, child: text),
        ];
        return Row(
          crossAxisAlignment: block.align == 'center'
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: block.side == 'right'
              ? children.reversed.toList()
              : children,
        );
      },
    );
  }

  Widget? _buttons(BuildContext context, FestenaoBlockPart part) {
    var block = FestenaoButtonsBlock.of(part);
    // A file of the media library: its url, its type and size after its
    // label; missing, its button is left out.
    var links = <FestenaoContentLink>[];
    for (var link in block.links) {
      if (festenaoMediaFileIdOf(link.url) case var fileId?) {
        if (fileResolver?.call(fileId) case var file?) {
          var fileLabel = file.label;
          links.add(
            FestenaoContentLink(
              label: (fileLabel == null || fileLabel.isEmpty)
                  ? link.label
                  : '${link.label} ($fileLabel)',
              url: file.url,
              primary: link.primary,
            ),
          );
        }
      } else {
        links.add(link);
      }
    }
    if (links.isEmpty) {
      return null;
    }
    // None marked primary: the first one is.
    var anyPrimary = links.any((link) => link.primary);
    return Wrap(
      alignment: switch (block.align) {
        'center' => WrapAlignment.center,
        'end' => WrapAlignment.end,
        _ => WrapAlignment.start,
      },
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var (index, link) in links.indexed)
          if (anyPrimary ? link.primary : index == 0)
            FilledButton(
              onPressed: () => onTapLink?.call(link.label, link.url, ''),
              child: Text(link.label),
            )
          else
            OutlinedButton(
              onPressed: () => onTapLink?.call(link.label, link.url, ''),
              child: Text(link.label),
            ),
      ],
    );
  }

  Widget? _callout(BuildContext context, FestenaoBlockPart part) {
    var block = FestenaoCalloutBlock.of(part);
    var title = [?block.icon, ?block.title].join(' ').trim();
    var body = block.body.trim().isEmpty ? null : markdown(context, block.body);
    if (title.isEmpty && body == null) {
      return null;
    }
    var theme = Theme.of(context);
    var colors = theme.colorScheme;
    var (background, foreground) = switch (block.kind) {
      'tip' => (colors.primaryContainer, colors.onPrimaryContainer),
      'warning' => (colors.errorContainer, colors.onErrorContainer),
      _ => (colors.surfaceContainerHighest, colors.onSurface),
    };
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              if (title.isNotEmpty)
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ?body,
            ],
          ),
        ),
      ),
    );
  }
}

/// A carousel of a content: its [slides] one at a time in a box of
/// [ratio], swiped or moved by the arrows and the dots, its caption under
/// it; when [autoplay] is set (seconds), moving by itself with a pause
/// button, unless the device asks for less motion; it stops once the
/// reader moves it.
class FestenaoContentCarousel extends StatefulWidget {
  /// The ratio of the slides (width / height).
  final double ratio;

  /// The seconds between two slides when it moves by itself, null when not.
  final int? autoplay;

  /// The images.
  final List<Widget> slides;

  /// The caption of each slide (empty for none).
  final List<String> captions;

  /// A carousel.
  const FestenaoContentCarousel({
    super.key,
    required this.ratio,
    required this.slides,
    required this.captions,
    this.autoplay,
  });

  @override
  State<FestenaoContentCarousel> createState() =>
      _FestenaoContentCarouselState();
}

class _FestenaoContentCarouselState extends State<FestenaoContentCarousel> {
  final _controller = PageController();
  var _page = 0;
  Timer? _timer;
  var _started = false;

  int get _count => widget.slides.length;

  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      if (widget.autoplay != null && _count > 1 && !_reduceMotion) {
        _play();
      }
    }
  }

  void _play() {
    _timer?.cancel();
    _timer = Timer.periodic(Duration(seconds: widget.autoplay!), (_) {
      _go(_page + 1);
    });
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  void _go(int page) {
    if (!_controller.hasClients) {
      return;
    }
    var target = (page + _count) % _count;
    if (_reduceMotion) {
      _controller.jumpToPage(target);
    } else {
      unawaited(
        _controller.animateToPage(
          target,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeInOut,
        ),
      );
    }
  }

  /// A move by the reader: the autoplay stops.
  void _goByReader(int page) {
    setState(_stop);
    _go(page);
  }

  @override
  void dispose() {
    _stop();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var texts = FestenaoContentTexts.of(context);
    var theme = Theme.of(context);
    var colors = theme.colorScheme;
    var count = _count;
    var caption = _page < widget.captions.length ? widget.captions[_page] : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: widget.ratio,
            child: PageView.builder(
              controller: _controller,
              itemCount: count,
              onPageChanged: (page) => setState(() => _page = page),
              itemBuilder: (context, index) => Semantics(
                label: texts.slideLabel(index + 1, count),
                child: widget.slides[index],
              ),
            ),
          ),
        ),
        if (caption.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              caption,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        if (count > 1)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                key: const ValueKey('fb_carousel_previous'),
                tooltip: texts.previous,
                icon: const Icon(Icons.chevron_left),
                onPressed: () => _goByReader(_page - 1),
              ),
              for (var index = 0; index < count; index++)
                Semantics(
                  button: true,
                  selected: index == _page,
                  label: texts.slideLabel(index + 1, count),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _goByReader(index),
                    child: SizedBox(
                      width: 20,
                      height: 32,
                      child: Center(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: index == _page
                                ? colors.primary
                                : colors.outlineVariant,
                          ),
                          child: const SizedBox(width: 8, height: 8),
                        ),
                      ),
                    ),
                  ),
                ),
              IconButton(
                key: const ValueKey('fb_carousel_next'),
                tooltip: texts.next,
                icon: const Icon(Icons.chevron_right),
                onPressed: () => _goByReader(_page + 1),
              ),
              if (widget.autoplay != null)
                IconButton(
                  key: const ValueKey('fb_carousel_play'),
                  tooltip: _timer == null ? texts.play : texts.pause,
                  icon: Icon(_timer == null ? Icons.play_arrow : Icons.pause),
                  onPressed: () => setState(_timer == null ? _play : _stop),
                ),
            ],
          ),
      ],
    );
  }
}
