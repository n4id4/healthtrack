using API.Services;
using Application.DTOs.Models;
using Xunit;

namespace HealthTrack.Tests;

public class HeartRiskInputPreparationTests
{
    private static readonly DateTime Now =
        new(2026, 12, 2, 12, 0, 0, DateTimeKind.Utc);

    private readonly HeartRiskInputPreparationService _service = new();

    private static PatientParameterReadingModel Reading(
        decimal value,
        DateTime recordedAt)
    {
        return new PatientParameterReadingModel
        {
            Value = value,
            RecordedAt = recordedAt
        };
    }

    private static HeartRiskPatientData ValidPatient()
    {
        var measurementDate = Now.AddDays(-1);

        return new HeartRiskPatientData
        {
            DateOfBirth = new DateTime(1976, 1, 1),
            Gender = "M",
            SystolicBloodPressure = Reading(130m, measurementDate),
            DiastolicBloodPressure = Reading(80m, measurementDate),
            Weight = Reading(70m, measurementDate),
            Height = Reading(175m, measurementDate)
        };
    }

    [Fact]
    public void Prepare_ValidPatient_ReturnsModelInput()
    {
        var result = _service.Prepare(ValidPatient(), Now);

        Assert.Empty(result.Errors);
        Assert.NotNull(result.Input);
        Assert.Equal(1f, result.Input.Male);
        Assert.Equal(50f, result.Input.Age);
        Assert.Equal(130f, result.Input.SystolicBloodPressure);
        Assert.Equal(80f, result.Input.DiastolicBloodPressure);
        Assert.InRange(result.Input.Bmi, 22.85f, 22.87f);
    }

    [Fact]
    public void Prepare_MissingWeight_ReturnsError()
    {
        var patient = ValidPatient();
        patient.Weight = null;

        var result = _service.Prepare(patient, Now);

        Assert.Null(result.Input);
        Assert.Contains("Weight is missing.", result.Errors);
    }

    [Fact]
    public void Prepare_UnsupportedGender_ReturnsError()
    {
        var patient = ValidPatient();
        patient.Gender = "O";

        var result = _service.Prepare(patient, Now);

        Assert.Null(result.Input);
        Assert.Contains(
            "The profile gender cannot be mapped to this model.",
            result.Errors
        );
    }

    [Fact]
    public void Prepare_BloodPressureDatesDiffer_ReturnsError()
    {
        var patient = ValidPatient();
        patient.DiastolicBloodPressure!.RecordedAt = Now.AddDays(-2);

        var result = _service.Prepare(patient, Now);

        Assert.Null(result.Input);
        Assert.Contains(
            "Systolic and diastolic pressure are from different measurements.",
            result.Errors
        );
    }

    [Fact]
    public void Prepare_FutureReading_ReturnsError()
    {
        var patient = ValidPatient();
        patient.Weight!.RecordedAt = Now.AddDays(1);

        var result = _service.Prepare(patient, Now);

        Assert.Null(result.Input);
        Assert.Contains("Weight has a future recording date.", result.Errors);
    }

    [Fact]
    public void Prepare_AgeOutsideDatasetRange_ReturnsError()
    {
        var patient = ValidPatient();
        patient.DateOfBirth = new DateTime(2000, 1, 1);

        var result = _service.Prepare(patient, Now);

        Assert.Null(result.Input);
        Assert.Contains(
            "The patient's age is outside the training dataset range.",
            result.Errors
        );
    }
}