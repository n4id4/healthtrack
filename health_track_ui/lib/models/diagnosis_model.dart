class DiagnosisModel {
  final int id;
  final String diagnosisName;
  final String? description;
  final DateTime diagnosedDate;
  final bool isActive;

  DiagnosisModel({
    required this.id,
    required this.diagnosisName,
    this.description,
    required this.diagnosedDate,
    required this.isActive,
  });

  factory DiagnosisModel.fromJson(Map<String, dynamic> json) {
    return DiagnosisModel(
      id: json['id'] ?? 0,
      diagnosisName: json['diagnosisName'] ?? '',
      description: json['description'],
      diagnosedDate: DateTime.parse(json['diagnosedDate']),
      isActive: json['isActive'] ?? true,
    );
  }
}
