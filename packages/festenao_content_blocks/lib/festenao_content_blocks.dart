/// Blocks inside a markdown content and the media references of a content:
/// a content is split into text parts and `:::` blocks
/// ([festenaoContentParts]), written back ([festenaoContentWrite]),
/// flattened to plain markdown ([festenaoContentFlatMarkdown]), edited as
/// items ([festenaoContentItems], [festenaoContentWriteItems]); the known
/// blocks read as typed views ([FestenaoCarouselBlock], [FestenaoSplitBlock],
/// [FestenaoButtonsBlock], [FestenaoCalloutBlock]).
///
/// Pure Dart: the site (html) and the app (widgets) render the parts their
/// own way, the text parts with their markdown renderer.
library;

export 'src/content_blocks.dart';
export 'src/content_files.dart';
export 'src/content_items.dart';
export 'src/content_media.dart';
export 'src/content_parts.dart';
