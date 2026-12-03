using Microsoft.ML.Data;

namespace HealthTrack.ModelTrainer;

public class HeartRiskData
{
    [LoadColumn(0)]
    public float Male { get; set; }

    [LoadColumn(1)]
    public float Age { get; set; }

    [LoadColumn(2)]
    public float SystolicBloodPressure { get; set; }

    [LoadColumn(3)]
    public float DiastolicBloodPressure { get; set; }

    [LoadColumn(4)]
    public float Bmi { get; set; }

    [LoadColumn(5)]
    public float TenYearChd { get; set; }
}