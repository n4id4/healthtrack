namespace API.Services;

public class HeartRiskOptions
{
    public string ModelPath { get; set; } = string.Empty;
    public float ModerateThreshold { get; set; } = 0.10f;
    public float HighThreshold { get; set; } = 0.20f;
    public int DuplicateWindowDays { get; set; } = 30;
}
