using Application.DTOs;
using Application.DTOs.Models;

namespace Application.Services.Patient
{
    public interface IAppointmentService
    {
        List<AppointmentModel> GetAppointments(string patientId);
        void AddAppointment(string patientId, string doctorId, AppointmentInsertRequest request);
        void BookAppointment(string userId, string role, AppointmentBookRequest request);
        List<DateTime> GetAvailableAppointmentSlots(string patientId, string doctorId, DateTime date);
        List<AppointmentModel> GetDoctorAppointments(string doctorId, DateTime from, DateTime to);
        List<DoctorLookupModel> GetDoctorsForAppointments();
        List<DateTime> GetAvailableAppointmentSlotsForDoctor(string doctorId, DateTime date);
        void CancelDoctorAppointment(string doctorId, int appointmentId);
        void CancelMyAppointment(string patientId, int appointmentId);
    }
}
