using Application.DTOs;
using Application.DTOs.Models;

namespace Application.Services.Patient
{
    public interface IAppointmentService
    {
        PagedResult<AppointmentModel> GetAppointments(string patientId, int page = 0, int pageSize = 100);
        void AddAppointment(string patientId, string doctorId, AppointmentInsertRequest request);
        void BookAppointment(string userId, string role, AppointmentBookRequest request);
        List<DateTime> GetAvailableAppointmentSlots(string patientId, string doctorId, DateTime date);
        PagedResult<AppointmentModel> GetDoctorAppointments(string doctorId, DateTime from, DateTime to, int page = 0, int pageSize = 100);
        PagedResult<DoctorLookupModel> GetDoctorsForAppointments(int page = 0, int pageSize = 100);
        List<DateTime> GetAvailableAppointmentSlotsForDoctor(string doctorId, DateTime date);
        void CancelDoctorAppointment(string doctorId, int appointmentId);
        void CancelMyAppointment(string patientId, int appointmentId);
    }
}
