using Application.DTOs.Models;
namespace API.Services;

public class HeartRiskPatientData
{
    public DateTime DateOfBirth { get; set; }
    public string Gender { get; set; } = string.Empty;
    public PatientParameterReadingModel? SystolicBloodPressure { get; set; }
    public PatientParameterReadingModel? DiastolicBloodPressure { get; set; }
    public PatientParameterReadingModel? Weight { get; set; }
    public PatientParameterReadingModel? Height { get; set; }
} 