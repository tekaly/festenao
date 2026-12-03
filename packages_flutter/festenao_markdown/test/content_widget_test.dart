import 'package:festenao_markdown/content.dart';
import 'package:festenao_markdown/markdown.dart' show FestenaoMarkdownWidget;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// An image of the media library as a box with its id as text.
Widget? _image(
  BuildContext context,
  FestenaoContentImage image,
  double? aspectRatio,
  BoxFit fit,
) {
  var id = image.mediaImageId;
  if (id == null || id == 'missing') {
    return null;
  }
  return SizedBox(
    key: ValueKey('image_$id'),
    height: aspectRatio == null ? 100 : null,
    child: Text('image $id'),
  );
}

Widget _app(Widget child, {bool disableAnimations = false}) => MaterialApp(
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(disableAnimations: disableAnimations),
      child: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  ),
);

const _carousel =
    'Avant.\n\n'
    '::: carousel {autoplay=3}\n'
    '![La scène](media:a)\n'
    '![](media:missing)\n'
    '![Le public](media:b)\n'
    ':::\n\n'
    'Après.\n';

void main() {
  testWidgets('a content without a block: one markdown widget', (tester) async {
    await tester.pumpWidget(
      _app(const FestenaoContentWidget(data: '# Hello\n\nWorld')),
    );
    expect(find.byType(FestenaoMarkdownWidget), findsOneWidget);
    expect(find.text('Hello'), findsOneWidget);
    expect(find.text('World'), findsOneWidget);
  });

  testWidgets('carousel: its arrows, its caption, the missing image left out', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const FestenaoContentWidget(data: _carousel, imageBuilder: _image),
        disableAnimations: true,
      ),
    );
    expect(find.text('Avant.'), findsOneWidget);
    expect(find.text('Après.'), findsOneWidget);
    expect(find.byType(PageView), findsOneWidget);
    expect(find.text('image a'), findsOneWidget);
    expect(find.text('La scène'), findsOneWidget);
    // Less motion: it does not move by itself, its button says play.
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('image a'), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('fb_carousel_next')));
    await tester.pumpAndSettle();
    expect(find.text('image b'), findsOneWidget);
    expect(find.text('Le public'), findsOneWidget);
    // Two images only: next goes back to the first.
    await tester.tap(find.byKey(const ValueKey('fb_carousel_next')));
    await tester.pumpAndSettle();
    expect(find.text('image a'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('fb_carousel_previous')));
    await tester.pumpAndSettle();
    expect(find.text('image b'), findsOneWidget);
  });

  testWidgets('carousel: it moves by itself until paused', (tester) async {
    await tester.pumpWidget(
      _app(const FestenaoContentWidget(data: _carousel, imageBuilder: _image)),
    );
    expect(find.text('image a'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('image b'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('fb_carousel_play')));
    await tester.pump();
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect(find.text('image b'), findsOneWidget);
  });

  testWidgets('split: beside on a wide screen, above on a narrow one', (
    tester,
  ) async {
    const data =
        '::: split {image=media:a side=right}\n'
        '## Nos activités\n'
        ':::\n';
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(const FestenaoContentWidget(data: data, imageBuilder: _image)),
    );
    var image = tester.getTopLeft(find.text('image a'));
    var title = tester.getTopLeft(find.text('Nos activités'));
    // On the right, on the same line.
    expect(image.dx, greaterThan(title.dx));
    expect(image.dy, title.dy);

    tester.view.physicalSize = const Size(400, 800);
    await tester.pumpAndSettle();
    image = tester.getTopLeft(find.text('image a'));
    title = tester.getTopLeft(find.text('Nos activités'));
    expect(image.dy, lessThan(title.dy));

    // Its image missing: the text alone.
    await tester.pumpWidget(
      _app(
        const FestenaoContentWidget(
          data: '::: split {image=media:missing}\nDu sport.\n:::\n',
          imageBuilder: _image,
        ),
      ),
    );
    expect(find.text('Du sport.'), findsOneWidget);
    expect(find.byType(Row), findsNothing);
  });

  testWidgets('buttons and the scope: the links tapped', (tester) async {
    var tapped = <String?>[];
    await tester.pumpWidget(
      _app(
        FestenaoContentScope(
          onTapLink: (text, href, title) => tapped.add(href),
          child: const FestenaoContentWidget(
            data:
                '::: buttons {align=center}\n'
                '[Le programme](https://example.org/programme)\n'
                '[Écrire](mailto:a@example.org){primary}\n'
                ':::\n',
          ),
        ),
      ),
    );
    expect(find.widgetWithText(OutlinedButton, 'Le programme'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Écrire'), findsOneWidget);
    await tester.tap(find.text('Écrire'));
    await tester.tap(find.text('Le programme'));
    expect(tapped, ['mailto:a@example.org', 'https://example.org/programme']);
  });

  testWidgets('callout, an unknown block, an image in the text', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const FestenaoContentScope(
          imageBuilder: _image,
          child: FestenaoContentWidget(
            data:
                '::: callout {kind=tip title="Bon à savoir" icon=💡}\n'
                'Entrée libre.\n'
                ':::\n\n'
                '::: gallery\n**Gras**\n:::\n\n'
                'Le plan : ![plan](media:c) ![x](media:missing)\n',
          ),
        ),
      ),
    );
    expect(find.text('💡 Bon à savoir'), findsOneWidget);
    expect(find.text('Entrée libre.'), findsOneWidget);
    expect(find.text('Gras'), findsOneWidget);
    expect(find.text('image c'), findsOneWidget);
  });

  testWidgets('files: resolved links and buttons, missing ones', (
    tester,
  ) async {
    var tapped = <String?>[];
    await tester.pumpWidget(
      _app(
        FestenaoContentScope(
          onTapLink: (text, href, title) => tapped.add(href),
          fileResolver: (fileId) => fileId == 'f1'
              ? const FestenaoContentFile(
                  url: 'https://example.org/plaquette.pdf',
                  label: 'PDF, 1,2 Mo',
                )
              : null,
          child: const FestenaoContentWidget(
            data:
                'La [plaquette](file:f1) et [rien](file:missing).\n\n'
                '::: buttons\n'
                '[Télécharger](file:f1){primary}\n'
                '[Absent](file:missing)\n'
                ':::\n',
          ),
        ),
      ),
    );
    expect(
      find.widgetWithText(FilledButton, 'Télécharger (PDF, 1,2 Mo)'),
      findsOneWidget,
    );
    expect(find.text('Absent'), findsNothing);
    expect(
      find.textContaining(
        'La plaquette (PDF, 1,2 Mo) et rien.',
        findRichText: true,
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Télécharger (PDF, 1,2 Mo)'));
    expect(tapped, ['https://example.org/plaquette.pdf']);
  });

  testWidgets('display headings: the display style, larger', (tester) async {
    await tester.pumpWidget(
      _app(
        const FestenaoContentScope(
          displayTextStyle: TextStyle(fontFamily: 'Dancing Script'),
          child: FestenaoContentWidget(
            data:
                'Avant.\n\n'
                '## Nos activités {.display #activites}\n\n'
                '## Un titre {#simple}\n\n'
                'Après.\n',
          ),
        ),
      ),
    );
    TextStyle? styleOf(String text) {
      var richText = tester.widget<RichText>(
        find.byWidgetPredicate(
          (widget) => widget is RichText && widget.text.toPlainText() == text,
        ),
      );
      // The styles merged down to the span of the text.
      TextStyle? merged(InlineSpan span, TextStyle? style) {
        var own = style?.merge(span.style) ?? span.style;
        if (span is TextSpan) {
          if (span.text != null && span.text!.isNotEmpty) {
            return own;
          }
          for (var child in span.children ?? const <InlineSpan>[]) {
            if (merged(child, own) case var found?) {
              return found;
            }
          }
        }
        return null;
      }

      return merged(richText.text, null);
    }

    expect(
      find.byKey(const ValueKey('content_display_heading_activites')),
      findsOneWidget,
    );
    expect(find.text('Avant.'), findsOneWidget);
    expect(find.text('Après.'), findsOneWidget);
    var display = styleOf('Nos activités')!;
    var plain = styleOf('Un titre')!;
    expect(display.fontFamily, 'Dancing Script');
    expect(plain.fontFamily, isNot('Dancing Script'));
    expect(display.fontSize!, greaterThan(plain.fontSize!));
  });
}
