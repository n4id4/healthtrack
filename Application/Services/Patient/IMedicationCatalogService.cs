using Application.DTOs;

namespace Application.Services.Patient;

public interface IMedicationCatalogService
{
    Task<List<MedicationResponse>> GetAllAsync(string? search, CancellationToken cancellationToken);
    Task<MedicationResponse?> GetAsync(int id, CancellationToken cancellationToken);
    Task<MedicationResponse> CreateAsync(MedicationRequest request, CancellationToken cancellationToken);
    Task<MedicationResponse?> UpdateAsync(int id, MedicationRequest request, CancellationToken cancellationToken);
    Task<bool> DeleteAsync(int id, CancellationToken cancellationToken);
}
