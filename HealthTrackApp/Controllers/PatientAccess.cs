using System.Security.Claims;

namespace API.Controllers;

internal static class PatientAccess
{
    public static bool CanRead(ClaimsPrincipal user, string patientId)
    {
        return user.IsInRole("Doctor") ||
            (user.IsInRole("Patient") &&
             !string.IsNullOrWhiteSpace(patientId) &&
             string.Equals(user.FindFirstValue(ClaimTypes.NameIdentifier), patientId, StringComparison.Ordinal));
    }
}
