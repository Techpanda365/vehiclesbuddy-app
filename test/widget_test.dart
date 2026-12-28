// Basic smoke test for Smart Vehicle QR.
// Uses GetX, so we just verify the app boots on the login screen.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

// ignore: depend_on_referenced_packages

void main() {
  setUpAll(() async {
    // GetStorage needs its own binding in tests
    TestWidgetsFlutterBinding.ensureInitialized();
    await GetStorage.init();
  });

  tearDown(() {
    Get.reset();
  });

  testWidgets('App boots and shows Login screen', (tester) async {
    // await tester.pumpWidget(const SmartVehicleQrApp(initialRoute: '/login'));
    await tester.pumpAndSettle();

    // Login screen title is present
    expect(find.textContaining('Smart Vehicle QR'), findsWidgets);
    expect(find.text('Send OTP'), findsOneWidget);
  });
}