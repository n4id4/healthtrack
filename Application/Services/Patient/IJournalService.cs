using Application.DTOs;
using Application.DTOs.Models;

namespace Application.Services.Patient
{
    public interface IJournalService
    {
        PagedResult<JournalEntryModel> GetJournalEntries(string userId, DateTime date, bool isDoctor = false, int page = 0, int pageSize = 100);
        JournalEntryModel AddJournalEntry(string userId, JournalEntryInsertRequest request, bool isDoctor = false);
        void DeleteJournalEntry(string userId, int entryId, bool isDoctor = false);
    }
}
