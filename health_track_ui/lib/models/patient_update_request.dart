class PatientUpdateRequest {
  final String firstName;
  final String lastName;
  final DateTime dateOfBirth;
  final String? address;
  final String gender;
  final String? emergencyContact;
  final String? bloodType;
  final String phoneNumber;
  final bool isActive;

  const PatientUpdateRequest({
    required this.firstName,
    required this.lastName,
    required this.dateOfBirth,
    this.address,
    required this.gender,
    this.emergencyContact,
    this.bloodType,
    required this.phoneNumber,
    required this.isActive,
  });

  Map<String, dynamic> toJson() => {
    'firstName': firstName,
    'lastName': lastName,
    'dateOfBirth': dateOfBirth.toIso8601String(),
    'address': address,
    'gender': gender,
    'emergencyContact': emergencyContact,
    'bloodType': bloodType,
    'phoneNumber': phoneNumber,
    'isActive': isActive,
  };
}
