class MedicationModel {
  const MedicationModel({
    required this.id,
    required this.name,
    this.description,
    this.sideEffects,
    this.dosage,
    required this.isUsed,
  });

  final int id;
  final String name;
  final String? description;
  final String? sideEffects;
  final String? dosage;
  final bool isUsed;

  factory MedicationModel.fromJson(Map<String, dynamic> json) => MedicationModel(
    id: json['id'] as int,
    name: json['name'] as String,
    description: json['description'] as String?,
    sideEffects: json['sideEffects'] as String?,
    dosage: json['dosage'] as String?,
    isUsed: json['isUsed'] as bool,
  );
}
