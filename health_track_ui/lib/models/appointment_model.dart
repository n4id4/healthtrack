class AppointmentModel {
  final int id;
  final DateTime appointmentDate;
  final String appointmentType;
  final String status;
  final String? location;
  final String? notes;
  final String? doctorName;
  final String? patientName;

  AppointmentModel({
    required this.id,
    required this.appointmentDate,
    required this.appointmentType,
    required this.status,
    this.location,
    this.notes,
    this.doctorName,
    this.patientName,
  });

  factory AppointmentModel.fromJson(Map<String, dynamic> json) {
    return AppointmentModel(
      id: json['id'] ?? 0,
      appointmentDate:
          (DateTime.tryParse(json['appointmentDate'] ?? '') ?? DateTime.now())
              .toLocal(),
      appointmentType: json['appointmentType'] ?? 'Kontrola',
      status: json['status'] ?? 'Zakazano',
      location: json['location'],
      notes: json['notes'],
      doctorName: json['doctorName'],
      patientName: json['patientName'],
    );
  }
}
