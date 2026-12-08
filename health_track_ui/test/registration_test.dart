 import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_track_ui/l10n/app_localizations.dart';
import 'package:health_track_ui/models/register_request.dart';
import 'package:health_track_ui/providers/auth_provider.dart';
import 'package:health_track_ui/providers/locale_provider.dart';
import 'package:health_track_ui/screens/auth/register_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('patient registration JSON contains no role or doctor fields', () {
    final request = RegisterRequest(
      email: 'patient@example.com',
      password: 'Test123',
      firstName: 'Test',
      lastName: 'Patient',
      dateOfBirth: DateTime(1990, 1, 1),
      emergencyContact: '123',
    );

    final json = request.toJson();
    expect(json['emergencyContact'], '123');
    expect(json.keys, isNot(contains('role')));
    expect(json.keys, isNot(contains('specialization')));
    expect(json.keys, isNot(contains('department')));
  });

  testWidgets('registration shows patient notice and no role selector', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ],
        child: MaterialApp(
          locale: const Locale('bs'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const RegisterScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Doktorski račun kreira administrator'),
      findsOneWidget,
    );
    expect(find.byType(DropdownButtonFormField<String>), findsNWidgets(2));
    expect(find.text('Tip korisnika'), findsNothing);
  });
}
