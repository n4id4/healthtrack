using HealthTrack.ML;

namespace API.Services;

public class HeartRiskInputPreparationResult
{
    public HeartRiskModelInput? Input { get; set; }
    public List<string> Errors { get; set; } = new();
}