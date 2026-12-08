namespace API.DTOs;

/// <summary>Whether new in-app notifications are enabled for the patient.</summary>
public sealed record UpdateNotificationPreferenceRequest
{
    public required bool Enabled { get; init; }
}

/// <summary>The patient's preference for new in-app notifications.</summary>
public sealed record NotificationPreferenceResponse(bool Enabled);
