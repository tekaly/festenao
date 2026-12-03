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
}
