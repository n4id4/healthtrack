using Application.DTOs;
using Application.DTOs.Models;

namespace Application.Services.Patient
{
    public interface ITherapyService
    {
        void AddTherapy(string patientId, TherapyInsertRequest request);
        PagedResult<TherapyModel> GetTherapies(string patientId, int page = 0, int pageSize = 100);
        TherapyModel UpdateTherapy(string patientId, int therapyId, TherapyUpdateRequest request);
        void DeleteTherapy(string patientId, int therapyId);
        PagedResult<PatientTherapyModel> GetMyTherapies(string patientId, int page = 0, int pageSize = 100);
        void MarkTherapyTaken(string patientId, int therapyId, TherapyTakenRequest request);
        void UpdateMyTherapyReminder(string patientId, int therapyId, TherapyReminderRequest request);
    }
}
