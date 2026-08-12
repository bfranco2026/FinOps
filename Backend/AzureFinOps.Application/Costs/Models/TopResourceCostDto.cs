namespace AzureFinOps.Application.Costs.Models;

public sealed record TopResourceCostDto(
    string? ResourceId,
    string? ResourceName,
    string? ResourceType,
    string? SubscriptionName,
    string? BillingCurrency,
    decimal BilledCost);