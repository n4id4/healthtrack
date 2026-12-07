using Application.DTOs;
using Application.DTOs.Models;

namespace Application.Services.Patient
{
    public interface IDiagnosisService
    {
        void AddDiagnosis(string patientId, DiagnosisInsertRequest request);
        List<DiagnosisModel> GetDiagnoses(string patientId);
        void SetDiagnosisActive(string patientId, int diagnosisId, bool isActive);
    }
}
