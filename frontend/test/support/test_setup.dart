import 'dart:convert';

import 'package:farmyerng/data/auth_api.dart';
import 'package:farmyerng/data/auth_session.dart';
import 'package:farmyerng/data/catalog_api.dart';
import 'package:farmyerng/data/farmer_api.dart';
import 'package:farmyerng/data/google_auth.dart';
import 'package:farmyerng/data/product_upload.dart';
import 'package:farmyerng/screens/farmer/upload_product_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_auth_backend.dart';

/// Google picker stand-in: returns [token], null (cancelled) or throws.
class FakeGoogle implements GoogleIdTokenSource {
  FakeGoogle({this.token = 'valid-google-token', this.error});

  String? token;
  String? error;
  int signOuts = 0;

  @override
  Future<String?> signIn() async {
    if (error != null) throw ApiException(error!);
    return token;
  }

  @override
  Future<void> signOut() async => signOuts++;
}

/// A valid 1×1 PNG, standing in for camera and gallery photos.
final tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

/// Fresh fake backend, memory token store and Google stand-in.
FakeAuthBackend setUpAuth({FakeGoogle? google}) {
  final backend = FakeAuthBackend();
  AuthApi.instance = AuthApi(client: backend.client);
  FarmerApi.instance = FarmerApi(client: backend.client);
  UploadProductScreen.catalog = () => CatalogApi(client: backend.client);
  UploadProductScreen.pickPhotos = (source, max) async => [
    PickedPhoto(bytes: tinyPng, name: 'photo.png'),
  ];
  AuthSession.instance.store = MemoryTokenStore();
  GoogleAuth.instance = google ?? FakeGoogle();
  return backend;
}

Future<void> resetSession() => AuthSession.instance.signOut();

/// Phone sizes: iPhone 16 Plus (the Figma frames) and a small Android.
const largePhone = Size(430, 932);
const smallPhone = Size(320, 568);

void usePhone(WidgetTester tester, [Size size = largePhone]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// The [index]th text field on screen.
Finder field(int index) => find.byType(TextField).at(index);

Future<void> tapText(WidgetTester tester, String text) async {
  final finder = find.text(text).last;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// The widget labelled [label]; find.bySemanticsLabel can return the whole
/// list item it is merged into.
Finder labelled(String label) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == label,
);
