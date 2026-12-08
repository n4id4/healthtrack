import '../models/medication_model.dart';
import 'base_api_service.dart';

class MedicationService extends BaseApiService {
  Future<List<MedicationModel>> getMedications({String? search}) =>
      getList<MedicationModel>(
        '/Medication',
        queryParameters: search == null ? null : {'search': search},
        fromJson: MedicationModel.fromJson,
      );

  Future<MedicationModel> createMedication(Map<String, dynamic> body) =>
      post<MedicationModel>('/Medication', body: body, fromJson: MedicationModel.fromJson);

  Future<MedicationModel> updateMedication(int id, Map<String, dynamic> body) =>
      put<MedicationModel>('/Medication/$id', body: body, fromJson: MedicationModel.fromJson);

  Future<void> deleteMedication(int id) => delete('/Medication/$id');
}
