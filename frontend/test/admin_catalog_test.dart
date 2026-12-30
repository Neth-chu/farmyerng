import 'dart:convert';

import 'package:farmyerng/data/admin_catalog_api.dart';
import 'package:farmyerng/data/catalog_api.dart';
import 'package:farmyerng/screens/admin/admin_catalog_panel.dart';
import 'package:farmyerng/theme/brand.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('non-admin login is rejected and its token revoked', () async {
    var revoked = false;
    final api = AdminCatalogApi(
      client: MockClient((request) async {
        if (request.url.path.endsWith('logout')) {
          revoked = request.headers['Authorization'] == 'Bearer rejected-token';
          return http.Response('', 204);
        }
        return http.Response(
          jsonEncode({
            'token': 'rejected-token',
            'user': {'is_admin': false},
          }),
          200,
        );
      }),
    );
    addTearDown(api.close);
    await expectLater(
      api.login('user@example.com', 'password'),
      throwsA(isA<ApiException>()),
    );
    expect(api.signedIn, isFalse);
    expect(revoked, isTrue);
  });

  testWidgets('admin signs in, edits live product and adds a category', (
    tester,
  ) async {
    var name = 'Farmer mango';
    var category = 'Fruit';
    var failSave = true;
    Map<String, dynamic>? saved;
    final api = AdminCatalogApi(
      client: MockClient((request) async {
        final path = request.url.path;
        Object body;
        if (path.endsWith('login')) {
          body = {
            'token': 'admin-token',
            'user': {'is_admin': true},
          };
        } else if (path.contains('/admin/products') &&
            request.method == 'PATCH') {
          expect(request.headers['Authorization'], 'Bearer admin-token');
          if (failSave) {
            return http.Response(
              jsonEncode({'message': 'Please retry saving.'}),
              500,
            );
          }
          saved = jsonDecode(request.body) as Map<String, dynamic>;
          name = saved!['name'] as String;
          body = {'data': {}};
        } else if (path.contains('/admin/products')) {
          expect(request.headers['Authorization'], 'Bearer admin-token');
          body = {
            'data': [
              {
                'id': 1,
                'name': name,
                'price': 2.5,
                'category': 'fruit',
                'farm': 'Local farm',
                'unit': 'kg',
                'status': 'published',
                'availability': 'available',
              },
            ],
            'meta': {'current_page': 1, 'last_page': 1},
          };
        } else if (path.endsWith('admin/categories')) {
          expect(request.method, 'POST');
          category = (jsonDecode(request.body) as Map)['name'] as String;
          body = {'data': {}};
        } else {
          body = {
            'data': [
              {'id': 'fruit', 'label': category, 'emoji': ''},
            ],
          };
        }
        return http.Response(jsonEncode(body), 200);
      }),
    );
    addTearDown(api.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: AdminCatalogPanel(api: api),
            ),
          ),
        ),
      ),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Admin email'),
      'admin@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Password'),
      'password',
    );
    await tester.tap(find.text('Sign in to catalog'));
    await tester.pumpAndSettle();
    expect(find.text('Farmer mango'), findsOneWidget);
    await tester.tap(find.byTooltip('Edit Farmer mango'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Name'),
      'Edited mango',
    );
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Please retry saving.'), findsOneWidget);
    expect(find.text('Edited mango'), findsOneWidget);
    failSave = false;
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(saved!['name'], 'Edited mango');
    expect(find.text('Edited mango'), findsOneWidget);
    await tester.tap(find.text('Add category'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Name'),
      'Fresh herbs',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Category ID'),
      'herbs',
    );
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Fresh herbs'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
