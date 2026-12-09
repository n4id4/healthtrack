import '../enums/disease_type.dart';
import '../models/therapy_model.dart';
import 'base_api_service.dart';

class TherapyService extends BaseApiService {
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
      '/Therapy/patients/$patientId',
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
    return getAllPages<TherapyModel>(
      '/Therapy/patients/$patientId',
      fromJson: (json) => TherapyModel.fromJson(json),
    );
  }

  Future<List<TherapyModel>> getMyTherapies() async {
    return getAllPages<TherapyModel>(
      '/Therapy/me',
      fromJson: (json) => TherapyModel.fromJson(json),
    );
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
      '/Therapy/me/$therapyId/reminder',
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
    await postVoid('/Therapy/me/$therapyId/taken', body: {'isTaken': isTaken});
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
      '/Therapy/patients/$patientId/$therapyId',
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
    await delete('/Therapy/patients/$patientId/$therapyId');
  }
}
