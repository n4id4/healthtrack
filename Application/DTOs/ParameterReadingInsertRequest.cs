using System;

namespace Application.DTOs
{
    public class ParameterReadingInsertRequest
    {
        public decimal Value { get; set; }
        public decimal? SecondaryValue { get; set; }
        public DateTime? RecordedAt { get; set; }
    }
}