namespace API.Services;

public static class HeartRiskInputCalculator
{
    public static decimal CalculateBmi(decimal weightKg, decimal heightCm)
    {
        if (weightKg <= 0)
        {
            throw new ArgumentOutOfRangeException(
                nameof(weightKg),
                "Weight must be greater than zero."
            );
        }

        if (heightCm <= 0)
        {
            throw new ArgumentOutOfRangeException(
                nameof(heightCm),
                "Height must be greater than zero."
            );
        }

        decimal heightMeters = heightCm / 100m;
        return weightKg / (heightMeters * heightMeters);
    }

    public static int CalculateAge(DateOnly dateOfBirth, DateOnly onDate)
    {
        if (dateOfBirth > onDate)
        {
            throw new ArgumentOutOfRangeException(
                nameof(dateOfBirth),
                "Datum rođenja ne može biti u budućnosti."
            );
        }

        int age = onDate.Year - dateOfBirth.Year;

        if (dateOfBirth.AddYears(age) > onDate)
            age--;

        return age;
    }

    public static float? MapGenderToModel(string? gender)
    {
        var value = gender?.Trim().ToUpperInvariant();

        return value switch
        {
            "M" or "MUŠKO" or "MUŠKI" => 1f,
                        "F" or "ŽENSKO" or "ŽENSKI" => 0f,
            _ => null
        };
    }
}