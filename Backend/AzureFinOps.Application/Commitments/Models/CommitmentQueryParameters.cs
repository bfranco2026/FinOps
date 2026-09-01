namespace AzureFinOps.Application.Commitments.Models;

public sealed record CommitmentQueryParameters(
    string? BillingPeriod = null,
    string? SubscriptionName = null,
    string? BenefitKind = null,
    string? CoverageState = null,
    int ExpiringInDays = 90,
    decimal UnderutilizedThresholdPercent = 80m);
