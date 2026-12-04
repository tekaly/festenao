import 'package:festenao_admin_base_app/auth/auth.dart';
import 'package:festenao_admin_base_app/auth/verified_email_required.dart';
import 'package:festenao_admin_base_app/l10n/app_intl.dart';
import 'package:festenao_common/festenao_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tekartik_firebase_ui_auth/ui_auth.dart';

/// The verification screen only: the rest is not reached.
class _UiAuthService implements FirebaseUiAuthService {
  @override
  Widget emailVerificationScreen({FirebaseAuth? firebaseAuth}) =>
      const Scaffold(body: Text('verification screen'));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ApiException _error(String code, String message) =>
    (ApiError()
          ..code.v = code
          ..message.v = message)
        .exception();

void main() {
  late bool handled;

  Widget app(Object error) => MaterialApp(
    localizationsDelegates: festenaoAdminAppAllLocalizationsDelegates,
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () async {
            handled = await festenaoHandleVerifiedEmailRequiredError(
              context,
              error,
            );
          },
          child: const Text('act'),
        ),
      ),
    ),
  );

  tearDown(() {
    globalAuthFlutterUiServiceOrNull = null;
  });

  testWidgets('another error: not handled', (tester) async {
    await tester.pumpWidget(app(_error('failed-precondition', 'Other')));
    await tester.tap(find.text('act'));
    await tester.pumpAndSettle();
    expect(handled, isFalse);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('a verified email required: told, verified on demand', (
    tester,
  ) async {
    globalAuthFlutterUiService = _UiAuthService();
    await tester.pumpWidget(
      app(_error('failed-precondition', festenaoVerifiedEmailRequiredMessage)),
    );
    await tester.tap(find.text('act'));
    await tester.pumpAndSettle();
    expect(find.text('Verify your email'), findsOneWidget);
    await tester.tap(find.text('Verify my email'));
    await tester.pumpAndSettle();
    expect(find.text('verification screen'), findsOneWidget);
    expect(handled, isTrue);
  });

  testWidgets('no sign in screens: told only', (tester) async {
    await tester.pumpWidget(
      app(_error('failed-precondition', festenaoVerifiedEmailRequiredMessage)),
    );
    await tester.tap(find.text('act'));
    await tester.pumpAndSettle();
    expect(find.text('Verify my email'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(handled, isTrue);
  });
}
