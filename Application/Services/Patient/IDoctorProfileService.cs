using Application.DTOs;
using Application.DTOs.Models;

namespace Application.Services.Patient
{
    public interface IDoctorProfileService
    {
        DoctorProfileModel? GetDoctorProfile(string doctorId);
        DoctorProfileModel UpdateDoctorProfile(string doctorId, DoctorProfileUpdateRequest request);
    }
}
