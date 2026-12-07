using Application.DTOs;
using Application.DTOs.Models;

namespace Application.Services.Patient
{
    public interface ITherapyService
    {
        void AddTherapy(string patientId, TherapyInsertRequest request);
        List<TherapyModel> GetTherapies(string patientId);
        TherapyModel UpdateTherapy(string patientId, int therapyId, TherapyUpdateRequest request);
        void DeleteTherapy(string patientId, int therapyId);
        List<PatientTherapyModel> GetMyTherapies(string patientId);
        void MarkTherapyTaken(string patientId, int therapyId, TherapyTakenRequest request);
        void UpdateMyTherapyReminder(string patientId, int therapyId, TherapyReminderRequest request);
    }
}
