using Application.DTOs;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.EntityFrameworkCore;
using System.Data;

namespace Application.Services.Patient;

public sealed class MedicationCatalogConflictException(string message) : Exception(message);

public sealed class MedicationCatalogService(ApplicationDbContext db) : IMedicationCatalogService
{
    public async Task<PagedResult<MedicationResponse>> GetAllAsync(string? search, int page, int pageSize, CancellationToken cancellationToken)
    {
        var query = db.Medications.AsNoTracking().AsQueryable();
        if (!string.IsNullOrWhiteSpace(search))
        {
            var term = search.Trim().ToUpperInvariant();
            query = query.Where(m => m.Name.ToUpper().Contains(term));
        }
        var total = await query.CountAsync(cancellationToken);
        var offset = (long)page * pageSize;
        if (offset >= total)
            return new PagedResult<MedicationResponse> { TotalCount = total };
        var items = await query.OrderBy(m => m.Name).ThenBy(m => m.Id)
            .Skip((int)offset).Take(pageSize)
            .Select(m => new MedicationResponse(m.Id, m.Name, m.Description, m.SideEffects, m.Dosage,
                db.Therapies.Any(t => t.MedicationId == m.Id)))
            .ToListAsync(cancellationToken);
        return new PagedResult<MedicationResponse> { TotalCount = total, ResultList = items };
    }

    public Task<MedicationResponse?> GetAsync(int id, CancellationToken cancellationToken) =>
        db.Medications.AsNoTracking().Where(m => m.Id == id)
            .Select(m => new MedicationResponse(m.Id, m.Name, m.Description, m.SideEffects, m.Dosage,
                db.Therapies.Any(t => t.MedicationId == m.Id)))
            .FirstOrDefaultAsync(cancellationToken);

    public async Task<MedicationResponse> CreateAsync(MedicationRequest request, CancellationToken cancellationToken)
    {
        await using var transaction = db.Database.IsRelational()
            ? await db.Database.BeginTransactionAsync(IsolationLevel.Serializable, cancellationToken) : null;
        var name = request.Name.Trim();
        await EnsureUnique(name, null, cancellationToken);
        var medication = new Medication { Name = name };
        Apply(medication, request);
        db.Medications.Add(medication);
        await db.SaveChangesAsync(cancellationToken);
        if (transaction != null) await transaction.CommitAsync(cancellationToken);
        return new MedicationResponse(medication.Id, medication.Name, medication.Description, medication.SideEffects, medication.Dosage, false);
    }

    public async Task<MedicationResponse?> UpdateAsync(int id, MedicationRequest request, CancellationToken cancellationToken)
    {
        await using var transaction = db.Database.IsRelational()
            ? await db.Database.BeginTransactionAsync(IsolationLevel.Serializable, cancellationToken) : null;
        var medication = await db.Medications.FindAsync(new object[] { id }, cancellationToken);
        if (medication == null) return null;
        if (await db.Therapies.AnyAsync(t => t.MedicationId == id, cancellationToken))
            throw new MedicationCatalogConflictException("Lijek se koristi u terapiji i ne može se mijenjati.");
        await EnsureUnique(request.Name.Trim(), id, cancellationToken);
        Apply(medication, request);
        await db.SaveChangesAsync(cancellationToken);
        if (transaction != null) await transaction.CommitAsync(cancellationToken);
        return new MedicationResponse(id, medication.Name, medication.Description, medication.SideEffects, medication.Dosage, false);
    }

    public async Task<bool> DeleteAsync(int id, CancellationToken cancellationToken)
    {
        await using var transaction = db.Database.IsRelational()
            ? await db.Database.BeginTransactionAsync(IsolationLevel.Serializable, cancellationToken) : null;
        var medication = await db.Medications.FindAsync(new object[] { id }, cancellationToken);
        if (medication == null) return false;
        if (await db.Therapies.AnyAsync(t => t.MedicationId == id, cancellationToken))
            throw new MedicationCatalogConflictException("Lijek se koristi u terapiji i ne može se obrisati.");
        db.Medications.Remove(medication);
        await db.SaveChangesAsync(cancellationToken);
        if (transaction != null) await transaction.CommitAsync(cancellationToken);
        return true;
    }

    private async Task EnsureUnique(string name, int? id, CancellationToken cancellationToken)
    {
        var normalized = name.ToUpperInvariant();
        if (await db.Medications.AnyAsync(m => m.Id != id && m.Name.ToUpper() == normalized, cancellationToken))
            throw new MedicationCatalogConflictException("Lijek s tim nazivom već postoji.");
    }

    private static void Apply(Medication medication, MedicationRequest request)
    {
        medication.Name = request.Name.Trim();
        medication.Description = Clean(request.Description);
        medication.SideEffects = Clean(request.SideEffects);
        medication.Dosage = Clean(request.Dosage);
    }

    private static string? Clean(string? value) => string.IsNullOrWhiteSpace(value) ? null : value.Trim();
}
