using Application.Services.Patient;
using Domain.Entities;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace API.Services;

public class HeartRiskPatientDataService
{
    private readonly UserManager<User> _userManager;
    private readonly IPatientService _patientService;

    public HeartRiskPatientDataService(
        UserManager<User> userManager,
        IPatientService patientService)
    {
        _userManager = userManager;
        _patientService = patientService;
    }

    public async Task<HeartRiskPatientData?> GetAsync(string patientId)
    {
        if (string.IsNullOrWhiteSpace(patientId))
        {
            throw new ArgumentException(
                "Patient ID is required.",
                nameof(patientId)
            );
        }

        var patient = await _userManager.Users
            .OfType<Domain.Entities.Patient>()
            .AsNoTracking()
            .SingleOrDefaultAsync(p => p.Id == patientId);

        if (patient == null)
            return null;

        var readings = _patientService.GetLatestParameterReadings(patientId);

        return new HeartRiskPatientData
        {
            DateOfBirth = patient.DateOfBirth,
            Gender = patient.Gender,
            SystolicBloodPressure = readings.FirstOrDefault(
                r => r.ParameterKey == "blood_pressure_systolic"
            ),
            DiastolicBloodPressure = readings.FirstOrDefault(
                r => r.ParameterKey == "blood_pressure_diastolic"
            ),
            Weight = readings.FirstOrDefault(
                r => r.ParameterKey == "body_weight"
            ),
            Height = readings.FirstOrDefault(
                r => r.ParameterKey == "body_height"
            )
        };
    }
}