class TherapyModel {
  final int id;
  final String therapyName;
  final String? instructions;
  final DateTime startDate;
  final bool isActive;

  TherapyModel({
    required this.id,
    required this.therapyName,
    this.instructions,
    required this.startDate,
    required this.isActive,
  });

  factory TherapyModel.fromJson(Map<String, dynamic> json) {
    return TherapyModel(
      id: json['id'] ?? 0,
      therapyName: json['therapyName'] ?? '',
      instructions: json['instructions'],
      startDate: DateTime.tryParse(json['startDate'] ?? '') ?? DateTime.now(),
      isActive: json['isActive'] ?? true,
    );
  }
}
