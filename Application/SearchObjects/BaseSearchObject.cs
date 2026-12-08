using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Threading.Tasks;
using System.ComponentModel.DataAnnotations;

namespace Application.SearchObjects
{
    public class BaseSearchObject : IValidatableObject
    {
        [Range(0, int.MaxValue)]
        public int? Page { get; set; }

        [Range(1, int.MaxValue)]
        public int? PageSize { get; set; }

        public IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
        {
            if (Page.HasValue != PageSize.HasValue)
                yield return new ValidationResult(
                    "Page and PageSize must be provided together.",
                    new[] { nameof(Page), nameof(PageSize) });
        }
    }
}
