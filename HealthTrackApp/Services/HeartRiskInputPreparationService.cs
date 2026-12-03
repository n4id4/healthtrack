using Application.DTOs.Models;
using HealthTrack.ML;

namespace API.Services;

public class HeartRiskInputPreparationService
{
    public HeartRiskInputPreparationResult Prepare(
        HeartRiskPatientData patient,
        DateTime nowUtc)
    {
        ArgumentNullException.ThrowIfNull(patient);

        var result = new HeartRiskInputPreparationResult();

        var systolic = patient.SystolicBloodPressure;
        var diastolic = patient.DiastolicBloodPressure;
        var weight = patient.Weight;
        var height = patient.Height;

        ValidateReading(systolic, "Systolic blood pressure", nowUtc, result.Errors);
        ValidateReading(diastolic, "Diastolic blood pressure", nowUtc, result.Errors);
        ValidateReading(weight, "Weight", nowUtc, result.Errors);
        ValidateReading(height, "Height", nowUtc, result.Errors);

        // Both pressure values must come from the same recorded measurement.
        if (systolic != null && diastolic != null &&
            systolic.RecordedAt != diastolic.RecordedAt)
            result.Errors.Add(
                "Systolic and diastolic pressure are from different measurements."
            );

        var gender = HeartRiskInputCalculator.MapGenderToModel(patient.Gender);

        if (!gender.HasValue)
            result.Errors.Add(
                "The profile gender cannot be mapped to this model."
            );

        var dateOfBirth = DateOnly.FromDateTime(patient.DateOfBirth);
        var today = DateOnly.FromDateTime(nowUtc);

        int? age = null;

        if (dateOfBirth > today)
            result.Errors.Add("Date of birth cannot be in the future.");
        else
        {
            age = HeartRiskInputCalculator.CalculateAge(dateOfBirth, today);

            // The chosen training dataset contains ages from 32 to 70.
            if (age < 32 || age > 70)
                result.Errors.Add(
                    "The patient's age is outside the training dataset range."
                );
        }

        if (result.Errors.Count > 0)
            return result;

        decimal bmi = HeartRiskInputCalculator.CalculateBmi(
            weight!.Value,
            height!.Value
        );

        result.Input = new HeartRiskModelInput
        {
            Male = gender!.Value,
            Age = age!.Value,
            SystolicBloodPressure = (float)systolic!.Value,
            DiastolicBloodPressure = (float)diastolic!.Value,
            Bmi = (float)bmi
        };

        return result;
    }

    private static void ValidateReading(
        PatientParameterReadingModel? reading,
        string name,
        DateTime nowUtc,
        List<string> errors)
    {
        if (reading == null)
        {
            errors.Add($"{name} is missing.");
            return;
        }

        if (reading.Value <= 0)
            errors.Add($"{name} must be greater than zero.");

        if (reading.RecordedAt > nowUtc)
            errors.Add($"{name} has a future recording date.");
    }
}