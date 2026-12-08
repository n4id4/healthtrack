namespace Application.DTOs;

/// <summary>One appointment's timestamp and status for the current doctor's analytics.</summary>
public sealed record AppointmentAnalyticsItem(DateTimeOffset AppointmentDate, string Status);

/// <summary>The doctor's department and appointments within the requested interval.</summary>
public sealed record AppointmentAnalyticsResponse(string Department, IReadOnlyList<AppointmentAnalyticsItem> Appointments);
