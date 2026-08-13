namespace AzureFinOps.Application.Costs.Models;

public sealed record CategorizedResourcePageDto(
    string CategoryCode,
    string CategoryLabel,
    string? BillingCurrency,
    decimal TotalBilledCost,
    decimal TotalEffectiveCost,
    int TotalResources,
    int Skip,
    int Take,
    IReadOnlyList<CategorizedResourceCostDto> Resources);