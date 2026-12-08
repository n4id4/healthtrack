using Application.DTOs;
using Application.Services.Patient;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace API.Controllers;

[ApiController]
[Route("api/[controller]")]
[Authorize(Roles = "Admin,Doctor")]
public sealed class MedicationController(IMedicationCatalogService service) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult<List<MedicationResponse>>> GetAll([FromQuery] string? search, CancellationToken cancellationToken) =>
        Ok(await service.GetAllAsync(search, cancellationToken));

    [HttpGet("{id:int}")]
    public async Task<ActionResult<MedicationResponse>> GetById(int id, CancellationToken cancellationToken)
    {
        var medication = await service.GetAsync(id, cancellationToken);
        return medication == null ? NotFound() : Ok(medication);
    }

    [HttpPost]
    public async Task<ActionResult<MedicationResponse>> Create(MedicationRequest request, CancellationToken cancellationToken)
    {
        try
        {
            var medication = await service.CreateAsync(request, cancellationToken);
            return CreatedAtAction(nameof(GetById), new { id = medication.Id }, medication);
        }
        catch (MedicationCatalogConflictException ex) { return Conflict(new { message = ex.Message }); }
    }

    [HttpPut("{id:int}")]
    [Authorize(Roles = "Admin")]
    public async Task<ActionResult<MedicationResponse>> Update(int id, MedicationRequest request, CancellationToken cancellationToken)
    {
        try
        {
            var medication = await service.UpdateAsync(id, request, cancellationToken);
            return medication == null ? NotFound() : Ok(medication);
        }
        catch (MedicationCatalogConflictException ex) { return Conflict(new { message = ex.Message }); }
    }

    [HttpDelete("{id:int}")]
    [Authorize(Roles = "Admin")]
    public async Task<IActionResult> Delete(int id, CancellationToken cancellationToken)
    {
        try { return await service.DeleteAsync(id, cancellationToken) ? NoContent() : NotFound(); }
        catch (MedicationCatalogConflictException ex) { return Conflict(new { message = ex.Message }); }
    }
}
