using Application.DTOs;

namespace Application.Services.Patient;

public interface IMedicationCatalogService
{
    Task<PagedResult<MedicationResponse>> GetAllAsync(string? search, int page, int pageSize, CancellationToken cancellationToken);
    Task<MedicationResponse?> GetAsync(int id, CancellationToken cancellationToken);
    Task<MedicationResponse> CreateAsync(MedicationRequest request, CancellationToken cancellationToken);
    Task<MedicationResponse?> UpdateAsync(int id, MedicationRequest request, CancellationToken cancellationToken);
    Task<bool> DeleteAsync(int id, CancellationToken cancellationToken);
}
