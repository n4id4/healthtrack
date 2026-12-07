using Application.DTOs;
using Application.DTOs.Models;

namespace Application.Services.Patient
{
    public interface IPatientParameterService
    {
        List<PatientParameterReadingModel> GetLatestParameterReadings(string patientId);
        List<PatientParameterReadingModel> GetParameterReadings(string patientId, string parameterKey, int days);
        List<PatientParameterReadingModel> GetParameterReadings(string patientId, string parameterKey, string? period);
        void AddParameterReading(string patientId, string parameterKey, ParameterReadingInsertRequest request);
    }
}
