import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_track_ui/l10n/app_localizations.dart';
import 'package:health_track_ui/models/patient_model.dart';
import 'package:health_track_ui/providers/auth_provider.dart';
import 'package:health_track_ui/providers/locale_provider.dart';
import 'package:health_track_ui/screens/patient/patient_profile_settings_screen.dart';
import 'package:health_track_ui/services/notification_service.dart';
import 'package:health_track_ui/services/patient_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakePatientService extends PatientService {
  @override
  Future<PatientModel> getMyProfile() async => PatientModel(
    id: 'patient',
    firstName: 'Test',
    lastName: 'User',
    email: 'test@example.test',
    dateOfBirth: DateTime(1990),
    isActive: true,
  );
}

class FakeNotificationService extends NotificationService {
  bool enabled = true;
  bool failSave = false;
  bool failLoad = false;

  @override
  Future<bool> getPatientPreference() async {
    if (failLoad) throw Exception('Network error');
    return enabled;
  }

  @override
  Future<bool> setPatientPreference(bool value) async {
    if (failSave) throw Exception('Network error');
    enabled = value;
    return enabled;
  }
}

void main() {
  testWidgets(
    'preference is saved and restored; failures keep the saved state',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'user': jsonEncode({
          'userId': 'patient',
          'email': 'test@example.test',
          'firstName': 'Test',
          'lastName': 'User',
          'role': 'Patient',
          'token': 'token',
          'expiresAt': DateTime.now()
              .add(const Duration(hours: 1))
              .toIso8601String(),
        }),
      });
      final service = FakeNotificationService();
      Widget app() => MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ],
        child: MaterialApp(
          locale: const Locale('bs'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: PatientProfileSettingsScreen(
              patientService: FakePatientService(),
              notificationService: service,
            ),
          ),
        ),
      );

      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      final switchFinder = find.byType(SwitchListTile);
      await tester.ensureVisible(switchFinder);
      expect(tester.widget<SwitchListTile>(switchFinder).value, isTrue);
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();
      expect(service.enabled, isFalse);
      expect(tester.widget<SwitchListTile>(switchFinder).value, isFalse);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.ensureVisible(switchFinder);
      expect(tester.widget<SwitchListTile>(switchFinder).value, isFalse);
      service.failSave = true;
      await tester.tap(switchFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.widget<SwitchListTile>(switchFinder).value, isFalse);
      expect(find.textContaining('nije moguće sačuvati'), findsOneWidget);
    },
  );
}
