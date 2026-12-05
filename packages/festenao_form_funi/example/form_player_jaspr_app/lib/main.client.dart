import 'package:festenao_form/festenao_form.dart';
import 'package:festenao_form_funi/demo.dart';
import 'package:festenao_form_funi/festenao_form_funi.dart';
import 'package:funi_ui/funi_ui_material.dart';
import 'package:funi_ui_jaspr/funi_ui_jaspr.dart';

void main() {
  initFormBuilders();
  var parameters = Uri.base.queryParameters;
  var layout = parameters['layout'];
  funiUiJaspr.runApp(
    FormPlayerDemoApp(
      // `?start=0` opens on the questions.
      skipStart: parameters['start'] == '0',
      controller: FormPlayerController(
        form: formPlayerDemoForm(layout: layout),
      ),
    ),
  );
}

/// The demo form in its player, on a page.
class FormPlayerDemoApp extends StatelessWidget {
  /// The answers of the page.
  final FormPlayerController controller;

  /// Whether the page opens on the questions, without the start screen.
  final bool skipStart;

  /// The page of the form of [controller].
  const FormPlayerDemoApp({
    super.key,
    required this.controller,
    this.skipStart = false,
  });

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: controller.form.name.v ?? '',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2E7D5B)),
    ),
    home: Scaffold(
      body: SingleChildScrollView(
        // The column of the form: the width of the page, 560 at most.
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 560),
            padding: const EdgeInsets.all(20),
            child: FormPlayerView(
              controller: controller,
              skipStart: skipStart,
              // No server in the demo: a short wait, then the thank you.
              onSend: (answers) =>
                  Future<void>.delayed(const Duration(milliseconds: 300)),
            ),
          ),
        ),
      ),
    ),
  );
}
