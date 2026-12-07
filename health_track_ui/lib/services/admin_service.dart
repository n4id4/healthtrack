import '../models/admin_user_model.dart';
import 'base_api_service.dart';

class AdminService extends BaseApiService {
  Future<List<AdminUserModel>> getUsers({String? role, String? search}) {
    final query = <String, String>{};
    if (role != null && role.isNotEmpty) query['role'] = role;
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    return getList<AdminUserModel>(
      '/Admin/users',
      queryParameters: query.isEmpty ? null : query,
      fromJson: AdminUserModel.fromJson,
    );
  }

  Future<AdminUserModel> createUser(Map<String, dynamic> body) {
    return post<AdminUserModel>(
      '/Admin/users',
      body: body,
      fromJson: AdminUserModel.fromJson,
    );
  }

  Future<AdminUserModel> updateUser(String id, Map<String, dynamic> body) {
    return put<AdminUserModel>(
      '/Admin/users/$id',
      body: body,
      fromJson: AdminUserModel.fromJson,
    );
  }

  Future<void> deactivateUser(String id) => delete('/Admin/users/$id');
}
