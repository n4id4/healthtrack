import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_track_ui/l10n/app_localizations.dart';
import 'package:health_track_ui/models/patient_model.dart';
import 'package:health_track_ui/providers/locale_provider.dart';
import 'package:health_track_ui/screens/doctor/patient_management_screen.dart';
import 'package:health_track_ui/services/patient_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakePatientService extends PatientService {
  @override
  Future<List<PatientModel>> getPatients() async => [
    PatientModel(
      id: '1',
      firstName: 'Ana',
      lastName: 'Anić',
      email: 'unique@example.test',
      phoneNumber: '987654321',
      dateOfBirth: DateTime(1990),
      isActive: true,
    ),
    PatientModel(
      id: '2',
      firstName: 'Marko',
      lastName: 'Marković',
      email: 'marko@example.test',
      dateOfBirth: DateTime(1991),
      isActive: true,
    ),
  ];
}

void main() {
  testWidgets('patient search matches only first and last names', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(2000, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => LocaleProvider(),
        child: MaterialApp(
          locale: const Locale('bs'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PatientManagementScreen(patientService: FakePatientService()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final search = find.byType(TextField);
    expect(find.text('Ana Anić'), findsOneWidget);
    expect(find.text('Marko Marković'), findsOneWidget);

    for (final value in ['ana', 'ANIĆ', '  aNa   AnIć  ']) {
      await tester.enterText(search, value);
      await tester.pumpAndSettle();
      expect(find.text('Ana Anić'), findsOneWidget);
      expect(find.text('Marko Marković'), findsNothing);
    }

    for (final value in ['unique@example.test', '987654321']) {
      await tester.enterText(search, value);
      await tester.pumpAndSettle();
      expect(find.text('Ana Anić'), findsNothing);
      expect(find.text('Marko Marković'), findsNothing);
    }

    await tester.enterText(search, '   ');
    await tester.pumpAndSettle();
    expect(find.text('Ana Anić'), findsOneWidget);
    expect(find.text('Marko Marković'), findsOneWidget);
  });
}
