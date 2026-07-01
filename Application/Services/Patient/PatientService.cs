using Application.DTOs;
using Application.DTOs.Models;
using Application.SearchObjects;
using Application.Services.Base;
using AutoMapper;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Identity;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Threading.Tasks;

namespace Application.Services.Patient
{
    public class PatientService : BaseCRUDService<PatientModel, PatientSearchObject, PatientInsertRequest, PatientUpdateRequest, Domain.Entities.Patient, string>,
        IPatientService
    {
        private readonly UserManager<User> _userManager;

        public PatientService(ApplicationDbContext dbContext, IMapper mapper, UserManager<User> userManager) 
            : base(dbContext, mapper)
        {
            _userManager = userManager;
        }

        public override PatientModel Insert(PatientInsertRequest request)
        {
            var patient = Mapper.Map<Domain.Entities.Patient>(request);
            
            // Koristimo UserManager za kreiranje pacijenta
            var result = _userManager.CreateAsync(patient).GetAwaiter().GetResult();
            
            if (!result.Succeeded)
            {
                var errors = string.Join(", ", result.Errors.Select(e => e.Description));
                throw new Exception($"Failed to create patient: {errors}");
            }

            return Mapper.Map<PatientModel>(patient);
        }

        public override PatientModel Update(string id, PatientUpdateRequest request)
        {
            var patient = _userManager.Users.OfType<Domain.Entities.Patient>()
                .FirstOrDefault(p => p.Id == id.ToString());
            
            if (patient == null)
            {
                throw new Exception($"Patient with id {id} not found");
            }

            // Mapiramo promjene na postojeći entitet
            Mapper.Map(request, patient);
            patient.UpdatedAt = DateTime.UtcNow;

            var result = _userManager.UpdateAsync(patient).GetAwaiter().GetResult();
            
            if (!result.Succeeded)
            {
                var errors = string.Join(", ", result.Errors.Select(e => e.Description));
                throw new Exception($"Failed to update patient: {errors}");
            }

            return Mapper.Map<PatientModel>(patient);
        }

        public void AddDiagnosis(string patientId, DiagnosisInsertRequest request)
        {
            var patient = _userManager.Users.OfType<Domain.Entities.Patient>()
                .FirstOrDefault(p => p.Id == patientId);

            if (patient == null)
            {
                throw new Exception($"Patient with id {patientId} not found");
            }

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

        public List<DiagnosisModel> GetDiagnoses(string patientId)
        {
            return dbContext.Diagnoses
                .Where(d => d.PatientId == patientId)
                .OrderByDescending(d => d.DiagnosedDate)
                .Select(d => new DiagnosisModel
                {
                    Id = d.Id,
                    DiagnosisName = d.DiagnosisName,
                    Description = d.Description,
                    DiagnosedDate = d.DiagnosedDate,
                    IsActive = d.IsActive,
                })
                .ToList();
        }

        public void AddTherapy(string patientId, TherapyInsertRequest request)
        {
            var patient = _userManager.Users.OfType<Domain.Entities.Patient>()
                .FirstOrDefault(p => p.Id == patientId);

            if (patient == null)
            {
                throw new Exception($"Patient with id {patientId} not found");
            }

            var normalizedTherapyName = request.TherapyName?.Trim();
            if (string.IsNullOrWhiteSpace(normalizedTherapyName))
            {
                throw new Exception("Therapy name is required");
            }

            var medication = dbContext.Medications
                .FirstOrDefault(m => m.Name == normalizedTherapyName);

            if (medication == null)
            {
                medication = new Medication
                {
                    Name = normalizedTherapyName,
                    Description = request.Instructions,
                    Dosage = normalizedTherapyName,
                    CreatedAt = DateTime.UtcNow,
                };

                dbContext.Medications.Add(medication);
                dbContext.SaveChanges();
            }

            var therapy = new Therapy
            {
                PatientId = patientId,
                MedicationId = medication.Id,
                Dosage = normalizedTherapyName,
                Frequency = "Po preporuci doktora",
                StartDate = request.StartDate ?? DateTime.UtcNow,
                IsActive = request.IsActive,
                Instructions = request.Instructions,
                CreatedAt = DateTime.UtcNow,
            };

            dbContext.Therapies.Add(therapy);
            dbContext.SaveChanges();
        }

        public List<TherapyModel> GetTherapies(string patientId)
        {
            return dbContext.Therapies
                .Where(t => t.PatientId == patientId)
                .OrderByDescending(t => t.StartDate)
                .Select(t => new TherapyModel
                {
                    Id = t.Id,
                    TherapyName = t.Medication != null && !string.IsNullOrWhiteSpace(t.Medication.Name)
                        ? t.Medication.Name
                        : t.Dosage,
                    Instructions = t.Instructions,
                    StartDate = t.StartDate,
                    IsActive = t.IsActive,
                })
                .ToList();
        }

        public override IQueryable<Domain.Entities.Patient> AddFilter(PatientSearchObject search, IQueryable<Domain.Entities.Patient> query)
        {
            var filteredQuery = base.AddFilter(search, query);

            if (!string.IsNullOrEmpty(search?.NameGTE))
                filteredQuery = filteredQuery.Where(x => x.FirstName.Contains(search.NameGTE));

            return filteredQuery;
        }
    }
}
