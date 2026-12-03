/// A markdown content with its `:::` blocks (carousel, split, buttons,
/// callout), its images (`media:<id>`) and its files (`file:<id>`, a PDF)
/// of the media library.
library;

export 'package:festenao_content_blocks/festenao_content_blocks.dart'
    show
        FestenaoContentImage,
        FestenaoContentLink,
        FestenaoContentFile,
        FestenaoContentFileResolver,
        festenaoMediaImageUrl,
        festenaoMediaFileUrl,
        festenaoFileLabel;

export 'src/content_widget.dart'
    show
        FestenaoContentWidget,
        FestenaoContentScope,
        FestenaoContentImageBuilder,
        FestenaoContentTexts,
        FestenaoContentCarousel;
