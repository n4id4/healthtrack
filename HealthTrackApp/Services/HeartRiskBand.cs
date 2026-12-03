namespace API.Services;

public enum HeartRiskBand
{
    Low,
    Moderate,
    High
}

public static class HeartRiskBandCalculator
{
    public static HeartRiskBand Classify(float probability, float moderate, float high)
    {
        if (!(moderate > 0 && moderate < high && high <= 1))
            throw new ArgumentException("Thresholds must satisfy 0 < moderate < high <= 1.");

        if (float.IsNaN(probability) || probability < 0 || probability > 1)
            throw new ArgumentOutOfRangeException(nameof(probability));

        if (probability < moderate) return HeartRiskBand.Low;
        if (probability < high) return HeartRiskBand.Moderate;
        return HeartRiskBand.High;
    }
}
