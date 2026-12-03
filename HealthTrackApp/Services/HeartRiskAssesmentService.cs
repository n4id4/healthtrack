namespace API.Services;

public class HeartRiskAssessmentService
{
    private readonly HeartRiskPatientDataService _patientDataService;
    private readonly HeartRiskInputPreparationService _inputPreparationService;
    private readonly HeartRiskPredictor _predictor;

    public HeartRiskAssessmentService(
        HeartRiskPatientDataService patientDataService,
        HeartRiskInputPreparationService inputPreparationService,
        HeartRiskPredictor predictor)
    {
        _patientDataService = patientDataService;
        _inputPreparationService = inputPreparationService;
        _predictor = predictor;
    }

    public async Task<HeartRiskAssessmentResult> AssessAsync(
    string patientId,
    bool? hasKnownCoronaryDisease)
    {
        var patientData = await _patientDataService.GetAsync(patientId);

        if (patientData == null)
        {
            return new HeartRiskAssessmentResult
            {
                PatientFound = false
            };
        }
        if (hasKnownCoronaryDisease != false)
        {
            return new HeartRiskAssessmentResult
            {
                PatientFound = true,
                Errors = new List<string>
        {
            hasKnownCoronaryDisease == true
                ? "This assessment is not intended for patients with known coronary heart disease."
                : "Confirm whether you have been told you have coronary heart disease before continuing."
        }
            };
        }
        var preparation = _inputPreparationService.Prepare(
            patientData,
            DateTime.UtcNow
        );

        var result = new HeartRiskAssessmentResult
        {
            PatientFound = true,
            Errors = preparation.Errors,
            BloodPressureRecordedAt =
                patientData.SystolicBloodPressure?.RecordedAt,
            WeightRecordedAt = patientData.Weight?.RecordedAt,
            HeightRecordedAt = patientData.Height?.RecordedAt
        };

        if (preparation.Input == null)
            return result;

        result.Probability = _predictor.Predict(preparation.Input);
        return result;
    }
}