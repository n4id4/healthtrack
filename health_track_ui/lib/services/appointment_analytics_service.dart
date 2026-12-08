import 'base_api_service.dart';

class AppointmentAnalyticsItem {
  final DateTime date;
  final String status;
  const AppointmentAnalyticsItem(this.date, this.status);
}

class AppointmentAnalytics {
  final String department;
  final List<AppointmentAnalyticsItem> appointments;
  const AppointmentAnalytics(this.department, this.appointments);

  factory AppointmentAnalytics.fromJson(Map<String, dynamic> json) =>
      AppointmentAnalytics(
        json['department'] as String,
        (json['appointments'] as List<dynamic>).map((item) {
          final record = item as Map<String, dynamic>;
          return AppointmentAnalyticsItem(
            DateTime.parse(record['appointmentDate'] as String).toLocal(),
            record['status'] as String,
          );
        }).toList(),
      );
}

class AppointmentAnalyticsService extends BaseApiService {
  Future<AppointmentAnalytics> getAnalytics(DateTime from, DateTime to) =>
      get<AppointmentAnalytics>(
        '/appointment-analytics',
        queryParameters: {
          'from': from.toUtc().toIso8601String(),
          'to': to.toUtc().toIso8601String(),
        },
        fromJson: AppointmentAnalytics.fromJson,
      );
}
