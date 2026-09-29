import '../enums/disease_type.dart';

class TherapyModel {
  final int id;
  final String therapyName;
  final String? instructions;
  final String? frequency;
  final DateTime startDate;
  final DateTime? endDate;
  final bool isActive;
  final bool takenToday;
  final DiseaseType diseaseType;

  TherapyModel({
    required this.id,
    required this.therapyName,
    this.instructions,
    this.frequency,
    required this.startDate,
    this.endDate,
    required this.isActive,
    this.takenToday = false,
    this.diseaseType = DiseaseType.other,
  });

  factory TherapyModel.fromJson(Map<String, dynamic> json) {
    return TherapyModel(
      id: json['id'] ?? 0,
      therapyName: json['therapyName'] ?? '',
      instructions: json['instructions'],
      frequency: json['frequency'],
      startDate: DateTime.tryParse(json['startDate'] ?? '') ?? DateTime.now(),
      endDate: json['endDate'] != null
          ? DateTime.tryParse(json['endDate'].toString())
          : null,
      isActive: json['isActive'] ?? true,
      takenToday: json['takenToday'] ?? false,
      diseaseType: diseaseTypeFromJson(json['diseaseType']),
    );
  }
}
