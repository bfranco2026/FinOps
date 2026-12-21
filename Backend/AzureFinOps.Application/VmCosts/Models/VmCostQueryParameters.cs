namespace AzureFinOps.Application.VmCosts.Models;

/// <summary>
/// Filtros da visao Cost_per_VM. billingPeriod e obrigatorio (AAAAMM) e precisa
/// estar publicado (cost.VmCostPeriodSummary.Status = 'Published').
/// </summary>
public sealed record VmCostQueryParameters(
    string? BillingPeriod = null,
    string? SubscriptionName = null,
    string? Application = null,
    string? Env = null,
    string? Search = null,
    string? SortBy = VmCostPerVmSort.DefaultSortBy,
    string? SortDir = VmCostPerVmSort.DefaultSortDir,
    int Skip = 0,
    int Take = 50);

/// <summary>
/// Whitelist de ordenacao da visao Cost_per_VM: nome da propriedade do DTO
/// (camelCase, case-insensitive) para a coluna de cost.vw_VmCostPerVm.
/// Entrada do usuario nunca e interpolada no SQL: apenas o valor deste mapa.
/// </summary>
public static class VmCostPerVmSort
{
    public const string DefaultSortBy = "vmTotal";
    public const string DefaultSortDir = "desc";
    public const int MaxTake = 500;

    private static readonly IReadOnlyDictionary<string, string> Columns =
        new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
        {
            ["vmResourceId"] = "VmResourceId",
            ["vmName"] = "VmName",
            ["subscriptionName"] = "SubscriptionName",
            ["resourceGroup"] = "ResourceGroup",
            ["application"] = "Application",
            ["env"] = "Env",
            ["size"] = "Size",
            ["computePayg"] = "ComputePayg",
            ["reservationAmortized"] = "ReservationAmortized",
            ["osLicense"] = "OsLicense",
            ["disks"] = "Disks",
            ["publicIp"] = "PublicIp",
            ["networkVm"] = "NetworkVm",
            ["backupProtectedInstance"] = "BackupProtectedInstance",
            ["backupStorage"] = "BackupStorage",
            ["backupRestorePoints"] = "BackupRestorePoints",
            ["asrReplicaDisks"] = "AsrReplicaDisks",
            ["asrVaultLicense"] = "AsrVaultLicense",
            ["vmTotal"] = "VmTotal",
            ["totalExclAsr"] = "TotalExclAsr",
        };

    public static IEnumerable<string> AllowedSortFields => Columns.Keys;

    /// <summary>Retorna a coluna da view para o campo informado (null/vazio = padrao).</summary>
    public static bool TryGetColumn(string? sortBy, out string column)
    {
        var key = string.IsNullOrWhiteSpace(sortBy) ? DefaultSortBy : sortBy.Trim();
        if (Columns.TryGetValue(key, out var found))
        {
            column = found;
            return true;
        }

        column = string.Empty;
        return false;
    }

    /// <summary>true = descendente. null/vazio = padrao (desc).</summary>
    public static bool TryParseDirection(string? sortDir, out bool descending)
    {
        var value = string.IsNullOrWhiteSpace(sortDir) ? DefaultSortDir : sortDir.Trim();
        if (value.Equals("desc", StringComparison.OrdinalIgnoreCase))
        {
            descending = true;
            return true;
        }

        if (value.Equals("asc", StringComparison.OrdinalIgnoreCase))
        {
            descending = false;
            return true;
        }

        descending = true;
        return false;
    }
}
