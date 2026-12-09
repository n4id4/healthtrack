namespace Application.DTOs;

public static class QueryPagination
{
    public static PagedResult<T> ToPage<T>(this IQueryable<T> query, int page, int pageSize)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(page);
        ArgumentOutOfRangeException.ThrowIfLessThan(pageSize, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(pageSize, 100);
        var totalCount = query.Count();
        var offset = (long)page * pageSize;
        return new PagedResult<T>
        {
            TotalCount = totalCount,
            ResultList = offset >= totalCount
                ? new List<T>()
                : query.Skip((int)offset).Take(pageSize).ToList()
        };
    }
}
