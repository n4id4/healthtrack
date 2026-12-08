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
    return getList<NotificationModel>(
      '/Notification/patient',
      queryParameters: {'take': take.toString()},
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
    return getList<NotificationModel>(
      '/Notification/doctor',
      queryParameters: {'take': take.toString()},
      fromJson: (json) => NotificationModel.fromJson(json),
    );
  }

  Future<void> markDoctorNotificationAsRead(int notificationId) async {
    await patchVoid('/Notification/doctor/$notificationId/read', body: {});
  }
}
