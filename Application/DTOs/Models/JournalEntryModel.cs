using System;

namespace Application.DTOs.Models
{
    public class JournalEntryModel
    {
        public int Id { get; set; }
        public string Category { get; set; } = string.Empty;
        public string Content { get; set; } = string.Empty;
        public DateTime EntryDate { get; set; }
    }
}