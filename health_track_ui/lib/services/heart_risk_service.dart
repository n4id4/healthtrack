import '../models/heart_risk_assessment_model.dart';
import 'base_api_service.dart';

class HeartRiskService extends BaseApiService {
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
}
