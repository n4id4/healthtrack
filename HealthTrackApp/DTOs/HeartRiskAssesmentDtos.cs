namespace API.DTOs;

/// <summary>
/// The patient's answer about previously diagnosed coronary heart disease.
/// Null means the patient has not confirmed an answer.
/// </summary>
public sealed record CreateHeartRiskAssessmentRequest
{
    public bool? HasKnownCoronaryDisease { get; init; }
}

/// <summary>
/// An experimental heart-risk assessment and the dates of the measurements used.
/// </summary>
public sealed record HeartRiskAssessmentResponse(
    float Probability,
    DateTimeOffset? BloodPressureRecordedAt,
    DateTimeOffset? WeightRecordedAt,
    DateTimeOffset? HeightRecordedAt,
    string Notice,
    string Band,
    bool RecommendationCreated
);

/// <summary>Whether heart-risk notifications are also sent by email.</summary>
public sealed record HeartRiskEmailPreferenceRequest(bool Enabled);

/// <summary>The patient's heart-risk email preference.</summary>
public sealed record HeartRiskEmailPreferenceResponse(bool Enabled);
