import 'package:flutter_test/flutter_test.dart';
import 'package:health_track_ui/models/doctor_profile_update_request.dart';
import 'package:health_track_ui/services/doctor_service.dart';

class RecordingDoctorService extends DoctorService {
  String? endpoint;
  Map<String, String>? queryParameters;
  Map<String, dynamic>? body;

  final response = <String, dynamic>{
    'doctorId': 'doctor-1',
    'firstName': 'Ana',
    'lastName': 'Test',
    'dateOfBirth': '1985-04-03T00:00:00',
    'address': 'Sarajevo',
    'phoneNumber': '123',
    'email': 'ana@example.com',
    'specialization': 'Kardiologija',
    'department': 'Interna',
  };

  @override
  Future<T> get<T>(
    String endpoint, {
    Map<String, String>? queryParameters,
    required T Function(Map<String, dynamic>) fromJson,
  }) async {
    this.endpoint = endpoint;
    this.queryParameters = queryParameters;
    return fromJson(response);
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
}

void main() {
  test('loads and maps the doctor profile', () async {
    final service = RecordingDoctorService();
    final profile = await service.getMyDoctorProfile();
    expect(service.endpoint, '/Doctor/me/profile');
    expect(service.queryParameters, isNull);
    expect(profile.id, 'doctor-1');
    expect(profile.firstName, 'Ana');
    expect(profile.lastName, 'Test');
    expect(profile.dateOfBirth, DateTime(1985, 4, 3));
    expect(profile.address, 'Sarajevo');
    expect(profile.phoneNumber, '123');
    expect(profile.email, 'ana@example.com');
    expect(profile.specialization, 'Kardiologija');
    expect(profile.department, 'Interna');
  });

  test('updates doctor profile using all request fields', () async {
    final service = RecordingDoctorService();
    final profile = await service.updateMyDoctorProfile(
      DoctorProfileUpdateRequest(
        firstName: 'Ana',
        lastName: 'Test',
        dateOfBirth: DateTime(1985, 4, 3),
        address: 'Sarajevo',
        phoneNumber: '123',
        specialization: 'Kardiologija',
        department: 'Interna',
      ),
    );
    expect(service.endpoint, '/Doctor/me/profile');
    expect(service.body, {
      'firstName': 'Ana',
      'lastName': 'Test',
      'dateOfBirth': '1985-04-03T00:00:00.000',
      'address': 'Sarajevo',
      'phoneNumber': '123',
      'specialization': 'Kardiologija',
      'department': 'Interna',
    });
    expect(profile.id, 'doctor-1');
    expect(profile.specialization, 'Kardiologija');
  });

  test('preserves empty optional profile fields', () async {
    final service = RecordingDoctorService();
    service.response['address'] = null;
    service.response['phoneNumber'] = null;
    final profile = await service.updateMyDoctorProfile(
      DoctorProfileUpdateRequest(
        firstName: 'Ana',
        lastName: 'Test',
        dateOfBirth: DateTime(1985, 4, 3),
        specialization: 'Kardiologija',
        department: 'Interna',
      ),
    );
    expect(service.body!['address'], isNull);
    expect(service.body!['phoneNumber'], isNull);
    expect(profile.address, isNull);
    expect(profile.phoneNumber, isNull);
  });
}
