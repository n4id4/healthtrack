import '../models/patient_parameter_reading_model.dart';
import 'base_api_service.dart';

class PatientParameterService extends BaseApiService {
  Future<List<PatientParameterReadingModel>>
  getLatestParameterReadings() async {
    return getList<PatientParameterReadingModel>(
      '/PatientParameter/me/latest',
      fromJson: (json) => PatientParameterReadingModel.fromJson(json),
    );
  }

  Future<List<PatientParameterReadingModel>> getParameterReadings(
    String parameterKey, {
    String period = 'week',
  }) async {
    return getList<PatientParameterReadingModel>(
      '/PatientParameter/me/$parameterKey',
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
      '/PatientParameter/patients/$patientId/$parameterKey',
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
      '/PatientParameter/me/$parameterKey',
      body: {
        'value': value,
        'secondaryValue': secondaryValue,
        'recordedAt': (recordedAt ?? DateTime.now()).toUtc().toIso8601String(),
      },
    );
  }
}
