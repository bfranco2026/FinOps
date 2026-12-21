namespace AzureFinOps.Application.VmCosts.Models;

/// <summary>
/// Natureza do valor de uma categoria (ver Docs/Metodologia_Custo_por_VM.md, "Regras de alocacao").
/// </summary>
public static class VmCostBasis
{
    /// <summary>Custo medido diretamente no recurso da VM.</summary>
    public const string Direct = "Direct";

    /// <summary>Compra da reserva rateada pelas horas medidas de uso.</summary>
    public const string UsageBased = "UsageBased";

    /// <summary>Custo real do vault dividido entre as VMs por criterio de rateio.</summary>
    public const string AllocationRule = "AllocationRule";
}

public sealed record VmCostCategoryDefinition(string Name, string Basis);

/// <summary>
/// As 11 categorias da aba Cost_per_VM, na ordem fixa do Excel do VMInventory.
/// </summary>
public static class VmCostCategories
{
    public const string ComputePayg = "Compute (PAYG)";
    public const string ReservationAmortized = "Reservation (amortized)";
    public const string OsLicense = "OS License";
    public const string Disks = "Disks";
    public const string PublicIp = "Public IP";
    public const string NetworkVm = "Network (VM)";
    public const string BackupProtectedInstance = "Backup - protected instance";
    public const string BackupStorage = "Backup - storage";
    public const string BackupRestorePoints = "Backup - restore points";
    public const string AsrReplicaDisks = "ASR - replica disks";
    public const string AsrVaultLicense = "ASR - vault license";

    public static IReadOnlyList<VmCostCategoryDefinition> All { get; } =
    [
        new(ComputePayg, VmCostBasis.Direct),
        new(ReservationAmortized, VmCostBasis.UsageBased),
        new(OsLicense, VmCostBasis.Direct),
        new(Disks, VmCostBasis.Direct),
        new(PublicIp, VmCostBasis.Direct),
        new(NetworkVm, VmCostBasis.Direct),
        new(BackupProtectedInstance, VmCostBasis.AllocationRule),
        new(BackupStorage, VmCostBasis.AllocationRule),
        new(BackupRestorePoints, VmCostBasis.Direct),
        new(AsrReplicaDisks, VmCostBasis.Direct),
        new(AsrVaultLicense, VmCostBasis.AllocationRule),
    ];

    /// <summary>Valores das 11 categorias na mesma ordem de <see cref="All"/>.</summary>
    public static decimal[] ToArray(IVmCostCategoryValues values) =>
    [
        values.ComputePayg,
        values.ReservationAmortized,
        values.OsLicense,
        values.Disks,
        values.PublicIp,
        values.NetworkVm,
        values.BackupProtectedInstance,
        values.BackupStorage,
        values.BackupRestorePoints,
        values.AsrReplicaDisks,
        values.AsrVaultLicense,
    ];
}

/// <summary>
/// Colunas de custo comuns a uma linha da Cost_per_VM e a sua linha de Total.
/// </summary>
public interface IVmCostCategoryValues
{
    decimal ComputePayg { get; }
    decimal ReservationAmortized { get; }
    decimal OsLicense { get; }
    decimal Disks { get; }
    decimal PublicIp { get; }
    decimal NetworkVm { get; }
    decimal BackupProtectedInstance { get; }
    decimal BackupStorage { get; }
    decimal BackupRestorePoints { get; }
    decimal AsrReplicaDisks { get; }
    decimal AsrVaultLicense { get; }
    decimal VmTotal { get; }
    decimal TotalExclAsr { get; }
}
