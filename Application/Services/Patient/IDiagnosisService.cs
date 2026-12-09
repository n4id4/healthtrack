using Application.DTOs;
using Application.DTOs.Models;

namespace Application.Services.Patient
{
    public interface IDiagnosisService
    {
        void AddDiagnosis(string patientId, DiagnosisInsertRequest request);
        PagedResult<DiagnosisModel> GetDiagnoses(string patientId, int page = 0, int pageSize = 100);
        void SetDiagnosisActive(string patientId, int diagnosisId, bool isActive);
    }
}
