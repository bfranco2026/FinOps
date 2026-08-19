namespace AzureFinOps.Application.Advisors.Models;

public sealed record HybridBenefitQueryParameters(
    string? BillingPeriod = null,
    string? SubscriptionName = null,
    string? ResourceFamily = null,
    string? AhbState = null);