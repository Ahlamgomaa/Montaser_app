import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:montaser_app/app/montaser_app.dart';
import 'package:montaser_app/app/router.dart';
import 'package:montaser_app/data/api/api_client.dart';
import 'package:montaser_app/data/api/token_store.dart';
import 'package:montaser_app/data/repositories/repositories.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the App Store build shows and the Android one does not.
void main() {
  setUpAll(() => initializeDateFormatting('ar'));

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> open(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    TokenStore.instance.resetForTesting();
    Repositories.useForTesting(
      ApiClient(
        over: MockClient(
          (request) async => http.Response(
            request.url.path.endsWith('/home')
                ? '{"success":true,"data":{}}'
                : '{"success":true,"data":[]}',
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      ),
    );

    await tester.pumpWidget(const MontaserApp());
    await tester.pump(const Duration(milliseconds: 1700));
    await settle(tester);
    AppRouter.router.go('/');
    await settle(tester);
  }

  final both = TargetPlatformVariant({
    TargetPlatform.iOS,
    TargetPlatform.android,
  });

  testWidgets('the bell is on Android only', (tester) async {
    await open(tester);

    /* The header is there, so a missing bell means a hidden one. */
    expect(find.byIcon(Icons.login_rounded), findsOneWidget);
    expect(
      find.byIcon(Icons.notifications_none_rounded),
      debugDefaultTargetPlatformOverride == TargetPlatform.iOS
          ? findsNothing
          : findsOneWidget,
    );
  }, variant: both);

  testWidgets('sign-up links to the policies on iPhone', (tester) async {
    await open(tester);
    AppRouter.router.push('/register');
    await settle(tester);

    await tester.drag(find.byType(ListView).last, const Offset(0, -900));
    await settle(tester);

    final expected = debugDefaultTargetPlatformOverride == TargetPlatform.iOS
        ? findsOneWidget
        : findsNothing;

    expect(find.widgetWithText(TextButton, 'سياسة الخصوصية'), expected);
    expect(find.widgetWithText(TextButton, 'الشروط والأحكام'), expected);
  }, variant: both);
}
