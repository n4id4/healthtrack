import '../models/patient_model.dart';
import '../models/doctor_profile_model.dart';
import '../models/doctor_profile_update_request.dart';
import '../models/patient_update_request.dart';
import '../models/patient_insert_request.dart';
import '../models/diagnosis_model.dart';
import '../models/therapy_model.dart';
import '../models/journal_entry_model.dart';
import '../enums/disease_type.dart';
import '../models/appointment_model.dart';
import '../models/doctor_option_model.dart';
import '../models/notification_model.dart';
import '../models/heart_risk_assessment_model.dart';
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

  Future<PatientModel> getMyProfile() async {
    return get<PatientModel>(
      '/Patient/me/profile',
      fromJson: (json) => PatientModel.fromJson(json),
    );
  }

  Future<PatientModel> updateMyProfile(PatientUpdateRequest request) async {
    return put<PatientModel>(
      '/Patient/me/profile',
      body: request.toJson(),
      fromJson: (json) => PatientModel.fromJson(json),
    );
  }

  Future<DoctorProfileModel> getMyDoctorProfile() async {
    return get<DoctorProfileModel>(
      '/Patient/me/doctor-profile',
      fromJson: DoctorProfileModel.fromJson,
    );
  }

  Future<DoctorProfileModel> updateMyDoctorProfile(
    DoctorProfileUpdateRequest request,
  ) async {
    return put<DoctorProfileModel>(
      '/Patient/me/doctor-profile',
      body: request.toJson(),
      fromJson: DoctorProfileModel.fromJson,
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

  Future<void> addDiagnosis(
    String patientId,
    String diagnosisText, {
    String? description,
    DateTime? diagnosedDate,
    bool isActive = true,
  }) async {
    await postVoid(
      '/Patient/$patientId/Diagnosis',
      body: {
        'diagnosisName': diagnosisText,
        'description': description,
        'diagnosedDate': diagnosedDate?.toUtc().toIso8601String(),
        'isActive': isActive,
      },
    );
  }

  Future<void> setDiagnosisActive(
    String patientId,
    int diagnosisId,
    bool isActive,
  ) async {
    await patchVoid(
      '/Patient/$patientId/Diagnosis/$diagnosisId/status',
      body: {'isActive': isActive},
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
    String? dosage,
    String? instructions,
    String? medicationInfo,
    String? sideEffects,
    String? frequency,
    DateTime? endDate,
    String? reminderTitle,
    String? reminderMessage,
    String? reminderTime,
    bool reminderEmailEnabled = false,
  }) async {
    await postVoid(
      '/Patient/$patientId/Therapy',
      body: {
        'therapyName': therapyText,
        'diseaseType': diseaseTypeToApiValue(diseaseType),
        'dosage': dosage,
        'instructions': instructions,
        'medicationInfo': medicationInfo,
        'sideEffects': sideEffects,
        'frequency': frequency,
        'endDate': endDate?.toUtc().toIso8601String(),
        'reminderTitle': reminderTitle,
        'reminderMessage': reminderMessage,
        'reminderTime': reminderTime,
        'reminderEmailEnabled': reminderEmailEnabled,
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

  Future<List<NotificationModel>> getPatientNotifications({
    int take = 50,
  }) async {
    return getList<NotificationModel>(
      '/Patient/me/patient-notifications',
      queryParameters: {'take': take.toString()},
      fromJson: (json) => NotificationModel.fromJson(json),
    );
  }

  Future<HeartRiskAssessmentModel> assessHeartRisk({
    required bool hasKnownCoronaryDisease,
  }) {
    return post<HeartRiskAssessmentModel>(
      '/heart-risk/assessment',
      body: {'hasKnownCoronaryDisease': hasKnownCoronaryDisease},
      fromJson: HeartRiskAssessmentModel.fromJson,
    );
  }

  Future<bool> getHeartRiskEmailEnabled() {
    return get<bool>(
      '/heart-risk/email-preference',
      fromJson: (json) => json['enabled'] as bool,
    );
  }

  Future<void> setHeartRiskEmailEnabled(bool enabled) {
    return putVoid('/heart-risk/email-preference', body: {'enabled': enabled});
  }

  Future<void> deletePatientNotification(int notificationId) async {
    await delete('/Patient/me/patient-notifications/$notificationId');
  }

  Future<void> markPatientNotificationAsRead(int notificationId) async {
    await patchVoid(
      '/Patient/me/patient-notifications/$notificationId/read',
      body: {},
    );
  }

  Future<List<JournalEntryModel>> getMyJournal(DateTime date) async {
    final day = DateTime(date.year, date.month, date.day);
    return getList<JournalEntryModel>(
      '/Patient/me/journal?date=${day.toIso8601String()}',
      fromJson: (json) => JournalEntryModel.fromJson(json),
    );
  }

  Future<void> addMyJournalEntry(String category, String content) async {
    await postVoid(
      '/Patient/me/journal',
      body: {'category': category, 'content': content},
    );
  }

  Future<void> deleteMyJournalEntry(int entryId) async {
    await delete('/Patient/me/journal/$entryId');
  }

  Future<void> updateMyTherapyReminder(
    int therapyId, {
    required bool enabled,
    String? title,
    String? message,
    String? time,
    required bool emailEnabled,
  }) async {
    await putVoid(
      '/Patient/me/therapies/$therapyId/reminder',
      body: {
        'enabled': enabled,
        'title': title,
        'message': message,
        'time': time,
        'emailEnabled': emailEnabled,
      },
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
    String? dosage,
    String? instructions,
    String? medicationInfo,
    String? sideEffects,
    String? frequency,
    DateTime? startDate,
    DateTime? endDate,
    bool isActive = true,
    String? reminderTitle,
    String? reminderMessage,
    String? reminderTime,
    bool reminderEmailEnabled = false,
  }) async {
    return put<TherapyModel>(
      '/Patient/$patientId/Therapy/$therapyId',
      body: {
        'therapyName': therapyName,
        'diseaseType': diseaseTypeToApiValue(diseaseType),
        'dosage': dosage,
        'instructions': instructions,
        'medicationInfo': medicationInfo,
        'sideEffects': sideEffects,
        'frequency': frequency,
        'startDate': startDate?.toUtc().toIso8601String(),
        'endDate': endDate?.toUtc().toIso8601String(),
        'isActive': isActive,
        'reminderTitle': reminderTitle,
        'reminderMessage': reminderMessage,
        'reminderTime': reminderTime,
        'reminderEmailEnabled': reminderEmailEnabled,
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

  Future<List<NotificationModel>> getDoctorNotifications({
    int take = 10,
  }) async {
    return getList<NotificationModel>(
      '/Patient/me/notifications',
      queryParameters: {'take': take.toString()},
      fromJson: (json) => NotificationModel.fromJson(json),
    );
  }

  Future<void> markDoctorNotificationAsRead(int notificationId) async {
    await patchVoid('/Patient/me/notifications/$notificationId/read', body: {});
  }

  Future<void> cancelDoctorAppointment(int appointmentId) async {
    await delete('/Patient/appointments/doctor/$appointmentId');
  }

  Future<void> sendAppointmentReminder(
    int appointmentId, {
    String? message,
    required bool sendEmail,
  }) async {
    await postVoid(
      '/AppointmentReminders/$appointmentId',
      body: {'message': message?.trim(), 'sendEmail': sendEmail},
    );
  }

  Future<void> cancelMyAppointment(int appointmentId) async {
    await delete('/Patient/appointments/$appointmentId');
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
