import 'package:flutter_test/flutter_test.dart';
import 'package:health_track_ui/services/patient_parameter_service.dart';

class RecordingPatientParameterService extends PatientParameterService {
  String? endpoint;
  Map<String, String>? queryParameters;
  Map<String, dynamic>? body;
  bool? requiresAuth;

  @override
  Future<List<T>> getList<T>(
    String endpoint, {
    Map<String, String>? queryParameters,
    required T Function(Map<String, dynamic>) fromJson,
  }) async {
    this.endpoint = endpoint;
    this.queryParameters = queryParameters;
    return [
      fromJson({
        'parameterKey': 'heart_rate',
        'value': 72,
        'recordedAt': '2026-12-07T10:00:00Z',
      }),
    ];
  }

  @override
  Future<void> postVoid(
    String endpoint, {
    required Map<String, dynamic> body,
    bool requiresAuth = true,
    bool allowUnauthorized = false,
  }) async {
    this.endpoint = endpoint;
    this.body = body;
    this.requiresAuth = requiresAuth;
  }
}

void main() {
  test('loads and maps latest readings', () async {
    final service = RecordingPatientParameterService();
    final readings = await service.getLatestParameterReadings();
    expect(service.endpoint, '/PatientParameter/me/latest');
    expect(service.queryParameters, isNull);
    expect(readings.single.parameterKey, 'heart_rate');
    expect(readings.single.value, 72.0);
    expect(readings.single.recordedAt.toUtc(), DateTime.utc(2026, 12, 7, 10));
  });

  test('loads patient history with default and selected periods', () async {
    final service = RecordingPatientParameterService();
    final readings = await service.getParameterReadings('heart_rate');
    expect(service.endpoint, '/PatientParameter/me/heart_rate');
    expect(service.queryParameters, {'period': 'week'});
    expect(readings.single.value, 72.0);
    await service.getParameterReadings('heart_rate', period: 'all');
    expect(service.queryParameters, {'period': 'all'});
  });

  test(
    'loads another patient history with default and selected periods',
    () async {
      final service = RecordingPatientParameterService();
      final readings = await service.getPatientParameterReadings(
        'patient-1',
        'heart_rate',
      );
      expect(
        service.endpoint,
        '/PatientParameter/patients/patient-1/heart_rate',
      );
      expect(service.queryParameters, {'period': 'week'});
      expect(readings.single.parameterKey, 'heart_rate');
      await service.getPatientParameterReadings(
        'patient-1',
        'heart_rate',
        period: 'month',
      );
      expect(service.queryParameters, {'period': 'month'});
    },
  );

  test('adds a reading with optional value and UTC timestamp', () async {
    final service = RecordingPatientParameterService();
    await service.addParameterReading(
      parameterKey: 'blood_pressure',
      value: 120,
      secondaryValue: 80,
      recordedAt: DateTime.parse('2026-12-07T12:00:00+02:00'),
    );
    expect(service.endpoint, '/PatientParameter/me/blood_pressure');
    expect(service.body, {
      'value': 120.0,
      'secondaryValue': 80.0,
      'recordedAt': '2026-12-07T10:00:00.000Z',
    });
    expect(service.requiresAuth, isTrue);
  });

  test('defaults the recording time to the current time', () async {
    final service = RecordingPatientParameterService();
    final before = DateTime.now().toUtc();
    await service.addParameterReading(parameterKey: 'heart_rate', value: 72);
    final after = DateTime.now().toUtc();
    expect(service.endpoint, '/PatientParameter/me/heart_rate');
    expect(service.body!['value'], 72.0);
    expect(service.body!['secondaryValue'], isNull);
    final recorded = DateTime.parse(service.body!['recordedAt'] as String);
    expect(recorded.isUtc, isTrue);
    expect(recorded.isBefore(before), isFalse);
    expect(recorded.isAfter(after), isFalse);
  });
}
