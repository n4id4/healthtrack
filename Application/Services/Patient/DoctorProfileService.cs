using Application.DTOs;
using Application.DTOs.Models;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace Application.Services.Patient
{
    public class DoctorProfileService : IDoctorProfileService
    {
        private readonly UserManager<User> _userManager;

        public DoctorProfileService(UserManager<User> userManager)
        {
            _userManager = userManager;
        }

        public DoctorProfileModel? GetDoctorProfile(string doctorId)
        {
            var doctor = _userManager.Users.OfType<Domain.Entities.Doctor>()
                .FirstOrDefault(d => d.Id == doctorId);

            return doctor == null ? null : MapDoctorProfile(doctor);
        }

        public DoctorProfileModel UpdateDoctorProfile(
            string doctorId,
            DoctorProfileUpdateRequest request)
        {
            var doctor = _userManager.Users.OfType<Domain.Entities.Doctor>()
                .FirstOrDefault(d => d.Id == doctorId);
            if (doctor == null)
                throw new KeyNotFoundException($"Doctor with id {doctorId} not found");

            doctor.FirstName = request.FirstName.Trim();
            doctor.LastName = request.LastName.Trim();
            doctor.DateOfBirth = request.DateOfBirth;
            doctor.Address = request.Address?.Trim();
            doctor.PhoneNumber = request.PhoneNumber?.Trim();
            doctor.Specialization = request.Specialization.Trim();
            doctor.Department = request.Department.Trim();
            doctor.UpdatedAt = DateTime.UtcNow;

            var result = _userManager.UpdateAsync(doctor).GetAwaiter().GetResult();
            if (!result.Succeeded)
            {
                var errors = string.Join(", ", result.Errors.Select(e => e.Description));
                throw new Exception($"Failed to update doctor profile: {errors}");
            }

            return MapDoctorProfile(doctor);
        }

        private static DoctorProfileModel MapDoctorProfile(Domain.Entities.Doctor doctor)
        {
            return new DoctorProfileModel
            {
                DoctorId = doctor.Id,
                FirstName = doctor.FirstName,
                LastName = doctor.LastName,
                DateOfBirth = doctor.DateOfBirth,
                Address = doctor.Address,
                PhoneNumber = doctor.PhoneNumber,
                Email = doctor.Email ?? string.Empty,
                Specialization = doctor.Specialization,
                Department = doctor.Department
            };
        }

    }
}
