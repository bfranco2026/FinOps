namespace AzureFinOps.Application.Costs.Models;

public sealed record ApplicationCostDto(
    string? Application,
    string? ServiceCategory,
    string? ServiceName,
    string? BillingCurrency,
    decimal BilledCost,
    decimal EffectiveCost);