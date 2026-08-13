namespace AzureFinOps.Application.Costs.Models;

public sealed record ResourceCategoryCostDto(
    string CategoryCode,
    string CategoryLabel,
    string? BillingCurrency,
    decimal TotalBilledCost,
    decimal TotalEffectiveCost,
    int ResourceCount,
    decimal PercentOfTotal);