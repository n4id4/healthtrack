class DoctorOptionModel {
  final String doctorId;
  final String fullName;
  final String? specialization;

  DoctorOptionModel({
    required this.doctorId,
    required this.fullName,
    this.specialization,
  });

  factory DoctorOptionModel.fromJson(Map<String, dynamic> json) {
    return DoctorOptionModel(
      doctorId: json['doctorId'] ?? '',
      fullName: json['fullName'] ?? '',
      specialization: json['specialization'],
    );
  }
}
