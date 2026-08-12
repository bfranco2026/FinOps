namespace AzureFinOps.Application.Costs.Models;

public sealed record SubscriptionForecastCostDto(
    string BillingPeriod,
    string SubscriptionName,
    decimal ForecastCost,
    string? Currency);