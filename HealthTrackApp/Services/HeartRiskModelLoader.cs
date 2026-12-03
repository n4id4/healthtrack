using Microsoft.ML;

namespace API.Services;

public class HeartRiskModelLoader
{
    private readonly MLContext _mlContext = new();

    public ITransformer Load(string modelPath)
    {
        if (string.IsNullOrWhiteSpace(modelPath))
        {
            throw new ArgumentException(
                "Model path not specified.",
                nameof(modelPath)
            );
        }

        if (!File.Exists(modelPath))
        {
            throw new FileNotFoundException(
                "Model for risk assessment not found.",
                modelPath
            );
        }

        return _mlContext.Model.Load(modelPath, out _);
    }
}