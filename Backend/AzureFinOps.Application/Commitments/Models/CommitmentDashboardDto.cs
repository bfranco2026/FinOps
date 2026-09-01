namespace AzureFinOps.Application.Commitments.Models;

public sealed record CommitmentDashboardDto(
    CommitmentSummaryDto Summary,
    IReadOnlyList<CommitmentListItemDto> Commitments,
    IReadOnlyList<CommitmentResourceMapRowDto> ResourceMap,
    IReadOnlyList<CoveredResourceDto> CoveredResources,
    IReadOnlyList<CommitmentListItemDto> Underutilized,
    IReadOnlyList<CommitmentListItemDto> Expiring,
    IReadOnlyList<UncoveredResourceDto> UncoveredResources,
    IReadOnlyList<string> Subscriptions);

/// <summary>
/// Visao por maquina: quantas horas do mes padrao (730h) foram cobertas por
/// commitments no periodo.
/// </summary>
public sealed record CoveredResourceDto(
    string ResourceId,
    string? ResourceName,
    string? ResourceGroup,
    string? SubscriptionName,
    string? ResourceSku,
    int? VCpuCount,
    decimal CoveredHours,
    decimal CoveragePercent,
    int ReservationCount);

/// <summary>
/// Par reserva/recurso do periodo: qual maquina consumiu qual commitment.
/// O consumo e medido em horas normalizadas porque varias maquinas dividem a
/// mesma reserva no mesmo dia.
/// </summary>
public sealed record CommitmentResourceMapRowDto(
    string CommitmentArmId,
    string? CommitmentName,
    string BenefitKind,
    string? ReservedSku,
    string ResourceId,
    string? ResourceName,
    string? ResourceGroup,
    string? SubscriptionName,
    string? ResourceSku,
    int? VCpuCount,
    string CoverageType,
    decimal ReservedHoursUsed,
    decimal ReservedSharePercent,
    decimal ResourceSharePercent);

public sealed record CommitmentSummaryDto(
    string BillingPeriod,
    int TotalCommitments,
    int ReservationCount,
    int SavingsPlanCount,
    int ResourcesCovered,
    decimal CoveragePercent,
    decimal CommittedCost,
    decimal OnDemandCost,
    decimal UnusedCost,
    decimal SavingsVsList,
    decimal AverageUtilizationPercent,
    int UnderutilizedCount,
    int ExpiringCount,
    string? BillingCurrency);

public sealed record CommitmentListItemDto(
    string CommitmentArmId,
    string? CommitmentId,
    string? CommitmentName,
    string BenefitKind,
    string? Status,
    string? ReservedSku,
    string? ReservedResourceType,
    string? RegionName,
    int? Quantity,
    string? Term,
    string? BillingPlan,
    string? AppliedScopeType,
    string? InstanceFlexibility,
    bool Renew,
    DateTime? ExpiryDateUtc,
    int? DaysToExpiry,
    decimal? Utilization1DPercent,
    decimal? Utilization7DPercent,
    decimal? Utilization30DPercent,
    decimal EffectiveUtilizationPercent,
    decimal DisplayUtilizationPercent,
    decimal ReservedHoursUsed,
    decimal ReservedHoursAvailable,
    decimal UsedCost,
    decimal UnusedCost,
    decimal SavingsVsList,
    int ResourcesCovered,
    string? BillingCurrency);

public sealed record CommitmentCoverageRowDto(
    string ResourceId,
    string? ResourceName,
    string? ResourceType,
    string? SubscriptionName,
    string? ResourceGroup,
    string? RegionName,
    string? ResourceSku,
    string? ReservedSku,
    int? VCpuCount,
    int? MemoryGB,
    string CoverageType,
    decimal EffectiveCost,
    decimal SavingsVsList,
    decimal CommitmentQuantity,
    int BilledDays,
    string? BillingCurrency);

public sealed record CommitmentCoveragePageDto(
    string CommitmentArmId,
    string? CommitmentName,
    string BillingPeriod,
    int TotalCount,
    IReadOnlyList<CommitmentCoverageRowDto> Items);

public sealed record UncoveredResourceDto(
    string ResourceId,
    string? ResourceName,
    string? SubscriptionName,
    string? ResourceGroup,
    string? Sku,
    string? Location,
    int? VCpuCount,
    int? MemoryGB,
    string? OperatingSystem,
    decimal OnDemandCost,
    decimal ListCost,
    int BilledDays,
    string? BillingCurrency);

public sealed record UncoveredResourcePageDto(
    string BillingPeriod,
    int TotalCount,
    decimal TotalOnDemandCost,
    IReadOnlyList<UncoveredResourceDto> Items);
