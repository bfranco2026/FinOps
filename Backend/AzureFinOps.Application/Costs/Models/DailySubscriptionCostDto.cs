namespace AzureFinOps.Application.Costs.Models;

public sealed record DailySubscriptionCostDto(
    DateOnly UsageDate,
    string? SubscriptionId,
    string? SubscriptionName,
    string? BillingCurrency,
    decimal BilledCost,
    decimal EffectiveCost);