 import 'package:flutter_test/flutter_test.dart';
import 'package:health_track_ui/models/appointment_model.dart';
import 'package:health_track_ui/services/appointment_service.dart';

class RecordingAppointmentService extends AppointmentService {
  String? endpoint;
  Map<String, dynamic>? body;
  Map<String, String>? queryParameters;
  bool? requiresAuth;
  Map<String, dynamic> response = {};
  dynamic rawResponse;

  @override
  Future<List<T>> getAllPages<T>(
    String endpoint, {
    Map<String, String> queryParameters = const {},
    int pageSize = 100,
    required T Function(Map<String, dynamic>) fromJson,
  }) async {
    this.endpoint = endpoint;
    this.queryParameters = queryParameters;
    return [fromJson(response)];
  }

  @override
  Future<List<T>> getListAny<T>(
    String endpoint, {
    Map<String, String>? queryParameters,
    required T Function(dynamic) fromJson,
  }) async {
    this.endpoint = endpoint;
    this.queryParameters = queryParameters;
    return [fromJson(rawResponse)];
  }

  @override
  Future<T> post<T>(
    String endpoint, {
    required Map<String, dynamic> body,
    required T Function(Map<String, dynamic>) fromJson,
    bool requiresAuth = true,
  }) async {
    this.endpoint = endpoint;
    this.body = body;
    this.requiresAuth = requiresAuth;
    return fromJson(response);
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

  @override
  Future<void> delete(String endpoint) async {
    this.endpoint = endpoint;
  }
}

void main() {
  test('loads patient and doctor appointments with UTC range', () async {
    final service = RecordingAppointmentService()
      ..response = {
        'id': 42,
        'appointmentDate': '2026-12-07T10:00:00Z',
        'appointmentType': 'Kontrola',
        'status': 'Zakazano',
        'doctorName': 'Doctor',
      };
    final patient = await service.getAppointments('patient-1');
    expect(service.endpoint, '/Appointment/patients/patient-1');
    expect(patient.single, isA<AppointmentModel>());
    expect(patient.single.id, 42);
    expect(patient.single.doctorName, 'Doctor');
    expect(
      patient.single.appointmentDate.toUtc(),
      DateTime.utc(2026, 12, 7, 10),
    );

    final from = DateTime.parse('2026-12-07T12:00:00+02:00');
    final to = DateTime.utc(2026, 12, 8, 10);
    await service.getDoctorAppointments(from, to);
    expect(service.endpoint, '/Appointment/doctor');
    expect(service.queryParameters, {
      'from': '2026-12-07T10:00:00.000Z',
      'to': '2026-12-08T10:00:00.000Z',
    });
  });

  test('loads doctors and slot lists for both roles', () async {
    final service = RecordingAppointmentService()
      ..response = {
        'doctorId': 'doctor-1',
        'fullName': 'Doctor Name',
        'specialization': 'Cardiology',
      }
      ..rawResponse = '2026-12-07T10:00:00Z';
    final doctors = await service.getDoctorsForAppointments();
    expect(service.endpoint, '/Appointment/doctors');
    expect(doctors.single.doctorId, 'doctor-1');
    expect(doctors.single.fullName, 'Doctor Name');
    expect(doctors.single.specialization, 'Cardiology');
    final date = DateTime(2026, 12, 7, 10);
    final patientSlots = await service.getFreeSlotsForDoctor('doctor-1', date);
    expect(service.endpoint, '/Appointment/free-slots');
    expect(service.queryParameters, {
      'doctorId': 'doctor-1',
      'date': date.toUtc().toIso8601String(),
    });
    expect(patientSlots.single.toUtc(), DateTime.utc(2026, 12, 7, 10));
    await service.getMyFreeSlotsAsDoctor(date);
    expect(service.endpoint, '/Appointment/free-slots');
    expect(service.queryParameters, {'date': date.toUtc().toIso8601String()});
    await service.getAvailableAppointmentSlots('patient-1', date);
    expect(service.endpoint, '/Appointment/patients/patient-1/available-slots');
    expect(service.queryParameters, {'date': date.toIso8601String()});
  });

  test('books and adds appointments preserving request fields', () async {
    final service = RecordingAppointmentService();
    final date = DateTime.parse('2026-12-07T12:00:00+02:00');
    await service.bookAppointment(
      doctorId: 'doctor-1',
      patientId: 'patient-1',
      appointmentDate: date,
      appointmentType: 'Pregled',
      location: 'Ambulanta',
      notes: 'Notes',
    );
    expect(service.endpoint, '/Appointment/book');
    expect(service.requiresAuth, isTrue);
    expect(service.body, {
      'doctorId': 'doctor-1',
      'patientId': 'patient-1',
      'appointmentDate': '2026-12-07T10:00:00.000Z',
      'appointmentType': 'Pregled',
      'location': 'Ambulanta',
      'notes': 'Notes',
    });
    await service.addAppointment('patient-1', appointmentDate: date);
    expect(service.endpoint, '/Appointment/patients/patient-1');
    expect(service.body, {
      'appointmentDate': '2026-12-07T10:00:00.000Z',
      'appointmentType': 'Kontrola',
      'location': null,
      'notes': null,
    });
  });

  test('cancels appointments for each role and sends reminder', () async {
    final service = RecordingAppointmentService();
    await service.cancelDoctorAppointment(42);
    expect(service.endpoint, '/Appointment/doctor/42');
    await service.cancelMyAppointment(42);
    expect(service.endpoint, '/Appointment/42');
    service.response = {
      'message': 'Obavijest je sačuvana, a e-mail čeka slanje.',
    };
    final message = await service.sendAppointmentReminder(
      42,
      message: '  Reminder  ',
      sendEmail: true,
    );
    expect(service.endpoint, '/AppointmentReminders/42');
    expect(service.body, {'message': 'Reminder', 'sendEmail': true});
    expect(message, 'Obavijest je sačuvana, a e-mail čeka slanje.');
    expect(service.requiresAuth, isTrue);
  });
}
