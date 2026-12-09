 import 'package:flutter_test/flutter_test.dart';
import 'package:health_track_ui/enums/disease_type.dart';
import 'package:health_track_ui/services/therapy_service.dart';

class RecordingTherapyService extends TherapyService {
  String? endpoint;
  Map<String, dynamic>? body;
  bool? requiresAuth;

  final Map<String, dynamic> response = {
    'id': 42,
    'therapyName': 'Medicine',
    'dosage': '10 mg',
    'startDate': '2026-12-07T10:00:00Z',
    'isActive': true,
    'takenToday': true,
    'diseaseType': 1,
  };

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
  Future<void> putVoid(
    String endpoint, {
    required Map<String, dynamic> body,
  }) async {
    this.endpoint = endpoint;
    this.body = body;
  }

  @override
  Future<T> put<T>(
    String endpoint, {
    required Map<String, dynamic> body,
    required T Function(Map<String, dynamic>) fromJson,
  }) async {
    this.endpoint = endpoint;
    this.body = body;
    return fromJson(response);
  }

  @override
  Future<List<T>> getAllPages<T>(
    String endpoint, {
    Map<String, String> queryParameters = const {},
    int pageSize = 100,
    required T Function(Map<String, dynamic>) fromJson,
  }) async {
    this.endpoint = endpoint;
    return [fromJson(response)];
  }

  @override
  Future<void> delete(String endpoint) async {
    this.endpoint = endpoint;
  }
}

void main() {
  test('loads and maps patient and doctor therapy lists', () async {
    final service = RecordingTherapyService();
    final patientList = await service.getMyTherapies();
    expect(service.endpoint, '/Therapy/me');
    expect(patientList.single.takenToday, isTrue);
    final doctorList = await service.getTherapies('patient-1');
    expect(service.endpoint, '/Therapy/patients/patient-1');
    expect(doctorList.single.id, 42);
    expect(doctorList.single.therapyName, 'Medicine');
    expect(doctorList.single.dosage, '10 mg');
    expect(doctorList.single.diseaseType, DiseaseType.cardiovascular);
  });

  test('adds therapy with complete request and UTC date', () async {
    final service = RecordingTherapyService();
    final date = DateTime.parse('2026-12-07T12:00:00+02:00');
    await service.addTherapy(
      'patient-1',
      'Medicine',
      diseaseType: DiseaseType.cardiovascular,
      dosage: '10 mg',
      instructions: 'Daily',
      medicationInfo: 'Info',
      sideEffects: 'Nausea',
      frequency: 'Daily',
      endDate: date,
      reminderTitle: 'Title',
      reminderMessage: 'Message',
      reminderTime: '08:00',
      reminderEmailEnabled: true,
    );
    expect(service.endpoint, '/Therapy/patients/patient-1');
    expect(service.requiresAuth, isTrue);
    expect(service.body, {
      'therapyName': 'Medicine',
      'diseaseType': 1,
      'dosage': '10 mg',
      'instructions': 'Daily',
      'medicationInfo': 'Info',
      'sideEffects': 'Nausea',
      'frequency': 'Daily',
      'endDate': '2026-12-07T10:00:00.000Z',
      'reminderTitle': 'Title',
      'reminderMessage': 'Message',
      'reminderTime': '08:00',
      'reminderEmailEnabled': true,
    });
  });

  test('updates therapy with dates, status and reminder fields', () async {
    final service = RecordingTherapyService();
    final start = DateTime.utc(2026, 12, 7, 10);
    final end = DateTime.utc(2026, 12, 8, 10);
    final updated = await service.updateTherapy(
      'patient-1',
      42,
      therapyName: 'Medicine',
      diseaseType: DiseaseType.respiratory,
      dosage: '10 mg',
      instructions: 'Daily',
      medicationInfo: 'Info',
      sideEffects: 'Nausea',
      frequency: 'Daily',
      startDate: start,
      endDate: end,
      isActive: false,
      reminderTitle: 'Title',
      reminderMessage: 'Message',
      reminderTime: '08:00',
      reminderEmailEnabled: true,
    );
    expect(service.endpoint, '/Therapy/patients/patient-1/42');
    expect(service.body, {
      'therapyName': 'Medicine',
      'diseaseType': 2,
      'dosage': '10 mg',
      'instructions': 'Daily',
      'medicationInfo': 'Info',
      'sideEffects': 'Nausea',
      'frequency': 'Daily',
      'startDate': '2026-12-07T10:00:00.000Z',
      'endDate': '2026-12-08T10:00:00.000Z',
      'isActive': false,
      'reminderTitle': 'Title',
      'reminderMessage': 'Message',
      'reminderTime': '08:00',
      'reminderEmailEnabled': true,
    });
    expect(updated.id, 42);
  });

  test('marks therapy taken and saves reminder', () async {
    final service = RecordingTherapyService();
    await service.markMyTherapyTaken(42, true);
    expect(service.endpoint, '/Therapy/me/42/taken');
    expect(service.body, {'isTaken': true});
    expect(service.requiresAuth, isTrue);
    await service.updateMyTherapyReminder(
      42,
      enabled: true,
      title: 'Title',
      message: 'Message',
      time: '08:00',
      emailEnabled: true,
    );
    expect(service.endpoint, '/Therapy/me/42/reminder');
    expect(service.body, {
      'enabled': true,
      'title': 'Title',
      'message': 'Message',
      'time': '08:00',
      'emailEnabled': true,
    });
  });

  test('deletes selected therapy', () async {
    final service = RecordingTherapyService();
    await service.deleteTherapy('patient-1', 42);
    expect(service.endpoint, '/Therapy/patients/patient-1/42');
  });
}
