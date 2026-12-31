import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:montaser_app/app/montaser_app.dart';
import 'package:montaser_app/app/router.dart';
import 'package:montaser_app/core/links.dart';
import 'package:montaser_app/data/api/api_client.dart';
import 'package:montaser_app/data/api/token_store.dart';
import 'package:montaser_app/data/repositories/repositories.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The policies can be read from every place that needs them read.
void main() {
  setUpAll(() => initializeDateFormatting('ar'));

  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  final opened = <String>[];
  var browserAnswers = true;

  setUp(() {
    opened.clear();
    browserAnswers = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'launch') {
            opened.add((call.arguments as Map)['url'] as String);
          }

          return browserAnswers;
        });
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  Future<void> openAt(
    WidgetTester tester,
    String path, {
    bool signedIn = false,
  }) async {
    final client = MockClient((request) async {
      final at = request.url.path;

      return http.Response(
        jsonEncode({
          'success': true,
          'data': at.endsWith('/auth/me')
              ? {'id': 7, 'name': 'سامي', 'phone': '0100'}
              : at.endsWith('/home') || at.endsWith('/addresses')
              ? <String, dynamic>{}
              : <dynamic>[],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues(
      signedIn ? {'auth.token': 'secret'} : {},
    );
    TokenStore.instance.resetForTesting();
    Repositories.useForTesting(ApiClient(over: client));

    /* Tall enough that the whole page is built and on screen. */
    tester.view
      ..physicalSize = const Size(800, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MontaserApp());
    AppRouter.router.go('/splash');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1700));
    await settle(tester);
    AppRouter.router.go(path);
    await settle(tester);
  }

  Future<void> tapBoth(WidgetTester tester) async {
    await tester.tap(find.text('سياسة الخصوصية'));
    await settle(tester);
    await tester.tap(find.text('الشروط والأحكام'));
    await settle(tester);

    expect(opened, ['${Links.privacy}', '${Links.terms}']);
  }

  testWidgets('a guest can read both from the account tab', (tester) async {
    await openAt(tester, '/account');
    await tapBoth(tester);
  });

  testWidgets('a customer can read both from the account tab', (tester) async {
    await openAt(tester, '/account', signedIn: true);
    expect(find.text('تسجيل الخروج'), findsOneWidget);
    await tapBoth(tester);
  });

  testWidgets('both can be read before agreeing to them', (tester) async {
    await openAt(tester, '/account');
    await tester.tap(find.text('إنشاء حساب جديد'));
    await settle(tester);

    final agree = find.byType(Checkbox);
    expect(agree, findsOneWidget);
    await tester.tap(find.text('سياسة الخصوصية').last);
    await settle(tester);
    await tester.tap(find.text('الشروط والأحكام').last);
    await settle(tester);

    expect(opened, hasLength(2));
    /* Reading is not agreeing. */
    expect(tester.widget<Checkbox>(agree).value, isFalse);
  });

  testWidgets('no browser: the address is shown instead', (tester) async {
    browserAnswers = false;
    await openAt(tester, '/account');
    await tester.tap(find.text('سياسة الخصوصية'));
    await settle(tester);
    expect(find.textContaining('/policies/privacy'), findsOneWidget);
  });
}
