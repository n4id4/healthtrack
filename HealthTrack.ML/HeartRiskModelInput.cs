namespace HealthTrack.ML;

public class HeartRiskModelInput
{
    public float Male { get; set; }
    public float Age { get; set; }
    public float SystolicBloodPressure { get; set; }
    public float DiastolicBloodPressure { get; set; }
    public float Bmi { get; set; }

    public bool Label { get; set; }
} 