namespace AzureFinOps.Data.Entities;

// =============================================================================
// Modulo Custo por VM (ver Docs/Plano_Dashboard_Custo_por_VM.md)
//
// Snapshots diarios do inventario de VM (Resource Graph) e resultado da
// alocacao mensal de custo por VM. Todas as tabelas sao novas: nenhuma tabela
// ou view existente depende delas.
// =============================================================================

/// <summary>
/// Snapshot diario de uma VM. Mapeado para: cost.VmInventorySnapshot.
/// </summary>
public class VmInventorySnapshot
{
    public long VmInventorySnapshotId { get; set; }
    public DateOnly SnapshotDate { get; set; }

    /// <summary>ResourceId da VM em minusculas.</summary>
    public string VmResourceId { get; set; } = string.Empty;
    public string VmName { get; set; } = string.Empty;
    public string? SubscriptionId { get; set; }
    public string? SubscriptionName { get; set; }
    public string? ResourceGroup { get; set; }
    public string? Location { get; set; }
    public string? Size { get; set; }
    public string? TagApplication { get; set; }
    public string? TagEnv { get; set; }
    public DateTime CollectedAtUtc { get; set; }
}

/// <summary>
/// Relacao diaria VM -> disco / IP publico. Mapeado para: cost.VmResourceRelation.
/// </summary>
public class VmResourceRelation
{
    public long VmResourceRelationId { get; set; }
    public DateOnly SnapshotDate { get; set; }
    public string VmResourceId { get; set; } = string.Empty;

    /// <summary>ResourceId do recurso relacionado em minusculas.</summary>
    public string ResourceId { get; set; } = string.Empty;

    /// <summary>OS_DISK, DATA_DISK ou PUBLIC_IP.</summary>
    public string Relation { get; set; } = string.Empty;
    public string? ResourceName { get; set; }
    public int? DiskSizeGB { get; set; }
}

/// <summary>
/// Item protegido em um Recovery Services vault (backup de VM IaaS), snapshot diario.
/// Mapeado para: cost.VmBackupItem.
/// </summary>
public class VmBackupItem
{
    public long VmBackupItemId { get; set; }
    public DateOnly SnapshotDate { get; set; }
    public string VaultName { get; set; } = string.Empty;
    public string? VaultSubscriptionName { get; set; }
    public string? ProtectedItemName { get; set; }

    /// <summary>ResourceId da VM protegida em minusculas.</summary>
    public string? SourceResourceId { get; set; }
    public string? ProtectionState { get; set; }
}

/// <summary>
/// Resumo/fechamento de um mes calculado. Mapeado para: cost.VmCostPeriodSummary.
/// Somente Status = 'Published' e exposto pela API.
/// </summary>
public class VmCostPeriodSummary
{
    /// <summary>AAAAMM.</summary>
    public string BillingPeriod { get; set; } = string.Empty;

    /// <summary>Published ou Inconsistent.</summary>
    public string Status { get; set; } = string.Empty;

    public decimal TotalBilled { get; set; }
    public decimal Allocated { get; set; }
    public decimal Unallocated { get; set; }
    public decimal Difference { get; set; }
    public int VmCount { get; set; }

    /// <summary>Data a partir da qual o mes foi considerado consolidado.</summary>
    public DateOnly ClosedOnDate { get; set; }
    public DateTime ComputedAtUtc { get; set; }

    /// <summary>JSON: runs de export usados (exportName, runId, runSubmittedUtc).</summary>
    public string? SourceRunsJson { get; set; }

    /// <summary>Full (snapshots do proprio mes) ou LaterSnapshot (snapshot posterior ao mes).</summary>
    public string InventoryCoverage { get; set; } = string.Empty;
    public DateOnly? InventorySnapshotFrom { get; set; }
    public DateOnly? InventorySnapshotTo { get; set; }

    /// <summary>JSON: ordens de reserva com uso no mes e sem compra no mes.</summary>
    public string? ReservationOrdersWithoutPurchaseJson { get; set; }

    /// <summary>Mensagem quando Status = Inconsistent.</summary>
    public string? StatusMessage { get; set; }
}

/// <summary>
/// VMs consideradas no calculo do mes, com os atributos exibidos.
/// Mapeado para: cost.VmCostPeriodVm.
/// </summary>
public class VmCostPeriodVm
{
    public long VmCostPeriodVmId { get; set; }
    public string BillingPeriod { get; set; } = string.Empty;
    public string VmResourceId { get; set; } = string.Empty;
    public string VmName { get; set; } = string.Empty;
    public string? SubscriptionName { get; set; }
    public string? ResourceGroup { get; set; }
    public string? Application { get; set; }
    public string? Env { get; set; }
    public string? Size { get; set; }
}

/// <summary>
/// Custo alocado a uma VM, por categoria e recurso de origem.
/// Mapeado para: cost.VmCostAllocation.
/// </summary>
public class VmCostAllocation
{
    public long VmCostAllocationId { get; set; }
    public string BillingPeriod { get; set; } = string.Empty;
    public string VmResourceId { get; set; } = string.Empty;
    public string Category { get; set; } = string.Empty;
    public string? ResourceId { get; set; }
    public string? ResourceName { get; set; }
    public decimal Cost { get; set; }
    public string? Note { get; set; }
}

/// <summary>
/// Custo nao alocado a VMs, com o motivo. Mapeado para: cost.VmCostUnallocated.
/// </summary>
public class VmCostUnallocated
{
    public long VmCostUnallocatedId { get; set; }
    public string BillingPeriod { get; set; } = string.Empty;
    public string Reason { get; set; } = string.Empty;
    public string? SubscriptionName { get; set; }
    public string? ResourceType { get; set; }
    public string? ResourceName { get; set; }
    public decimal Cost { get; set; }
}
