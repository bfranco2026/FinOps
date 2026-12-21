namespace AzureFinOps.Application.VmCosts.Models;

// Contratos da API /api/v1/vm-costs. Somente meses com
// cost.VmCostPeriodSummary.Status = 'Published' sao expostos; nenhum valor
// parcial ou do mes corrente e calculado aqui.

/// <summary>
/// Mes publicado (consolidado) disponivel para consulta.
/// InventoryCoverage: Full, LaterSnapshot ou Partial (repassado como gravado pelo coletor).
/// </summary>
public sealed record VmCostPeriodDto(
    string BillingPeriod,
    DateOnly ClosedOnDate,
    DateTime ComputedAtUtc,
    string InventoryCoverage,
    DateOnly? InventorySnapshotFrom,
    DateOnly? InventorySnapshotTo);

/// <summary>Execucao de export FOCUS usada no calculo do mes.</summary>
public sealed record VmCostSourceRunDto(
    string? ExportName,
    string? RunId,
    string? RunSubmittedUtc);

public sealed record VmCostSummaryTotalsDto(
    decimal Allocated,
    decimal Unallocated,
    decimal TotalAccounted,
    decimal TotalBilled,
    decimal Difference);

/// <summary>Quebra por categoria. PercentOfAllocated e fracao (0..1).</summary>
public sealed record VmCostCategoryDto(
    string Category,
    string Basis,
    decimal Cost,
    decimal PercentOfAllocated);

public sealed record VmCostTopVmDto(
    string VmResourceId,
    string VmName,
    string? SubscriptionName,
    decimal VmTotal);

public sealed record VmCostUnallocatedReasonDto(
    string Reason,
    decimal Cost);

public sealed record VmCostTrendCategoryDto(
    string Category,
    decimal Cost);

public sealed record VmCostTrendPointDto(
    string BillingPeriod,
    decimal Total,
    IReadOnlyList<VmCostTrendCategoryDto> Categories);

/// <summary>Aba Summary do relatorio Cost_per_VM (global, sem filtro de subscription).</summary>
public sealed record VmCostSummaryDto(
    string BillingPeriod,
    DateOnly ClosedOnDate,
    DateTime ComputedAtUtc,
    string InventoryCoverage,
    DateOnly? InventorySnapshotFrom,
    DateOnly? InventorySnapshotTo,
    IReadOnlyList<VmCostSourceRunDto> SourceRuns,
    int VmCount,
    VmCostSummaryTotalsDto Totals,
    IReadOnlyList<VmCostCategoryDto> Categories,
    IReadOnlyList<VmCostTopVmDto> TopVms,
    IReadOnlyList<VmCostUnallocatedReasonDto> UnallocatedByReason,
    IReadOnlyList<string> ReservationOrdersWithoutPurchase,
    IReadOnlyList<VmCostTrendPointDto> Trend);

/// <summary>Uma linha da aba Cost_per_VM.</summary>
public sealed record VmCostPerVmDto(
    string VmResourceId,
    string VmName,
    string? SubscriptionName,
    string? ResourceGroup,
    string? Application,
    string? Env,
    string? Size,
    decimal ComputePayg,
    decimal ReservationAmortized,
    decimal OsLicense,
    decimal Disks,
    decimal PublicIp,
    decimal NetworkVm,
    decimal BackupProtectedInstance,
    decimal BackupStorage,
    decimal BackupRestorePoints,
    decimal AsrReplicaDisks,
    decimal AsrVaultLicense,
    decimal VmTotal,
    decimal TotalExclAsr) : IVmCostCategoryValues;

/// <summary>Linha de Total da Cost_per_VM (soma de todo o conjunto filtrado, nao da pagina).</summary>
public sealed record VmCostPerVmTotalsDto(
    decimal ComputePayg,
    decimal ReservationAmortized,
    decimal OsLicense,
    decimal Disks,
    decimal PublicIp,
    decimal NetworkVm,
    decimal BackupProtectedInstance,
    decimal BackupStorage,
    decimal BackupRestorePoints,
    decimal AsrReplicaDisks,
    decimal AsrVaultLicense,
    decimal VmTotal,
    decimal TotalExclAsr) : IVmCostCategoryValues
{
    public static VmCostPerVmTotalsDto Zero { get; } = new(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0);
}

public sealed record VmCostFilterOptionsDto(
    IReadOnlyList<string> Subscriptions,
    IReadOnlyList<string> Applications,
    IReadOnlyList<string> Envs);

public sealed record VmCostPerVmPageDto(
    string BillingPeriod,
    int TotalCount,
    IReadOnlyList<VmCostPerVmDto> Items,
    VmCostPerVmTotalsDto Totals,
    VmCostFilterOptionsDto FilterOptions);

/// <summary>Evolucao mensal de uma VM (somente meses publicados).</summary>
public sealed record VmCostHistoryPointDto(
    string BillingPeriod,
    decimal VmTotal,
    decimal TotalExclAsr);
