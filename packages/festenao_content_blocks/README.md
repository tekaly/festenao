# festenao_content_blocks

Blocks in a markdown content, pure Dart: a content stays one markdown string
where `:::` directives hold blocks (a carousel, an image beside the text,
buttons, a callout) between text parts.

```
Le début de l'article…

::: carousel {ratio=16/9 autoplay=6}
![La scène](media:<imageId>)
![Le public](media:<imageId>)
:::

La suite de l'article…
```

- `festenaoContentParts` splits a content into `FestenaoTextPart` and
  `FestenaoBlockPart` (a `:::` in fenced code, an unclosed block and an
  indented line stay text; no nesting); `festenaoContentWrite` writes them
  back.
- Typed views: `FestenaoCarouselBlock`, `FestenaoSplitBlock`,
  `FestenaoButtonsBlock`, `FestenaoCalloutBlock`.
- Media references: `media:<imageId>` images (`festenaoContentMediaImageIds`).
- `festenaoContentFlatMarkdown`: the blocks as plain markdown, for a reader
  that does not know them.

Rendered as widgets by `package:festenao_markdown/content.dart`.
