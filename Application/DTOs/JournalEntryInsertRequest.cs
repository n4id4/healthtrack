  using System;

namespace Application.DTOs
{
    public class JournalEntryInsertRequest
    {
        public string Category { get; set; } = string.Empty;
        public string Content { get; set; } = string.Empty;
        public DateTime? EntryDate { get; set; }
    }
}