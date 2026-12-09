using Application.DTOs;
using Application.DTOs.Models;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace Application.Services.Patient
{
    public class JournalService : IJournalService
    {
        private readonly ApplicationDbContext dbContext;

        public JournalService(ApplicationDbContext dbContext)
        {
            this.dbContext = dbContext;
        }

        private static readonly string[] JournalCategories =
            { "Supplements", "SelfImprovement", "Nutrition", "Gratitude" };

        public PagedResult<JournalEntryModel> GetJournalEntries(string userId, DateTime date, bool isDoctor = false, int page = 0, int pageSize = 100)
        {
            var dayStart = date.Date;
            var dayEnd = dayStart.AddDays(1);

            var entriesForUser = dbContext.HealthJournals.Where(j => isDoctor
                ? j.DoctorId == userId
                : j.PatientId == userId);

            return entriesForUser
                .Where(j => j.EntryDate >= dayStart && j.EntryDate < dayEnd)
                .OrderBy(j => j.Id)
                .Select(j => new JournalEntryModel
                {
                    Id = j.Id,
                    Category = j.Category,
                    Content = j.Content,
                    EntryDate = j.EntryDate,
                })
                .ToPage(page, pageSize);
        }

        public JournalEntryModel AddJournalEntry(string userId, JournalEntryInsertRequest request, bool isDoctor = false)
        {
            var category = JournalCategories.FirstOrDefault(c =>
                string.Equals(c, request.Category?.Trim(), StringComparison.OrdinalIgnoreCase));
            if (category == null)
                throw new Exception("Unknown journal category.");

            var content = request.Content?.Trim();
            if (string.IsNullOrWhiteSpace(content))
                throw new Exception("Journal entry content is required.");

            var entry = new HealthJournal
            {
                PatientId = isDoctor ? null : userId,
                DoctorId = isDoctor ? userId : null,
                Category = category,
                Content = content,
                EntryDate = request.EntryDate ?? DateTime.Now,
            };

            dbContext.HealthJournals.Add(entry);
            dbContext.SaveChanges();

            return new JournalEntryModel
            {
                Id = entry.Id,
                Category = entry.Category,
                Content = entry.Content,
                EntryDate = entry.EntryDate,
            };
        }

        public void DeleteJournalEntry(string userId, int entryId, bool isDoctor = false)
        {
            var entry = dbContext.HealthJournals
                .FirstOrDefault(j => j.Id == entryId && (isDoctor
                    ? j.DoctorId == userId
                    : j.PatientId == userId));

            if (entry == null)
                throw new Exception("Journal entry not found.");

            dbContext.HealthJournals.Remove(entry);
            dbContext.SaveChanges();
        }

    }
}
