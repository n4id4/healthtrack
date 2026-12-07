using Application.DTOs;
using Application.DTOs.Models;

namespace Application.Services.Patient
{
    public interface IJournalService
    {
        List<JournalEntryModel> GetJournalEntries(string userId, DateTime date, bool isDoctor = false);
        JournalEntryModel AddJournalEntry(string userId, JournalEntryInsertRequest request, bool isDoctor = false);
        void DeleteJournalEntry(string userId, int entryId, bool isDoctor = false);
    }
}
