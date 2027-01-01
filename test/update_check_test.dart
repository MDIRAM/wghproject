import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:perc/services/update_check.dart';

void main() {
  testWidgets('Offer a newer release only once its APK is available', (
    tester,
  ) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: key, home: const Scaffold()),
    );
    PackageInfo.setMockInitialValues(
      appName: 'WGH Entertainment',
      packageName: 'com.example.perc',
      version: '1.0.3',
      buildNumber: '4',
      buildSignature: '',
    );
    var bytes = 9;
    var code = 4;
    Future<void> check() => http.runWithClient(
      () => checkForUpdate(key.currentState!),
      () => MockClient((request) async {
        if (request.method == 'HEAD') {
          return http.Response.bytes(
            List.filled(bytes, 0),
            200,
            headers: {
              'content-type': 'application/vnd.android.package-archive',
            },
          );
        }
        return http.Response(
          '{"code":$code,"version":"1.0.4","bytes":10}',
          200,
        );
      }),
    );

    await check();
    code = 5;
    await check();
    expect(find.text('Unduh update'), findsNothing);
    bytes = 10;
    final dialog = check();
    await tester.pumpAndSettle();
    expect(find.text('Unduh update'), findsOneWidget);
    await tester.tap(find.text('Nanti'));
    await tester.pumpAndSettle();
    await dialog;
    expect(find.text('Unduh update'), findsNothing);
  });
}
