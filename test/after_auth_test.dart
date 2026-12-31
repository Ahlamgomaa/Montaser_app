import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:montaser_app/app/app_scope.dart';
import 'package:montaser_app/app/montaser_app.dart';
import 'package:montaser_app/app/router.dart';
import 'package:montaser_app/core/widgets/governorate_picker.dart';
import 'package:montaser_app/data/api/api_client.dart';
import 'package:montaser_app/data/api/token_store.dart';
import 'package:montaser_app/data/repositories/repositories.dart';
import 'package:montaser_app/features/auth/register_page.dart';
import 'package:montaser_app/features/auth/sign_in_page.dart';
import 'package:montaser_app/features/home/home_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where somebody lands once the shop has let them in.
void main() {
  setUpAll(() => initializeDateFormatting('ar'));

  MockClient shop() => MockClient((request) async {
    final path = request.url.path;
    final shopper = {'id': 7, 'name': 'سامي علي', 'phone': '01000000001'};
    final enters =
        path.endsWith('/auth/register') || path.endsWith('/auth/login');

    return http.Response(
      jsonEncode({
        'success': true,
        if (enters) 'token': 'fresh',
        'data': enters || path.endsWith('/auth/me')
            ? shopper
            : path.endsWith('/governorates')
            ? [
                {'id': 1, 'name': 'الغربية'},
              ]
            : path.endsWith('/home') || path.endsWith('/addresses')
            ? <String, dynamic>{}
            : <dynamic>[],
      }),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  /// The app, opened by a guest, standing on the account tab.
  Future<void> guestOnAccount(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    TokenStore.instance.resetForTesting();
    Repositories.useForTesting(ApiClient(over: shop()));

    /* Tall enough that the whole form is built and on screen. */
    tester.view
      ..physicalSize = const Size(800, 2000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MontaserApp());
    AppRouter.router.go('/splash');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1700));
    await settle(tester);
    AppRouter.router.go('/account');
    await settle(tester);
  }

  Finder box(String label) => find.descendant(
    of: find
        .ancestor(of: find.text(label), matching: find.byType(Column))
        .first,
    matching: find.byType(EditableText),
  );

  testWidgets('a new account opens on the shop front', (tester) async {
    await guestOnAccount(tester);
    await tester.tap(find.text('إنشاء حساب جديد'));
    await settle(tester);

    await tester.enterText(box('الاسم').first, 'سامي علي');
    await tester.enterText(box('رقم الهاتف').first, '01000000001');
    await tester.enterText(box('كلمة المرور').first, 'secret-1');

    final page = tester.widget<GovernoratePicker>(
      find.byType(GovernoratePicker),
    );
    page.onPicked(page.options.first);
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'إنشاء الحساب'));
    await settle(tester);

    expect(AppScope.account.value.$2, 7);
    expect(find.byType(RegisterPage), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
    expect(AppRouter.router.canPop(), isFalse);
  });

  testWidgets('signing in opens on the shop front', (tester) async {
    await guestOnAccount(tester);
    await tester.tap(find.text('لدي حساب — تسجيل الدخول'));
    await settle(tester);

    await tester.enterText(find.byType(EditableText).first, '01000000001');
    await tester.enterText(find.byType(EditableText).last, 'secret-1');
    await tester.tap(find.widgetWithText(FilledButton, 'تسجيل الدخول'));
    await settle(tester);

    expect(AppScope.account.value.$2, 7);
    expect(find.byType(SignInPage), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
  });
}
