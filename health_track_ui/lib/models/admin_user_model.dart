class AdminUserModel {
  final String id;
  final String email;
  final String firstName;
  final String lastName;
  final String role;
  final DateTime? dateOfBirth;
  final String? address;
  final String? phoneNumber;
  final bool isActive;
  final String? gender;
  final String? emergencyContact;
  final String? bloodType;
  final String? specialization;
  final String? department;

  AdminUserModel({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.role,
    this.dateOfBirth,
    this.address,
    this.phoneNumber,
    this.isActive = true,
    this.gender,
    this.emergencyContact,
    this.bloodType,
    this.specialization,
    this.department,
  });

  String get fullName => '$firstName $lastName'.trim();

  factory AdminUserModel.fromJson(Map<String, dynamic> json) {
    return AdminUserModel(
      id: json['id']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      firstName: json['firstName']?.toString() ?? '',
      lastName: json['lastName']?.toString() ?? '',
      role: json['role']?.toString() ?? '',
      dateOfBirth: DateTime.tryParse(json['dateOfBirth']?.toString() ?? ''),
      address: json['address'] as String?,
      phoneNumber: json['phoneNumber'] as String?,
      isActive: json['isActive'] as bool? ?? true,
      gender: json['gender'] as String?,
      emergencyContact: json['emergencyContact'] as String?,
      bloodType: json['bloodType'] as String?,
      specialization: json['specialization'] as String?,
      department: json['department'] as String?,
    );
  }
}
