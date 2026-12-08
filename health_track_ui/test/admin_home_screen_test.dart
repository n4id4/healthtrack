import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_track_ui/l10n/app_localizations.dart';
import 'package:health_track_ui/providers/auth_provider.dart';
import 'package:health_track_ui/providers/locale_provider.dart';
import 'package:health_track_ui/screens/admin/admin_home_screen.dart';
import 'package:health_track_ui/screens/admin/admin_medications_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final width in [1200.0, 400.0, 320.0]) {
    testWidgets('admin menu displays matching cards at width $width', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'user': jsonEncode({
          'userId': 'admin',
          'email': 'admin@example.test',
          'firstName': 'Admin',
          'lastName': 'Test',
          'role': 'Admin',
          'token': 'test-token',
          'expiresAt': DateTime.now()
              .add(const Duration(hours: 1))
              .toIso8601String(),
        }),
      });
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => AuthProvider()),
            ChangeNotifierProvider(create: (_) => LocaleProvider()),
          ],
          child: const MaterialApp(
            locale: Locale('bs'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: AdminHomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Šifarnik lijekova'), findsOneWidget);
      expect(find.text('Lijekovi'), findsOneWidget);
      final medicationCard = find.ancestor(
        of: find.text('Šifarnik lijekova'),
        matching: find.byType(Card),
      );
      final usersCard = find.ancestor(
        of: find.text('Upravljanje korisnicima'),
        matching: find.byType(Card),
      );
      expect(tester.getSize(medicationCard), tester.getSize(usersCard));
      expect(find.byIcon(Icons.people), findsOneWidget);
      expect(find.byIcon(Icons.medical_services), findsOneWidget);
      expect(find.byIcon(Icons.person), findsOneWidget);
      expect(find.byIcon(Icons.medication), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(medicationCard);
      await tester.tap(medicationCard);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AdminMedicationsScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
