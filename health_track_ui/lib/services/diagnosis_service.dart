import '../models/diagnosis_model.dart';
import 'base_api_service.dart';

class DiagnosisService extends BaseApiService {
  Future<void> addDiagnosis(
    String patientId,
    String diagnosisText, {
    String? description,
    DateTime? diagnosedDate,
    bool isActive = true,
  }) async {
    await postVoid(
      '/Diagnosis/patients/$patientId',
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
      '/Diagnosis/patients/$patientId/$diagnosisId/status',
      body: {'isActive': isActive},
    );
  }

  Future<List<DiagnosisModel>> getDiagnoses(String patientId) async {
    return getAllPages<DiagnosisModel>(
      '/Diagnosis/patients/$patientId',
      fromJson: (json) => DiagnosisModel.fromJson(json),
    );
  }
}
