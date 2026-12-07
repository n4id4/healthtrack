import '../enums/disease_type.dart';

class TherapyModel {
  final int id;
  final String therapyName;
  final String? dosage;
  final String? instructions;
  final String? medicationInfo;
  final String? sideEffects;
  final String? frequency;
  final DateTime startDate;
  final DateTime? endDate;
  final bool isActive;
  final bool takenToday;
  final DiseaseType diseaseType;
  final String? reminderTitle;
  final String? reminderMessage;
  final String? reminderTime;
  final bool reminderEmailEnabled;
  final bool reminderEnabled;

  TherapyModel({
    required this.id,
    required this.therapyName,
    this.dosage,
    this.instructions,
    this.medicationInfo,
    this.sideEffects,
    this.frequency,
    required this.startDate,
    this.endDate,
    required this.isActive,
    this.takenToday = false,
    this.diseaseType = DiseaseType.other,
    this.reminderTitle,
    this.reminderMessage,
    this.reminderTime,
    this.reminderEmailEnabled = false,
    this.reminderEnabled = false,
  });

  String get displayName {
    final dose = dosage?.trim() ?? '';
    return dose.isEmpty ? therapyName : '$therapyName, $dose';
  }

  bool get hasReminder =>
      reminderEnabled ||
      (reminderTitle?.trim().isNotEmpty ?? false) ||
      (reminderMessage?.trim().isNotEmpty ?? false) ||
      (reminderTime?.trim().isNotEmpty ?? false);

  TherapyModel copyWith({
    bool? takenToday,
    String? reminderTitle,
    String? reminderMessage,
    String? reminderTime,
    bool? reminderEmailEnabled,
    bool? reminderEnabled,
  }) {
    return TherapyModel(
      id: id,
      therapyName: therapyName,
      dosage: dosage,
      instructions: instructions,
      medicationInfo: medicationInfo,
      sideEffects: sideEffects,
      frequency: frequency,
      startDate: startDate,
      endDate: endDate,
      isActive: isActive,
      takenToday: takenToday ?? this.takenToday,
      diseaseType: diseaseType,
      reminderTitle: reminderTitle ?? this.reminderTitle,
      reminderMessage: reminderMessage ?? this.reminderMessage,
      reminderTime: reminderTime ?? this.reminderTime,
      reminderEmailEnabled: reminderEmailEnabled ?? this.reminderEmailEnabled,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
    );
  }

  factory TherapyModel.fromJson(Map<String, dynamic> json) {
    return TherapyModel(
      id: json['id'] ?? 0,
      therapyName: json['therapyName'] ?? '',
      dosage: json['dosage'],
      instructions: json['instructions'],
      medicationInfo: json['medicationInfo'],
      sideEffects: json['sideEffects'],
      frequency: json['frequency'],
      startDate: DateTime.tryParse(json['startDate'] ?? '') ?? DateTime.now(),
      endDate: json['endDate'] != null
          ? DateTime.tryParse(json['endDate'].toString())
          : null,
      isActive: json['isActive'] ?? true,
      takenToday: json['takenToday'] ?? false,
      diseaseType: diseaseTypeFromJson(json['diseaseType']),
      reminderTitle: json['reminderTitle'],
      reminderMessage: json['reminderMessage'],
      reminderTime: json['reminderTime'],
      reminderEmailEnabled: json['reminderEmailEnabled'] ?? false,
      reminderEnabled: json['reminderEnabled'] ?? false,
    );
  }
}
