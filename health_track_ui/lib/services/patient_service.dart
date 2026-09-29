import '../models/patient_model.dart';
import '../models/patient_insert_request.dart';
import '../models/diagnosis_model.dart';
import '../models/therapy_model.dart';
import '../enums/disease_type.dart';
import '../models/appointment_model.dart';
import '../models/doctor_option_model.dart';
import '../models/notification_model.dart';
import '../models/patient_parameter_reading_model.dart';
import 'base_api_service.dart';

class PatientService extends BaseApiService {
  Future<List<PatientModel>> getPatients() async {
    return get<List<PatientModel>>(
      '/Patient',
      fromJson: (json) {
        final List<dynamic> items = json['resultList'] as List<dynamic>;
        return items.map((item) => PatientModel.fromJson(item)).toList();
      },
    );
  }

  Future<PatientModel> createPatient(PatientInsertRequest request) async {
    return post<PatientModel>(
      '/Patient',
      body: request.toJson(),
      fromJson: (json) => PatientModel.fromJson(json),
    );
  }

  Future<PatientModel> getPatientById(String id) async {
    return get<PatientModel>(
      '/Patient/$id',
      fromJson: (json) => PatientModel.fromJson(json),
    );
  }

  Future<PatientModel> updatePatient(
    String id,
    PatientInsertRequest request,
  ) async {
    return put<PatientModel>(
      '/Patient/$id',
      body: request.toJson(),
      fromJson: (json) => PatientModel.fromJson(json),
    );
  }

  Future<void> addDiagnosis(String patientId, String diagnosisText) async {
    await postVoid(
      '/Patient/$patientId/Diagnosis',
      body: {'diagnosisName': diagnosisText},
    );
  }

  Future<List<DiagnosisModel>> getDiagnoses(String patientId) async {
    return getList<DiagnosisModel>(
      '/Patient/$patientId/Diagnosis',
      fromJson: (json) => DiagnosisModel.fromJson(json),
    );
  }

  Future<void> addTherapy(
    String patientId,
    String therapyText, {
    DiseaseType diseaseType = DiseaseType.other,
    String? instructions,
    String? frequency,
    DateTime? endDate,
  }) async {
    await postVoid(
      '/Patient/$patientId/Therapy',
      body: {
        'therapyName': therapyText,
        'diseaseType': diseaseTypeToApiValue(diseaseType),
        'instructions': instructions,
        'frequency': frequency,
        'endDate': endDate?.toUtc().toIso8601String(),
      },
    );
  }

  Future<List<TherapyModel>> getTherapies(String patientId) async {
    return getList<TherapyModel>(
      '/Patient/$patientId/Therapy',
      fromJson: (json) => TherapyModel.fromJson(json),
    );
  }

  Future<List<TherapyModel>> getMyTherapies() async {
    return getList<TherapyModel>(
      '/Patient/me/therapies',
      fromJson: (json) => TherapyModel.fromJson(json),
    );
  }

  Future<void> markMyTherapyTaken(int therapyId, bool isTaken) async {
    await postVoid(
      '/Patient/me/therapies/$therapyId/taken',
      body: {'isTaken': isTaken},
    );
  }

  Future<TherapyModel> updateTherapy(
    String patientId,
    int therapyId, {
    required String therapyName,
    DiseaseType diseaseType = DiseaseType.other,
    String? instructions,
    String? frequency,
    DateTime? startDate,
    DateTime? endDate,
    bool isActive = true,
  }) async {
    return put<TherapyModel>(
      '/Patient/$patientId/Therapy/$therapyId',
      body: {
        'therapyName': therapyName,
        'diseaseType': diseaseTypeToApiValue(diseaseType),
        'instructions': instructions,
        'frequency': frequency,
        'startDate': startDate?.toUtc().toIso8601String(),
        'endDate': endDate?.toUtc().toIso8601String(),
        'isActive': isActive,
      },
      fromJson: (json) => TherapyModel.fromJson(json),
    );
  }

  Future<void> deleteTherapy(String patientId, int therapyId) async {
    await delete('/Patient/$patientId/Therapy/$therapyId');
  }

  Future<List<AppointmentModel>> getAppointments(String patientId) async {
    return getList<AppointmentModel>(
      '/Patient/$patientId/Appointment',
      fromJson: (json) => AppointmentModel.fromJson(json),
    );
  }

  Future<List<AppointmentModel>> getDoctorAppointments(
    DateTime from,
    DateTime to,
  ) async {
    return getList<AppointmentModel>(
      '/Patient/appointments/doctor',
      queryParameters: {
        'from': from.toUtc().toIso8601String(),
        'to': to.toUtc().toIso8601String(),
      },
      fromJson: (json) => AppointmentModel.fromJson(json),
    );
  }

  Future<List<NotificationModel>> getDoctorNotifications({int take = 10}) async {
    return getList<NotificationModel>(
      '/Patient/me/notifications',
      queryParameters: {'take': take.toString()},
      fromJson: (json) => NotificationModel.fromJson(json),
    );
  }

  Future<void> markDoctorNotificationAsRead(int notificationId) async {
    await patchVoid(
      '/Patient/me/notifications/$notificationId/read',
      body: {},
    );
  }

  Future<void> cancelDoctorAppointment(int appointmentId) async {
    await delete('/Patient/appointments/doctor/$appointmentId');
  }

  Future<List<DoctorOptionModel>> getDoctorsForAppointments() async {
    return getList<DoctorOptionModel>(
      '/Patient/appointments/doctors',
      fromJson: (json) => DoctorOptionModel.fromJson(json),
    );
  }

  Future<List<DateTime>> getFreeSlotsForDoctor(
    String doctorId,
    DateTime date,
  ) async {
    return getListAny<DateTime>(
      '/Patient/appointments/free-slots',
      queryParameters: {
        'doctorId': doctorId,
        'date': date.toUtc().toIso8601String(),
      },
      fromJson: (json) => DateTime.parse(json.toString()).toLocal(),
    );
  }

  Future<List<DateTime>> getMyFreeSlotsAsDoctor(DateTime date) async {
    return getListAny<DateTime>(
      '/Patient/appointments/free-slots',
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
      '/Patient/appointments/book',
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

  Future<List<PatientParameterReadingModel>>
  getLatestParameterReadings() async {
    return getList<PatientParameterReadingModel>(
      '/Patient/me/parameters/latest',
      fromJson: (json) => PatientParameterReadingModel.fromJson(json),
    );
  }

  Future<List<PatientParameterReadingModel>> getParameterReadings(
    String parameterKey, {
    String period = 'week',
  }) async {
    return getList<PatientParameterReadingModel>(
      '/Patient/me/parameters/$parameterKey',
      queryParameters: {'period': period},
      fromJson: (json) => PatientParameterReadingModel.fromJson(json),
    );
  }

  Future<List<PatientParameterReadingModel>> getPatientParameterReadings(
    String patientId,
    String parameterKey, {
    String period = 'week',
  }) async {
    return getList<PatientParameterReadingModel>(
      '/Patient/$patientId/parameters/$parameterKey',
      queryParameters: {'period': period},
      fromJson: (json) => PatientParameterReadingModel.fromJson(json),
    );
  }

  Future<void> addParameterReading({
    required String parameterKey,
    required double value,
    double? secondaryValue,
    DateTime? recordedAt,
  }) async {
    await postVoid(
      '/Patient/me/parameters/$parameterKey',
      body: {
        'value': value,
        'secondaryValue': secondaryValue,
        'recordedAt': (recordedAt ?? DateTime.now()).toUtc().toIso8601String(),
      },
    );
  }

  Future<List<DateTime>> getAvailableAppointmentSlots(
    String patientId,
    DateTime date,
  ) async {
    return getListAny<DateTime>(
      '/Patient/$patientId/Appointment/AvailableSlots',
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
      '/Patient/$patientId/Appointment',
      body: {
        'appointmentDate': appointmentDate.toUtc().toIso8601String(),
        'appointmentType': appointmentType,
        'location': location,
        'notes': notes,
      },
    );
  }

  Future<PatientModel> togglePatientStatus(PatientModel patient) async {
    // Kreiramo request sa svim postojećim podacima, samo mijenjamo isActive
    final request = PatientInsertRequest(
      firstName: patient.firstName,
      lastName: patient.lastName,
      dateOfBirth: patient.dateOfBirth,
      address: patient.address,
      gender: patient.gender ?? 'O',
      emergencyContact: patient.emergencyContact,
      bloodType: patient.bloodType,
      email: patient.email,
      phoneNumber: patient.phoneNumber ?? '',
      userName: patient.email.split('@').first,
      isActive: !patient.isActive, // Toggle status
    );

    return updatePatient(patient.id, request);
  }
}
