namespace API.Services;

public class HeartRiskAssessmentResult
{
    public bool PatientFound { get; set; }
    public float? Probability { get; set; }

    public List<string> Errors { get; set; } = new();

    public DateTime? BloodPressureRecordedAt { get; set; }
    public DateTime? WeightRecordedAt { get; set; }
    public DateTime? HeightRecordedAt { get; set; }

    public string Notice { get; set; } =
        "Research prototype only. This is not a diagnosis. " +
        "The result may be less reliable when measurements are old.";
}