namespace AzureFinOps.Application.Costs.Models;

public sealed record CategorizedResourceCostDto(
    string CategoryCode,
    string CategoryLabel,
    string SubcategoryCode,
    string SubcategoryLabel,
    string CostNatureCode,
    string CostNatureLabel,
    string? ResourceId,
    string? ResourceName,
    string? ResourceType,
    string? ResourceGroup,
    string? SubscriptionName,
    string? BillingCurrency,
    decimal BilledCost,
    decimal EffectiveCost);