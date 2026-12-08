import 'package:flutter_test/flutter_test.dart';
import 'package:health_track_ui/services/notification_service.dart';

class RecordingNotificationService extends NotificationService {
  String? endpoint;
  Map<String, String>? queryParameters;
  Map<String, dynamic>? body;
  bool? requiresAuth;

  @override
  Future<List<T>> getList<T>(
    String endpoint, {
    Map<String, String>? queryParameters,
    required T Function(Map<String, dynamic>) fromJson,
  }) async {
    this.endpoint = endpoint;
    this.queryParameters = queryParameters;
    return [
      fromJson({
        'id': 42,
        'userId': 'patient-1',
        'title': 'Doktor je otkazao termin',
        'message': 'Doktor',
        'type': 'Reminder',
        'isRead': false,
        'sendEmail': false,
        'createdAt': '2026-12-07T10:00:00Z',
        'readAt': '2026-12-07T11:00:00Z',
      }),
    ];
  }

  @override
  Future<void> patchVoid(
    String endpoint, {
    required Map<String, dynamic> body,
    bool requiresAuth = true,
  }) async {
    this.endpoint = endpoint;
    this.body = body;
    this.requiresAuth = requiresAuth;
  }

  @override
  Future<void> delete(String endpoint) async {
    this.endpoint = endpoint;
  }
}

void main() {
  test(
    'loads and maps patient notifications with default and custom limits',
    () async {
      final service = RecordingNotificationService();
      final notifications = await service.getPatientNotifications();

      expect(service.endpoint, '/Notification/patient');
      expect(service.queryParameters, {'take': '50'});
      final notification = notifications.single;
      expect(notification.id, 42);
      expect(notification.userId, 'patient-1');
      expect(notification.title, 'Doktor je otkazao termin');
      expect(notification.message, 'Doktor');
      expect(notification.type, 'Reminder');
      expect(notification.isRead, isFalse);
      expect(notification.sendEmail, isFalse);
      expect(notification.createdAt.toUtc(), DateTime.utc(2026, 12, 7, 10));
      expect(notification.readAt!.toUtc(), DateTime.utc(2026, 12, 7, 11));

      await service.getPatientNotifications(take: 7);
      expect(service.queryParameters, {'take': '7'});
    },
  );

  test('loads doctor notifications with default and custom limits', () async {
    final service = RecordingNotificationService();
    final notifications = await service.getDoctorNotifications();

    expect(service.endpoint, '/Notification/doctor');
    expect(service.queryParameters, {'take': '10'});
    expect(notifications.single.id, 42);
    expect(notifications.single.title, 'Doktor je otkazao termin');

    await service.getDoctorNotifications(take: 50);
    expect(service.queryParameters, {'take': '50'});
  });

  test('marks patient and doctor notifications as read', () async {
    final service = RecordingNotificationService();
    await service.markPatientNotificationAsRead(42);
    expect(service.endpoint, '/Notification/patient/42/read');
    expect(service.body, isEmpty);
    expect(service.requiresAuth, isTrue);

    await service.markDoctorNotificationAsRead(43);
    expect(service.endpoint, '/Notification/doctor/43/read');
    expect(service.body, isEmpty);
    expect(service.requiresAuth, isTrue);
  });

  test('deletes the selected patient notification', () async {
    final service = RecordingNotificationService();
    await service.deletePatientNotification(42);
    expect(service.endpoint, '/Notification/patient/42');
  });
}
