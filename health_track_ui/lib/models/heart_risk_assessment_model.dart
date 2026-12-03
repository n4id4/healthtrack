class HeartRiskAssessmentModel {
  final double probability;
  final DateTime? bloodPressureRecordedAt;
  final DateTime? weightRecordedAt;
  final DateTime? heightRecordedAt;
  final String notice;
  final String band;
  final bool recommendationCreated;

  HeartRiskAssessmentModel({
    required this.probability,
    required this.bloodPressureRecordedAt,
    required this.weightRecordedAt,
    required this.heightRecordedAt,
    required this.notice,
    required this.band,
    required this.recommendationCreated,
  });

  static DateTime? _date(dynamic value) =>
      value == null ? null : DateTime.parse(value as String).toLocal();

  factory HeartRiskAssessmentModel.fromJson(Map<String, dynamic> json) {
    return HeartRiskAssessmentModel(
      probability: (json['probability'] as num).toDouble(),
      bloodPressureRecordedAt: _date(json['bloodPressureRecordedAt']),
      weightRecordedAt: _date(json['weightRecordedAt']),
      heightRecordedAt: _date(json['heightRecordedAt']),
      notice: json['notice'] as String,
      band: json['band'] as String,
      recommendationCreated: json['recommendationCreated'] as bool,
    );
  }
}