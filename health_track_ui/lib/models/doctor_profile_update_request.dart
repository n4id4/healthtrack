class DoctorProfileUpdateRequest {
  final String firstName;
  final String lastName;
  final DateTime dateOfBirth;
  final String? address;
  final String? phoneNumber;
  final String specialization;
  final String department;

  const DoctorProfileUpdateRequest({
    required this.firstName,
    required this.lastName,
    required this.dateOfBirth,
    this.address,
    this.phoneNumber,
    required this.specialization,
    required this.department,
  });

  Map<String, dynamic> toJson() => {
    'firstName': firstName,
    'lastName': lastName,
    'dateOfBirth': dateOfBirth.toIso8601String(),
    'address': address,
    'phoneNumber': phoneNumber,
    'specialization': specialization,
    'department': department,
  };
}
