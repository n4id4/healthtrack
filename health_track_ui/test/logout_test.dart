import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_track_ui/l10n/app_localizations.dart';
import 'package:health_track_ui/models/patient_model.dart';
import 'package:health_track_ui/providers/auth_provider.dart';
import 'package:health_track_ui/screens/patient/patient_profile_settings_screen.dart';
import 'package:health_track_ui/services/auth_service.dart';
import 'package:health_track_ui/services/patient_service.dart';
import 'package:health_track_ui/utils/app_routes.dart';
import 'package:health_track_ui/utils/logout.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeAuthService extends AuthService {
  bool fail = false;
  int calls = 0;

  @override
  Future<void> logout() async {
    calls++;
    if (fail) throw Exception('Network error');
  }
}

class FailingPatientService extends PatientService {
  @override
  Future<PatientModel> getMyProfile() async {
    throw Exception('Niste autorizovani');
  }
}

void main() {
  final savedUser = jsonEncode({
    'userId': 'patient-1',
    'email': 'patient@example.com',
    'firstName': 'Test',
    'lastName': 'User',
    'role': 'Patient',
    'token': 'token',
    'expiresAt': DateTime.now().add(const Duration(hours: 1)).toIso8601String(),
  });

  test('logout clears session only after server confirms', () async {
    SharedPreferences.setMockInitialValues({'user': savedUser});
    final service = FakeAuthService()..fail = true;
    final provider = AuthProvider(authService: service);
    await Future<void>.delayed(Duration.zero);
    expect(provider.isAuthenticated, isTrue);

    expect(await provider.logout(), isFalse);
    expect(provider.isAuthenticated, isTrue);
    expect(
      (await SharedPreferences.getInstance()).getString('user'),
      savedUser,
    );
    expect(provider.errorMessage, contains('Network error'));

    service.fail = false;
    expect(await provider.logout(), isTrue);
    expect(provider.isAuthenticated, isFalse);
    expect((await SharedPreferences.getInstance()).getString('user'), isNull);
    expect(service.calls, 2);
    provider.dispose();
  });

  testWidgets('logout reports failure and navigates after success', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'user': savedUser});
    final service = FakeAuthService()..fail = true;
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(authService: service),
        child: MaterialApp(
          locale: const Locale('bs'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routes: {
            AppRoutes.login: (_) =>
                const Scaffold(body: Text('Login destination')),
          },
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => logoutAndNavigate(context),
                child: const Text('Logout'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Odjava nije uspjela'), findsOneWidget);
    expect(find.text('Login destination'), findsNothing);
    service.fail = false;
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();
    expect(find.text('Login destination'), findsOneWidget);
  });

  testWidgets('password change clears the session and opens login', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'user': savedUser});
    final service = FakeAuthService();
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(authService: service),
        child: MaterialApp(
          locale: const Locale('bs'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routes: {
            AppRoutes.login: (_) =>
                const Scaffold(body: Text('Login destination')),
          },
          home: Consumer<AuthProvider>(
            builder: (context, auth, _) => auth.isAuthenticated
                ? Scaffold(
                    body: Builder(
                      builder: (context) => ElevatedButton(
                        onPressed: () => finishPasswordChange(context),
                        child: const Text('Finish change'),
                      ),
                    ),
                  )
                : const Scaffold(body: Text('Session cleared')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish change'));
    await tester.pumpAndSettle();
    expect(find.text('Login destination'), findsOneWidget);
    expect(find.textContaining('Prijavite se novom lozinkom'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('user'), isNull);
    expect(service.calls, 0);
  });

  testWidgets('patient can log out when profile fails to load', (tester) async {
    SharedPreferences.setMockInitialValues({'user': savedUser});
    final service = FakeAuthService();
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(authService: service),
        child: MaterialApp(
          locale: const Locale('bs'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routes: {
            AppRoutes.login: (_) =>
                const Scaffold(body: Text('Login destination')),
          },
          home: Scaffold(
            body: PatientProfileSettingsScreen(
              patientService: FailingPatientService(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Niste autorizovani'), findsOneWidget);
    await tester.tap(find.text('Odjavi se'));
    await tester.pumpAndSettle();
    expect(find.text('Login destination'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('user'), isNull);
    expect(service.calls, 1);
  });
}
