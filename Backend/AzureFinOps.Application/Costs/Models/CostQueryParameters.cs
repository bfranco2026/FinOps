namespace AzureFinOps.Application.Costs.Models;

public sealed record CostQueryParameters(
    DateOnly? StartDate,
    DateOnly? EndDate,
    string? SubscriptionName,
    string? BillingPeriod,
    string? ResourceType,
    string? CategoryCode);