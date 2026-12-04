import 'package:festenao_admin_base_app/screen/admin_app_scaffold.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the path bar fits an app bar of a themed height', (
    tester,
  ) async {
    var showPathBar = festenaoAdminAppShowPathBar;
    festenaoAdminAppShowPathBar = true;
    addTearDown(() => festenaoAdminAppShowPathBar = showPathBar);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(appBarTheme: const AppBarTheme(toolbarHeight: 64)),
        // The bar shows the name of the last page of its navigator.
        home: Navigator(
          pages: [
            MaterialPage<void>(
              name: 'projects_access',
              child: FestenaoAdminAppScaffold(
                appBar: AppBar(title: const Text('Projects')),
                body: const Text('body'),
              ),
            ),
          ],
          onDidRemovePage: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    // No overflow (it was 8 pixels: 64 laid out in the 56 of its size).
    expect(tester.takeException(), isNull);
    expect(
      tester.widget<DebugAppBar>(find.byType(DebugAppBar)).preferredSize.height,
      64 + 32,
    );
    expect(tester.getSize(find.byType(AppBar)).height, 64);
    expect(find.text('projects_access'), findsOneWidget);
  });
}
