import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:perc/models/user.dart';
import 'package:perc/screens/edit_profile_screen.dart';
import 'package:perc/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'Edit profile starts with current name and can select Google photo',
    (tester) async {
      final auth = AuthService()
        ..currentUser = User(
          id: 1,
          username: 'Dian',
          email: 'd@example.com',
          createdAt: DateTime(2026),
        );
      await tester.pumpWidget(MaterialApp(home: EditProfileScreen(auth: auth)));
      expect(find.text('Dian'), findsOneWidget);
      await tester.tap(find.text('Kembali ke foto Google'));
      await tester.pump();
      expect(
        find.text('Foto Google akan dipakai setelah disimpan.'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField), ' ');
      await tester.pump();
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
    },
  );

  test(
    'Profile change preserves the session after reopening the app',
    () async {
      SharedPreferences.setMockInitialValues({
        'auth_version': 2,
        'access_token': 'session',
      });
      final auth = AuthService();
      await auth.initialize();
      auth.currentUser = User(
        id: 1,
        username: 'Dian',
        email: 'd@example.com',
        createdAt: DateTime(2026),
      );
      await auth.applyProfile({
        'id': 1,
        'username': 'Rani',
        'avatarUrl': '/uploads/avatar-123.jpg',
      });
      final reopened = AuthService();
      await reopened.initialize();
      expect(reopened.currentUser?.username, 'Rani');
      expect(
        reopened.currentUser?.avatarUrl,
        endsWith('/uploads/avatar-123.jpg'),
      );
      expect(reopened.isAuthenticated, isTrue);
    },
  );
}
