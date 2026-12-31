import 'dart:convert';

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
import 'package:montaser_app/features/account/profile_page.dart';
import 'package:montaser_app/features/account/widgets/signed_out_panel.dart';
import 'package:montaser_app/features/auth/sign_in_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Deleting the account: asked for, confirmed, and believed only when the
/// server says so.
void main() {
  setUpAll(() => initializeDateFormatting('ar'));

  testWidgets('a refusal keeps the account, and a deletion ends it', (
    tester,
  ) async {
    final deletions = <http.Request>[];

    final client = MockClient((request) async {
      final path = request.url.path;

      http.Response answer(int status, Map<String, dynamic> body) =>
          http.Response(
            jsonEncode(body),
            status,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );

      if (request.method == 'DELETE' && path.endsWith('/auth/me')) {
        deletions.add(request);

        final sent = jsonDecode(request.body) as Map<String, dynamic>;

        return sent['password'] == 'right-one'
            ? answer(200, {'success': true, 'data': null})
            : answer(422, {
                'success': false,
                'message': 'بيانات غير صحيحة.',
                'errors': {
                  'password': ['كلمة المرور غير صحيحة.'],
                },
              });
      }

      return answer(200, {
        'success': true,
        'data': path.endsWith('/auth/me')
            ? {'id': 7, 'name': 'سامي', 'phone': '0100'}
            : path.endsWith('/home') || path.endsWith('/addresses')
            ? <String, dynamic>{}
            : <dynamic>[],
      });
    });

    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'auth.token': 'secret'});
    TokenStore.instance.resetForTesting();
    Repositories.useForTesting(ApiClient(over: client));

    Future<void> settle() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
    }

    await tester.pumpWidget(const MontaserApp());
    await tester.pump(const Duration(milliseconds: 1700));
    await settle();

    AppRouter.router.go('/account/profile');
    await settle();

    final open = find.text('احذف حسابي');
    await tester.scrollUntilVisible(
      open,
      200,
      scrollable: find
          .ancestor(
            of: find.text('الملف الشخصي').last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(open);
    await settle();
    await tester.tap(open);
    await settle();

    final confirm = find.text('احذف حسابي نهائياً');

    /* Nothing is sent without a password. */
    await tester.tap(confirm);
    await settle();
    expect(deletions, isEmpty);

    /* Refused: said so, and still signed in. */
    await tester.enterText(find.byType(EditableText).last, 'wrong');
    await tester.tap(confirm);
    await settle();
    expect(deletions, hasLength(1));
    expect(find.text('كلمة المرور غير صحيحة.'), findsOneWidget);
    expect(TokenStore.instance.hasToken, isTrue);

    /* Accepted: the dialog closes, the token goes, the page is a guest's. */
    await tester.enterText(find.byType(EditableText).last, 'right-one');
    await tester.tap(confirm);
    await settle();
    expect(deletions, hasLength(2));
    expect(deletions.last.headers['Authorization'], 'Bearer secret');
    expect(confirm, findsNothing);
    expect(TokenStore.instance.hasToken, isFalse);
    expect(find.text('تم حذف حسابك.'), findsOneWidget);
    expect(find.byType(ProfilePage), findsNothing);
    expect(find.byType(SignInPage), findsNothing);
    expect(find.byType(SignedOutPanel), findsOneWidget);
  });
}
