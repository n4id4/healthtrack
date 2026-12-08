import '../models/doctor_profile_model.dart';
import '../models/doctor_profile_update_request.dart';
import 'base_api_service.dart';

class DoctorService extends BaseApiService {
  Future<DoctorProfileModel> getMyDoctorProfile() async {
    return get<DoctorProfileModel>(
      '/Doctor/me/profile',
      fromJson: DoctorProfileModel.fromJson,
    );
  }

  Future<DoctorProfileModel> updateMyDoctorProfile(
    DoctorProfileUpdateRequest request,
  ) async {
    return put<DoctorProfileModel>(
      '/Doctor/me/profile',
      body: request.toJson(),
      fromJson: DoctorProfileModel.fromJson,
    );
  }
}
