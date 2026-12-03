using HealthTrack.ML;
using Microsoft.ML;

namespace API.Services;

public class HeartRiskPredictor
{
    private readonly ITransformer _model;
    private readonly MLContext _mlContext = new();

    public HeartRiskPredictor(ITransformer model)
    {
        _model = model;   
        
    }

    public float Predict(HeartRiskModelInput input)
    {
        ArgumentNullException.ThrowIfNull(input);

        var predictionEngine = _mlContext.Model
            .CreatePredictionEngine<HeartRiskModelInput, HeartRiskPrediction>(
                _model
            );

        var result = predictionEngine.Predict(input);

        if (!float.IsFinite(result.Probability) ||
            result.Probability < 0 ||
            result.Probability > 1)
        {
            throw new InvalidOperationException(
                "Model returned an invalid probability."
            );
        }

        return result.Probability;
    }
}