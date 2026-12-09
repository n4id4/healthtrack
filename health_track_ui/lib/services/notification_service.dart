import '../models/notification_model.dart';
import 'base_api_service.dart';

class NotificationService extends BaseApiService {
  Future<bool> getPatientPreference() => get<bool>(
    '/Notification/patient/preference',
    fromJson: (json) => json['enabled'] as bool,
  );

  Future<bool> setPatientPreference(bool enabled) => put<bool>(
    '/Notification/patient/preference',
    body: {'enabled': enabled},
    fromJson: (json) => json['enabled'] as bool,
  );

  Future<List<NotificationModel>> getPatientNotifications({
    int take = 50,
  }) async {
    return getAllPages<NotificationModel>(
      '/Notification/patient',
      pageSize: take,
      fromJson: (json) => NotificationModel.fromJson(json),
    );
  }

  Future<void> deletePatientNotification(int notificationId) async {
    await delete('/Notification/patient/$notificationId');
  }

  Future<void> markPatientNotificationAsRead(int notificationId) async {
    await patchVoid('/Notification/patient/$notificationId/read', body: {});
  }

  Future<List<NotificationModel>> getDoctorNotifications({
    int take = 10,
  }) async {
    return getAllPages<NotificationModel>(
      '/Notification/doctor',
      pageSize: take,
      fromJson: (json) => NotificationModel.fromJson(json),
    );
  }

  Future<List<NotificationModel>> getRecentDoctorNotifications({
    int take = 50,
  }) {
    if (take < 1 || take > 100) {
      throw ArgumentError.value(take, 'take', 'Must be between 1 and 100');
    }
    return get<List<NotificationModel>>(
      '/Notification/doctor',
      queryParameters: {'page': '0', 'pageSize': '$take'},
      fromJson: (json) => (json['resultList'] as List)
          .map((item) => NotificationModel.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<void> markDoctorNotificationAsRead(int notificationId) async {
    await patchVoid('/Notification/doctor/$notificationId/read', body: {});
  }
}
