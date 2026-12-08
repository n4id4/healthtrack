namespace API.Services;

public class HeartRiskOptions
{
    public string ModelPath { get; set; } = string.Empty;
    public float ModerateThreshold { get; set; }
    public float HighThreshold { get; set; }
    public int DuplicateWindowDays { get; set; }
}
