class PatientParameterReadingModel {
  final String parameterKey;
  final double value;
  final DateTime recordedAt;

  const PatientParameterReadingModel({
    required this.parameterKey,
    required this.value,
    required this.recordedAt,
  });

  factory PatientParameterReadingModel.fromJson(Map<String, dynamic> json) {
    return PatientParameterReadingModel(
      parameterKey: (json['parameterKey'] ?? '').toString(),
      value: (json['value'] as num?)?.toDouble() ?? 0,
      recordedAt: DateTime.parse(json['recordedAt'].toString()).toLocal(),
    );
  }
}
