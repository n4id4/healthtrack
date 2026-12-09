import '../models/appointment_model.dart';
import '../models/doctor_option_model.dart';
import 'base_api_service.dart';

class AppointmentService extends BaseApiService {
  Future<List<AppointmentModel>> getAppointments(String patientId) async {
    return getAllPages<AppointmentModel>(
      '/Appointment/patients/$patientId',
      fromJson: (json) => AppointmentModel.fromJson(json),
    );
  }

  Future<List<AppointmentModel>> getDoctorAppointments(
    DateTime from,
    DateTime to,
  ) async {
    return getAllPages<AppointmentModel>(
      '/Appointment/doctor',
      queryParameters: {
        'from': from.toUtc().toIso8601String(),
        'to': to.toUtc().toIso8601String(),
      },
      fromJson: (json) => AppointmentModel.fromJson(json),
    );
  }

  Future<void> cancelDoctorAppointment(int appointmentId) async {
    await delete('/Appointment/doctor/$appointmentId');
  }

  Future<String> sendAppointmentReminder(
    int appointmentId, {
    String? message,
    required bool sendEmail,
  }) async {
    return post<String>(
      '/AppointmentReminders/$appointmentId',
      body: {'message': message?.trim(), 'sendEmail': sendEmail},
      fromJson: (json) => json['message'] as String,
    );
  }

  Future<void> cancelMyAppointment(int appointmentId) async {
    await delete('/Appointment/$appointmentId');
  }

  Future<List<DoctorOptionModel>> getDoctorsForAppointments() async {
    return getAllPages<DoctorOptionModel>(
      '/Appointment/doctors',
      fromJson: (json) => DoctorOptionModel.fromJson(json),
    );
  }

  Future<List<DateTime>> getFreeSlotsForDoctor(
    String doctorId,
    DateTime date,
  ) async {
    return getListAny<DateTime>(
      '/Appointment/free-slots',
      queryParameters: {
        'doctorId': doctorId,
        'date': date.toUtc().toIso8601String(),
      },
      fromJson: (json) => DateTime.parse(json.toString()).toLocal(),
    );
  }

  Future<List<DateTime>> getMyFreeSlotsAsDoctor(DateTime date) async {
    return getListAny<DateTime>(
      '/Appointment/free-slots',
      queryParameters: {'date': date.toUtc().toIso8601String()},
      fromJson: (json) => DateTime.parse(json.toString()).toLocal(),
    );
  }

  Future<void> bookAppointment({
    String? doctorId,
    String? patientId,
    required DateTime appointmentDate,
    String appointmentType = 'Kontrola',
    String? location,
    String? notes,
  }) async {
    await postVoid(
      '/Appointment/book',
      body: {
        'doctorId': doctorId,
        'patientId': patientId,
        'appointmentDate': appointmentDate.toUtc().toIso8601String(),
        'appointmentType': appointmentType,
        'location': location,
        'notes': notes,
      },
    );
  }

  Future<List<DateTime>> getAvailableAppointmentSlots(
    String patientId,
    DateTime date,
  ) async {
    return getListAny<DateTime>(
      '/Appointment/patients/$patientId/available-slots',
      queryParameters: {'date': date.toIso8601String()},
      fromJson: (json) => DateTime.parse(json.toString()).toLocal(),
    );
  }

  Future<void> addAppointment(
    String patientId, {
    required DateTime appointmentDate,
    String appointmentType = 'Kontrola',
    String? location,
    String? notes,
  }) async {
    await postVoid(
      '/Appointment/patients/$patientId',
      body: {
        'appointmentDate': appointmentDate.toUtc().toIso8601String(),
        'appointmentType': appointmentType,
        'location': location,
        'notes': notes,
      },
    );
  }
}
