/// A markdown content with its `:::` blocks (carousel, split, buttons,
/// callout) and its images of the media library (`media:<id>`).
library;

export 'package:festenao_content_blocks/festenao_content_blocks.dart'
    show FestenaoContentImage, FestenaoContentLink, festenaoMediaImageUrl;

export 'src/content_widget.dart'
    show
        FestenaoContentWidget,
        FestenaoContentScope,
        FestenaoContentImageBuilder,
        FestenaoContentTexts,
        FestenaoContentCarousel;
