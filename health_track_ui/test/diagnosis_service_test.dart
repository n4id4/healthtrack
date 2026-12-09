import 'package:flutter_test/flutter_test.dart';
import 'package:health_track_ui/services/diagnosis_service.dart';

class RecordingDiagnosisService extends DiagnosisService {
  String? endpoint;
  Map<String, dynamic>? body;
  bool? requiresAuth;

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

  @override
  Future<void> patchVoid(
    String endpoint, {
    required Map<String, dynamic> body,
    bool requiresAuth = true,
  }) async {
    this.endpoint = endpoint;
    this.body = body;
    this.requiresAuth = requiresAuth;
  }

  @override
  Future<List<T>> getAllPages<T>(
    String endpoint, {
    Map<String, String> queryParameters = const {},
    int pageSize = 100,
    required T Function(Map<String, dynamic>) fromJson,
  }) async {
    this.endpoint = endpoint;
    return [
      fromJson({
        'id': 42,
        'diagnosisName': 'Diagnosis',
        'description': 'Description',
        'diagnosedDate': '2026-12-07T10:00:00Z',
        'isActive': false,
      }),
    ];
  }
}

void main() {
  test('loads and maps patient diagnoses', () async {
    final service = RecordingDiagnosisService();
    final diagnoses = await service.getDiagnoses('patient-1');

    expect(service.endpoint, '/Diagnosis/patients/patient-1');
    expect(diagnoses.single.id, 42);
    expect(diagnoses.single.diagnosisName, 'Diagnosis');
    expect(diagnoses.single.description, 'Description');
    expect(diagnoses.single.diagnosedDate, DateTime.utc(2026, 12, 7, 10));
    expect(diagnoses.single.isActive, isFalse);
  });

  test('creates diagnosis with UTC date and request values', () async {
    final service = RecordingDiagnosisService();
    final date = DateTime.parse('2026-12-07T12:00:00+02:00');
    await service.addDiagnosis(
      'patient-1',
      'Diagnosis',
      description: 'Description',
      diagnosedDate: date,
      isActive: false,
    );

    expect(service.endpoint, '/Diagnosis/patients/patient-1');
    expect(service.requiresAuth, isTrue);
    expect(service.body, {
      'diagnosisName': 'Diagnosis',
      'description': 'Description',
      'diagnosedDate': '2026-12-07T10:00:00.000Z',
      'isActive': false,
    });
  });

  test('creates diagnosis with existing default values', () async {
    final service = RecordingDiagnosisService();
    await service.addDiagnosis('patient-1', 'Diagnosis');

    expect(service.body, {
      'diagnosisName': 'Diagnosis',
      'description': null,
      'diagnosedDate': null,
      'isActive': true,
    });
  });

  test('updates diagnosis status', () async {
    final service = RecordingDiagnosisService();
    await service.setDiagnosisActive('patient-1', 42, false);

    expect(service.endpoint, '/Diagnosis/patients/patient-1/42/status');
    expect(service.body, {'isActive': false});
    expect(service.requiresAuth, isTrue);
  });
}
