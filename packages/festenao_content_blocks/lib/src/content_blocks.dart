import 'content_media.dart';
import 'content_parts.dart';

/// A carousel: its images, one at a time ([FestenaoCarouselBlock]).
const festenaoBlockCarousel = 'carousel';

/// An image beside a text ([FestenaoSplitBlock]).
const festenaoBlockSplit = 'split';

/// A row of buttons ([FestenaoButtonsBlock]).
const festenaoBlockButtons = 'buttons';

/// A highlighted box: a note, a tip, a warning ([FestenaoCalloutBlock]).
const festenaoBlockCallout = 'callout';

/// The blocks the renderers know; another one renders its body as plain
/// markdown.
const festenaoBlockNames = [
  festenaoBlockCarousel,
  festenaoBlockSplit,
  festenaoBlockButtons,
  festenaoBlockCallout,
];

/// True when [block] is one of [festenaoBlockNames].
bool festenaoBlockIsKnown(FestenaoBlockPart block) =>
    festenaoBlockNames.contains(block.name);

/// The ratio written `16/9`, `4:3` or `1.5`, null when not valid.
double? _ratioOf(String? value) {
  if (value == null) {
    return null;
  }
  var parts = value.split(RegExp(r'[/:]'));
  double? ratio;
  if (parts.length == 2) {
    var width = double.tryParse(parts[0].trim());
    var height = double.tryParse(parts[1].trim());
    if (width != null && height != null && height > 0) {
      ratio = width / height;
    }
  } else if (parts.length == 1) {
    ratio = double.tryParse(value.trim());
  }
  return ratio != null && ratio >= 0.2 && ratio <= 5 ? ratio : null;
}

String _oneOf(String? value, List<String> values) =>
    values.contains(value) ? value! : values.first;

/// A carousel block: `::: carousel {ratio=16/9 fit=cover autoplay=5}`, its
/// body the images (`![caption](media:<id>)`), one a line.
class FestenaoCarouselBlock {
  /// The images, in order.
  final List<FestenaoContentImage> images;

  /// The aspect ratio of the slides (width / height), [defaultRatio] when
  /// not written.
  final double ratio;

  /// How an image fills its slide: `cover` (cropped, the default) or
  /// `contain` (whole).
  final String fit;

  /// The seconds between two slides when it moves by itself, null when it
  /// does not (the default).
  final int? autoplay;

  /// The ratio of the slides when not written.
  static const defaultRatio = 16 / 9;

  /// The fits.
  static const fits = ['cover', 'contain'];

  /// A carousel.
  const FestenaoCarouselBlock({
    required this.images,
    this.ratio = defaultRatio,
    this.fit = 'cover',
    this.autoplay,
  });

  /// The carousel of [block].
  factory FestenaoCarouselBlock.of(FestenaoBlockPart block) {
    var autoplay = int.tryParse(block.attribute('autoplay') ?? '');
    return FestenaoCarouselBlock(
      images: festenaoContentImagesOf(block.body),
      ratio: _ratioOf(block.attribute('ratio')) ?? defaultRatio,
      fit: _oneOf(block.attribute('fit'), fits),
      autoplay: autoplay != null && autoplay >= 2 && autoplay <= 60
          ? autoplay
          : null,
    );
  }
}

/// An image beside a text, its body the text:
/// `::: split {image=media:<id> side=right width=1/3 align=center}`. On a narrow screen the
/// image is above the text.
class FestenaoSplitBlock {
  /// The image (its `alt` attribute the alternative text), null when none.
  final FestenaoContentImage? image;

  /// The side of the image: `left` (the default) or `right`.
  final String side;

  /// The width of the image: `1/3` (the default), `1/2` or `2/5`.
  final String width;

  /// The vertical alignment: `top` (the default) or `center`.
  final String align;

  /// The text, markdown.
  final String body;

  /// The sides.
  static const sides = ['left', 'right'];

  /// The widths.
  static const widths = ['1/3', '1/2', '2/5'];

  /// The alignments.
  static const aligns = ['top', 'center'];

  /// A split.
  const FestenaoSplitBlock({
    this.image,
    this.side = 'left',
    this.width = '1/3',
    this.align = 'top',
    this.body = '',
  });

  /// The width of the image as a fraction of the block.
  double get widthFraction => switch (width) {
    '1/2' => 0.5,
    '2/5' => 0.4,
    _ => 1 / 3,
  };

  /// The split of [block].
  factory FestenaoSplitBlock.of(FestenaoBlockPart block) {
    var url = block.attribute('image');
    return FestenaoSplitBlock(
      image: url == null || url.isEmpty
          ? null
          : FestenaoContentImage(url: url, alt: block.attribute('alt') ?? ''),
      side: _oneOf(block.attribute('side'), sides),
      width: _oneOf(block.attribute('width'), widths),
      align: _oneOf(block.attribute('align'), aligns),
      body: block.body,
    );
  }
}

/// A row of buttons: `::: buttons {align=center}`, its body the links
/// (`[Télécharger la plaquette](https://...){primary}`), one a line.
class FestenaoButtonsBlock {
  /// The links, in order.
  final List<FestenaoContentLink> links;

  /// The alignment of the row: `start` (the default), `center` or `end`.
  final String align;

  /// The alignments.
  static const aligns = ['start', 'center', 'end'];

  /// A row of buttons.
  const FestenaoButtonsBlock({required this.links, this.align = 'start'});

  /// The buttons of [block].
  factory FestenaoButtonsBlock.of(FestenaoBlockPart block) =>
      FestenaoButtonsBlock(
        links: festenaoContentLinksOf(block.body),
        align: _oneOf(block.attribute('align'), aligns),
      );
}

/// A highlighted box: `::: callout {kind=tip title="Bon à savoir"
/// icon=💡}`, its body the text.
class FestenaoCalloutBlock {
  /// `note` (the default), `tip` or `warning`.
  final String kind;

  /// Its title, null when none.
  final String? title;

  /// An emoji before the title, null when none.
  final String? icon;

  /// The text, markdown.
  final String body;

  /// The kinds.
  static const kinds = ['note', 'tip', 'warning'];

  /// A callout.
  const FestenaoCalloutBlock({
    this.kind = 'note',
    this.title,
    this.icon,
    this.body = '',
  });

  /// The callout of [block].
  factory FestenaoCalloutBlock.of(FestenaoBlockPart block) {
    String? text(String key) {
      var value = block.attribute(key)?.trim();
      return value == null || value.isEmpty || value == 'true' ? null : value;
    }

    return FestenaoCalloutBlock(
      kind: _oneOf(block.attribute('kind'), kinds),
      title: text('title'),
      icon: text('icon'),
      body: block.body,
    );
  }
}
