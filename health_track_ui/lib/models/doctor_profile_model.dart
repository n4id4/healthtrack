class DoctorProfileModel {
  final String id;
  final String firstName;
  final String lastName;
  final DateTime dateOfBirth;
  final String? address;
  final String? phoneNumber;
  final String email;
  final String specialization;
  final String department;

  const DoctorProfileModel({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.dateOfBirth,
    required this.email,
    required this.specialization,
    required this.department,
    this.address,
    this.phoneNumber,
  });

  factory DoctorProfileModel.fromJson(Map<String, dynamic> json) {
    return DoctorProfileModel(
      id: json['doctorId']?.toString() ?? '',
      firstName: json['firstName'] ?? '',
      lastName: json['lastName'] ?? '',
      dateOfBirth: DateTime.parse(json['dateOfBirth']),
      address: json['address'],
      phoneNumber: json['phoneNumber'],
      email: json['email'] ?? '',
      specialization: json['specialization'] ?? '',
      department: json['department'] ?? '',
    );
  }
}
