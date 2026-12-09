using Application.DTOs;
using Application.DTOs.Models;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace Application.Services.Patient
{
    public class DiagnosisService : IDiagnosisService
    {
        private readonly ApplicationDbContext dbContext;
        private readonly UserManager<User> _userManager;

        public DiagnosisService(ApplicationDbContext dbContext, UserManager<User> userManager)
        {
            this.dbContext = dbContext;
            _userManager = userManager;
        }

        public void AddDiagnosis(string patientId, DiagnosisInsertRequest request)
        {
            var patient = _userManager.Users.OfType<Domain.Entities.Patient>()
                .FirstOrDefault(p => p.Id == patientId);

            if (patient == null)
                throw new Exception($"Patient with id {patientId} not found");

            var diagnosis = new Diagnosis
            {
                PatientId = patientId,
                DiagnosisName = request.DiagnosisName,
                Description = request.Description,
                DiagnosedDate = request.DiagnosedDate ?? DateTime.UtcNow,
                PrescribedBy = request.PrescribedBy,
                IsActive = request.IsActive,
                CreatedAt = DateTime.UtcNow,
            };

            dbContext.Diagnoses.Add(diagnosis);
            dbContext.SaveChanges();
        }

        public void SetDiagnosisActive(string patientId, int diagnosisId, bool isActive)
        {
            var diagnosis = dbContext.Diagnoses
                .FirstOrDefault(d => d.Id == diagnosisId && d.PatientId == patientId);

            if (diagnosis == null)
                throw new Exception("Diagnosis not found.");

            diagnosis.IsActive = isActive;
            diagnosis.ResolvedDate = isActive ? null : DateTime.UtcNow;
            dbContext.SaveChanges();
        }

        public PagedResult<DiagnosisModel> GetDiagnoses(string patientId, int page = 0, int pageSize = 100)
        {
            return dbContext.Diagnoses
                .Where(d => d.PatientId == patientId)
                .OrderByDescending(d => d.DiagnosedDate)
                .ThenByDescending(d => d.Id)
                .Select(d => new DiagnosisModel
                {
                    Id = d.Id,
                    DiagnosisName = d.DiagnosisName,
                    Description = d.Description,
                    DiagnosedDate = d.DiagnosedDate,
                    IsActive = d.IsActive,
                })
                .ToPage(page, pageSize);
        }

    }
}
