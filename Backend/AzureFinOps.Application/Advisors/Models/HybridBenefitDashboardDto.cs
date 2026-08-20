namespace AzureFinOps.Application.Advisors.Models;

public sealed record HybridBenefitDashboardDto(
    HybridBenefitSummaryDto Summary,
    IReadOnlyList<HybridBenefitFamilyDto> Families,
    IReadOnlyList<HybridBenefitResourceDto> Resources,
    IReadOnlyList<HybridBenefitResourceDto> TopRecommendations,
    IReadOnlyList<string> Subscriptions);

public sealed record HybridBenefitSummaryDto(
    string BillingPeriod,
    int TotalResources,
    int EligibleResources,
    int HybridBenefitEnabledResources,
    decimal CoveragePercent,
    decimal CurrentCost,
    decimal EstimatedCostWithoutAhb,
    decimal Savings,
    decimal AnnualSavings,
    int StrongCandidateCount,
    int EvaluateCandidateCount);

public sealed record HybridBenefitFamilyDto(
    string ResourceFamily,
    int ResourceCount,
    int HybridBenefitEnabledCount,
    decimal CurrentCost,
    decimal EstimatedCostWithoutAhb,
    decimal Savings);

public sealed record HybridBenefitResourceDto(
    string ResourceId,
    string? ResourceName,
    string? ResourceType,
    string? SubscriptionName,
    string? ResourceGroup,
    string? Location,
    string? Sku,
    int? VCpuCount,
    int? MemoryGB,
    string? LicenseType,
    bool HybridBenefitEnabled,
    string ResourceFamily,
    string? SqlEdition,
    string? SqlServiceTier,
    string? OperatingSystem,
    decimal CurrentCost,
    decimal EstimatedCostWithoutAhb,
    decimal Savings,
    decimal SavingsPercent,
    decimal AnnualSavings,
    int RecommendationScore,
    string RecommendationLabel,
    DateTime? LastInventoryDateUtc);