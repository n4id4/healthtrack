import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_track_ui/l10n/app_localizations.dart';
import 'package:health_track_ui/models/patient_parameter_reading_model.dart';
import 'package:health_track_ui/screens/patient/parameter_detail_screen.dart';
import 'package:health_track_ui/screens/patient/parameter_history_screen.dart';
import 'package:health_track_ui/services/patient_parameter_service.dart';

class FakeParameterService extends PatientParameterService {
  final List<PatientParameterReadingModel> readings;
  String? requestedPeriod;

  FakeParameterService(this.readings);

  @override
  Future<List<PatientParameterReadingModel>> getParameterReadings(
    String parameterKey, {
    String period = 'week',
  }) async {
    requestedPeriod = period;
    return readings;
  }
}

void main() {
  testWidgets('shows all pressure readings even within the same minute', (
    tester,
  ) async {
    final time = DateTime.utc(2026, 12, 9, 10, 40);
    PatientParameterReadingModel reading(
      String key,
      double value,
      DateTime at,
    ) => PatientParameterReadingModel(
      parameterKey: 'blood_pressure_$key',
      value: value,
      recordedAt: at,
    );
    final service = FakeParameterService([
      reading('systolic', 120, time),
      reading('diastolic', 80, time),
      reading('systolic', 130, time.add(const Duration(seconds: 15))),
      reading('diastolic', 85, time.add(const Duration(seconds: 15))),
      reading('systolic', 140, time.add(const Duration(seconds: 15))),
      reading('diastolic', 90, time.add(const Duration(seconds: 15))),
      reading('systolic', 110, time.add(const Duration(seconds: 30))),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ParameterHistoryScreen(
          config: ParameterDetailConfig.bloodPressure(title: 'Krvni pritisak'),
          parameterService: service,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(service.requestedPeriod, 'all');
    expect(find.textContaining('120/80'), findsOneWidget);
    expect(find.textContaining('130/85'), findsOneWidget);
    expect(find.textContaining('140/90'), findsOneWidget);
    expect(find.textContaining('110/--'), findsOneWidget);
  });
}
