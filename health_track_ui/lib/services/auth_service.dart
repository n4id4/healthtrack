import '../models/user_model.dart';
import '../models/login_request.dart';
import '../models/register_request.dart';
import 'base_api_service.dart';

class AuthService extends BaseApiService {
  Future<UserModel> login(LoginRequest request) async {
    return await post<UserModel>(
      '/Auth/login',
      body: request.toJson(),
      fromJson: (json) => UserModel.fromJson(json),
      requiresAuth: false,
    );
  }

  Future<UserModel> register(RegisterRequest request) async {
    return await post<UserModel>(
      '/Auth/register',
      body: request.toJson(),
      fromJson: (json) => UserModel.fromJson(json),
      requiresAuth: false,
    );
  }

  Future<void> logout() async {
    // Ovdje možete dodati poziv backend-u ako imate logout endpoint
    // Za sada samo čistimo lokalno stanje
    return;
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await postVoid(
      '/Auth/change-password',
      body: {'currentPassword': currentPassword, 'newPassword': newPassword},
    );
  }

  Future<void> requestPasswordChangeCode() async {
    await postVoid('/Auth/change-password/request-code', body: {});
  }

  Future<void> confirmPasswordChange({
    required String code,
    required String newPassword,
  }) async {
    await postVoid(
      '/Auth/change-password/confirm',
      body: {'code': code, 'newPassword': newPassword},
    );
  }

  Future<void> requestPasswordReset(String email) async {
    await postVoid(
      '/Auth/forgot-password',
      body: {'email': email},
      requiresAuth: false,
    );
  }

  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await postVoid(
      '/Auth/reset-password',
      body: {'email': email, 'code': code, 'newPassword': newPassword},
      requiresAuth: false,
    );
  }
}
