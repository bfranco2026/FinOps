using AzureFinOps.Application.Advisors.Abstractions;
using AzureFinOps.Application.Advisors.Models;
using AzureFinOps.Data;
using AzureFinOps.Data.Entities;
using Microsoft.EntityFrameworkCore;
using System.Text.RegularExpressions;

namespace AzureFinOps.Infrastructure.Advisors;

public class AdvisorQueryService : IAdvisorQueryService
{
    private static readonly string[] EligibleFamilies =
    [
        "Windows VM",
        "SQL VM",
        "Azure SQL Database",
        "SQL Managed Instance",
    ];

    // Captures the edition word immediately after the 4-digit OS year, e.g.
    // "WindowsServer 2022-datacenter-azure-edition" → "Datacenter"
    // "2019-Datacenter" → "Datacenter"
    private static readonly Regex WindowsEditionPattern =
        new(@"\d{4}[\- ]([a-zA-Z]+)", RegexOptions.IgnoreCase | RegexOptions.Compiled);

    private readonly AzureFinOpsDbContext _dbContext;

    private sealed record RetailVmPriceBaseline(decimal BaseUnitPrice, decimal WindowsUnitPrice);

    public AdvisorQueryService(AzureFinOpsDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<HybridBenefitDashboardDto> GetHybridBenefitDashboardAsync(
        HybridBenefitQueryParameters query,
        CancellationToken cancellationToken = default)
    {
        var billingPeriod = NormalizeBillingPeriod(query.BillingPeriod) ?? DateTime.UtcNow.ToString("yyyyMM");

        var costRows = await _dbContext.CostFacts
            .AsNoTracking()
            .Where(x => x.BillingPeriod == billingPeriod)
            .Where(x => string.IsNullOrWhiteSpace(query.SubscriptionName) || x.SubscriptionName == query.SubscriptionName)
            .ToListAsync(cancellationToken);

        var inventoryRows = await _dbContext.AzureInventories
            .AsNoTracking()
            .ToListAsync(cancellationToken);

        var retailVmPriceLookup = await BuildRetailVmPriceLookupAsync(cancellationToken);

        var inventoryLookup = inventoryRows
            .Where(x => !string.IsNullOrWhiteSpace(x.ResourceId))
            .GroupBy(x => NormalizeKey(x.ResourceId))
            .ToDictionary(group => group.Key, group => group.OrderByDescending(x => x.LastInventoryDateUtc).First());

        var sqlVmLookupByVmId = inventoryRows
            .Where(x => !string.IsNullOrWhiteSpace(x.VmResourceId))
            .Where(x => string.Equals(x.ResourceType, "Microsoft.SqlVirtualMachine/sqlVirtualMachines", StringComparison.OrdinalIgnoreCase))
            .GroupBy(x => NormalizeKey(x.VmResourceId))
            .ToDictionary(group => group.Key, group => group.OrderByDescending(x => x.LastInventoryDateUtc).First());

        // Fallback for SQL VM records that lack VmResourceId (stale data):
        // match by SubscriptionId + ResourceName (case-insensitive).
        var sqlVmLookupByName = inventoryRows
            .Where(x => string.IsNullOrWhiteSpace(x.VmResourceId))
            .Where(x => string.Equals(x.ResourceType, "Microsoft.SqlVirtualMachine/sqlVirtualMachines", StringComparison.OrdinalIgnoreCase))
            .Where(x => !string.IsNullOrWhiteSpace(x.SubscriptionId) && !string.IsNullOrWhiteSpace(x.ResourceName))
            .GroupBy(x => NormalizeKey($"{x.SubscriptionId}|{x.ResourceName}"))
            .ToDictionary(group => group.Key, group => group.OrderByDescending(x => x.LastInventoryDateUtc).First());

        var resourceRows = costRows
            .Where(x => !string.IsNullOrWhiteSpace(x.ResourceId))
            .GroupBy(x => NormalizeKey(x.ResourceId))
            .SelectMany(group => BuildResourceRows(group, inventoryLookup, sqlVmLookupByVmId, sqlVmLookupByName, retailVmPriceLookup))
            .Where(row => EligibleFamilies.Contains(row.ResourceFamily, StringComparer.OrdinalIgnoreCase))
            .Where(row => string.IsNullOrWhiteSpace(query.ResourceFamily) || string.Equals(row.ResourceFamily, query.ResourceFamily, StringComparison.OrdinalIgnoreCase))
            .Where(row => string.IsNullOrWhiteSpace(query.AhbState) || MatchesAhbState(row, query.AhbState))
            .OrderByDescending(row => row.AnnualSavings)
            .ThenByDescending(row => row.CurrentCost)
            .ToList();

        var enabledResources = resourceRows.Where(row => row.HybridBenefitEnabled).ToList();

        var summary = new HybridBenefitSummaryDto(
            billingPeriod,
            resourceRows.Count,
            resourceRows.Count,
            enabledResources.Count,
            resourceRows.Count == 0 ? 0 : decimal.Round((decimal)enabledResources.Count / resourceRows.Count * 100m, 1),
            decimal.Round(resourceRows.Sum(row => row.CurrentCost), 2),
            decimal.Round(resourceRows.Sum(row => row.EstimatedCostWithoutAhb), 2),
            decimal.Round(resourceRows.Sum(row => row.Savings), 2),
            decimal.Round(resourceRows.Sum(row => row.AnnualSavings), 2),
            resourceRows.Count(row => row.RecommendationLabel == "Strong candidate"),
            resourceRows.Count(row => row.RecommendationLabel == "Evaluate"));

        var families = resourceRows
            .GroupBy(row => row.ResourceFamily)
            .OrderByDescending(group => group.Sum(row => row.Savings))
            .ThenBy(group => group.Key)
            .Select(group => new HybridBenefitFamilyDto(
                group.Key,
                group.Count(),
                group.Count(row => row.HybridBenefitEnabled),
                decimal.Round(group.Sum(row => row.CurrentCost), 2),
                decimal.Round(group.Sum(row => row.EstimatedCostWithoutAhb), 2),
                decimal.Round(group.Sum(row => row.Savings), 2)))
            .ToList();

        var subscriptions = resourceRows
            .Select(row => row.SubscriptionName)
            .Where(value => !string.IsNullOrWhiteSpace(value))
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .OrderBy(value => value)
            .Cast<string>()
            .ToList();

        return new HybridBenefitDashboardDto(
            summary,
            families,
            resourceRows,
            resourceRows.Take(10).ToList(),
            subscriptions);
    }

    private static IEnumerable<HybridBenefitResourceDto> BuildResourceRows(
        IGrouping<string, CostFact> group,
        IReadOnlyDictionary<string, AzureInventory> inventoryLookup,
        IReadOnlyDictionary<string, AzureInventory> sqlVmLookupByVmId,
        IReadOnlyDictionary<string, AzureInventory> sqlVmLookupByName,
        IReadOnlyDictionary<string, RetailVmPriceBaseline> retailVmPriceLookup)
    {
        var first = group.First();
        inventoryLookup.TryGetValue(group.Key, out var vmInventory);

        // Primary match: SQL VM linked via VmResourceId pointing to this Windows VM's resource ID.
        sqlVmLookupByVmId.TryGetValue(group.Key, out var sqlVmInventory);

        // Fallback match: SQL VM record has no VmResourceId (stale data from older collector run).
        // Match by same SubscriptionId + ResourceName (case-insensitive).
        if (sqlVmInventory is null && vmInventory is not null
            && !string.IsNullOrWhiteSpace(vmInventory.SubscriptionId)
            && !string.IsNullOrWhiteSpace(vmInventory.ResourceName))
        {
            var nameKey = NormalizeKey($"{vmInventory.SubscriptionId}|{vmInventory.ResourceName}");
            sqlVmLookupByName.TryGetValue(nameKey, out sqlVmInventory);
        }

        var baseRow = BuildSingleResourceRow(group, first, vmInventory, retailVmPriceLookup);
        if (baseRow is not null)
        {
            yield return baseRow;
        }

        // For VMs that run SQL Server, also emit a dedicated SQL VM row with SQL licensing info.
        if (sqlVmInventory is not null && !string.IsNullOrWhiteSpace(sqlVmInventory.ResourceId))
        {
            yield return BuildSqlVmRow(first, vmInventory, sqlVmInventory);
        }
    }

    private static HybridBenefitResourceDto? BuildSingleResourceRow(
        IGrouping<string, CostFact> group,
        CostFact first,
        AzureInventory? inventory,
        IReadOnlyDictionary<string, RetailVmPriceBaseline> retailVmPriceLookup)
    {
        var resourceType = inventory?.ResourceType ?? first.ResourceType;
        var resourceFamily = ResolveResourceFamily(
            resourceType,
            inventory?.LicenseType,
            inventory?.HybridBenefitEnabled ?? false,
            inventory?.OperatingSystem);
        var hybridBenefitEnabled = ResolveHybridBenefitEnabled(resourceFamily, inventory?.LicenseType, inventory?.HybridBenefitEnabled ?? false);
        var currentCost = RoundMoney(group.Sum(row => row.EffectiveCost ?? row.BilledCost ?? 0m));
        var estimatedCostWithoutAhbRaw = group.Sum(row => row.ListCost ?? row.EffectiveCost ?? row.BilledCost ?? 0m);
        var retailEstimatedCostWithoutAhb = ResolveRetailEstimatedCostWithoutAhb(
            resourceFamily,
            hybridBenefitEnabled,
            currentCost,
            inventory?.Sku,
            inventory?.Location ?? first.RegionName,
            retailVmPriceLookup);

        if (retailEstimatedCostWithoutAhb.HasValue)
        {
            estimatedCostWithoutAhbRaw = Math.Max(estimatedCostWithoutAhbRaw, retailEstimatedCostWithoutAhb.Value);
        }

        // Keep a coherent no-AHB baseline: it cannot be lower than observed effective cost.
        var estimatedCostWithoutAhb = RoundMoney(Math.Max(estimatedCostWithoutAhbRaw, currentCost));
        var savings = RoundMoney(Math.Max(estimatedCostWithoutAhb - currentCost, 0m));
        var savingsPercent = currentCost <= 0 ? 0 : decimal.Round(savings / currentCost * 100m, 1);
        var annualSavings = RoundMoney(savings * 12m);
        var recommendationScore = ResolveRecommendationScore(annualSavings, resourceFamily, hybridBenefitEnabled);
        var recommendationLabel = ResolveRecommendationLabel(annualSavings);

        // For Windows VMs extract edition from the OS version string (e.g. "Datacenter");
        // for SQL-family resources use the SqlEdition field from inventory.
        var edition = string.Equals(resourceFamily, "Windows VM", StringComparison.OrdinalIgnoreCase)
            ? ExtractWindowsEdition(inventory?.OperatingSystem)
            : inventory?.SqlEdition;

        return new HybridBenefitResourceDto(
            group.Key,
            first.ResourceName,
            resourceType,
            inventory?.SubscriptionName ?? first.SubscriptionName,
            inventory?.ResourceGroup ?? first.ResourceGroup,
            inventory?.Location ?? first.RegionName,
            inventory?.Sku,
            inventory?.VCpuCount,
            inventory?.MemoryGB,
            inventory?.LicenseType,
            hybridBenefitEnabled,
            resourceFamily,
            edition,
            inventory?.SqlServiceTier,
            inventory?.OperatingSystem,
            currentCost,
            estimatedCostWithoutAhb,
            savings,
            savingsPercent,
            annualSavings,
            recommendationScore,
            recommendationLabel,
            inventory?.LastInventoryDateUtc);
    }

    private static HybridBenefitResourceDto BuildSqlVmRow(
        CostFact first,
        AzureInventory? vmInventory,
        AzureInventory sqlVmInventory)
    {
        var hybridBenefitEnabled = sqlVmInventory.HybridBenefitEnabled
            || string.Equals(sqlVmInventory.LicenseType, "AHUB", StringComparison.OrdinalIgnoreCase);

        return new HybridBenefitResourceDto(
            sqlVmInventory.ResourceId,
            first.ResourceName,
            sqlVmInventory.ResourceType,
            sqlVmInventory.SubscriptionName ?? first.SubscriptionName,
            sqlVmInventory.ResourceGroup ?? first.ResourceGroup,
            sqlVmInventory.Location ?? first.RegionName,
            vmInventory?.Sku,
            vmInventory?.VCpuCount,
            vmInventory?.MemoryGB,
            sqlVmInventory.LicenseType,
            hybridBenefitEnabled,
            "SQL VM",
            sqlVmInventory.SqlEdition,
            sqlVmInventory.SqlServiceTier,
            null,
            0m, 0m, 0m, 0m, 0m,
            25,
            "N/A",
            sqlVmInventory.LastInventoryDateUtc);
    }

    private async Task<IReadOnlyDictionary<string, RetailVmPriceBaseline>> BuildRetailVmPriceLookupAsync(CancellationToken cancellationToken)
    {
        var latestSnapshot = await _dbContext.AzureRetailPrices
            .AsNoTracking()
            .OrderByDescending(x => x.SnapshotDateUtc)
            .Select(x => (DateTime?)x.SnapshotDateUtc)
            .FirstOrDefaultAsync(cancellationToken);

        if (!latestSnapshot.HasValue)
        {
            return new Dictionary<string, RetailVmPriceBaseline>(StringComparer.OrdinalIgnoreCase);
        }

        var snapshotDate = latestSnapshot.Value.Date;

        var retailRows = await _dbContext.AzureRetailPrices
            .AsNoTracking()
            .Where(x => x.SnapshotDateUtc.Date == snapshotDate)
            .Where(x => x.Type == "Consumption")
            .Where(x => x.CurrencyCode == "USD")
            .Where(x => !string.IsNullOrWhiteSpace(x.ArmRegionName) && !string.IsNullOrWhiteSpace(x.ArmSkuName))
            .Where(x => x.UnitPrice > 0)
            .ToListAsync(cancellationToken);

        return retailRows
            .GroupBy(x => BuildRetailLookupKey(x.ArmRegionName, x.ArmSkuName))
            .Select(group =>
            {
                var windowsPrice = group
                    .Where(x => IsWindowsRetailRow(x.ProductName, x.MeterName))
                    .OrderByDescending(x => x.IsPrimaryMeterRegion)
                    .ThenByDescending(x => x.EffectiveStartDate)
                    .Select(x => x.UnitPrice)
                    .FirstOrDefault();

                var basePrice = group
                    .Where(x => !IsWindowsRetailRow(x.ProductName, x.MeterName))
                    .OrderByDescending(x => x.IsPrimaryMeterRegion)
                    .ThenByDescending(x => x.EffectiveStartDate)
                    .Select(x => x.UnitPrice)
                    .FirstOrDefault();

                return new
                {
                    Key = group.Key,
                    BaseUnitPrice = basePrice,
                    WindowsUnitPrice = windowsPrice,
                };
            })
            .Where(x => x.BaseUnitPrice > 0 && x.WindowsUnitPrice > x.BaseUnitPrice)
            .ToDictionary(
                x => x.Key,
                x => new RetailVmPriceBaseline(x.BaseUnitPrice, x.WindowsUnitPrice),
                StringComparer.OrdinalIgnoreCase);
    }

    private static decimal? ResolveRetailEstimatedCostWithoutAhb(
        string resourceFamily,
        bool hybridBenefitEnabled,
        decimal currentCost,
        string? sku,
        string? region,
        IReadOnlyDictionary<string, RetailVmPriceBaseline> retailVmPriceLookup)
    {
        if (!hybridBenefitEnabled || currentCost <= 0)
        {
            return null;
        }

        if (!string.Equals(resourceFamily, "Windows VM", StringComparison.OrdinalIgnoreCase))
        {
            return null;
        }

        var key = BuildRetailLookupKey(region, sku);
        if (string.IsNullOrWhiteSpace(key) || !retailVmPriceLookup.TryGetValue(key, out var baseline))
        {
            return null;
        }

        if (baseline.BaseUnitPrice <= 0 || baseline.WindowsUnitPrice <= baseline.BaseUnitPrice)
        {
            return null;
        }

        var multiplier = baseline.WindowsUnitPrice / baseline.BaseUnitPrice;
        return RoundMoney(currentCost * multiplier);
    }

    private static bool IsWindowsRetailRow(string? productName, string? meterName)
    {
        var combined = $"{productName} {meterName}";
        return combined.Contains("Windows", StringComparison.OrdinalIgnoreCase);
    }

    private static string BuildRetailLookupKey(string? armRegionName, string? armSkuName)
    {
        var normalizedRegion = NormalizeRetailRegion(armRegionName);
        var normalizedSku = NormalizeRetailSku(armSkuName);

        if (string.IsNullOrWhiteSpace(normalizedRegion) || string.IsNullOrWhiteSpace(normalizedSku))
        {
            return string.Empty;
        }

        return $"{normalizedRegion}|{normalizedSku}";
    }

    private static string NormalizeRetailRegion(string? value)
        => NormalizeAlphaNumericKey(value);

    private static string NormalizeRetailSku(string? value)
        => NormalizeAlphaNumericKey(value);

    private static string NormalizeAlphaNumericKey(string? value)
    {
        if (string.IsNullOrWhiteSpace(value))
        {
            return string.Empty;
        }

        var filtered = value
            .Where(char.IsLetterOrDigit)
            .ToArray();

        return new string(filtered).ToUpperInvariant();
    }

    private static bool MatchesAhbState(HybridBenefitResourceDto row, string ahbState)
    {
        return ahbState.Trim().ToLowerInvariant() switch
        {
            "enabled" => row.HybridBenefitEnabled,
            "disabled" => EligibleFamilies.Contains(row.ResourceFamily, StringComparer.OrdinalIgnoreCase) && !row.HybridBenefitEnabled,
            "eligible" => EligibleFamilies.Contains(row.ResourceFamily, StringComparer.OrdinalIgnoreCase),
            _ => true,
        };
    }

    private static string ResolveResourceFamily(
        string? resourceType,
        string? licenseType,
        bool hybridBenefitEnabled,
        string? operatingSystem)
    {
        if (string.Equals(resourceType, "Microsoft.Compute/virtualMachines", StringComparison.OrdinalIgnoreCase))
        {
            var isWindows = !string.IsNullOrWhiteSpace(operatingSystem)
                && operatingSystem.Contains("windows", StringComparison.OrdinalIgnoreCase);

            var isWindowsLicense = string.Equals(licenseType, "Windows_Server", StringComparison.OrdinalIgnoreCase);

            return isWindows || isWindowsLicense ? "Windows VM" : "Other";
        }

        if (string.Equals(resourceType, "Microsoft.SqlVirtualMachine/sqlVirtualMachines", StringComparison.OrdinalIgnoreCase))
        {
            return "SQL VM";
        }

        if (string.Equals(resourceType, "Microsoft.Sql/servers/databases", StringComparison.OrdinalIgnoreCase))
        {
            return "Azure SQL Database";
        }

        if (string.Equals(resourceType, "Microsoft.Sql/managedInstances", StringComparison.OrdinalIgnoreCase))
        {
            return "SQL Managed Instance";
        }

        if (hybridBenefitEnabled)
        {
            return "Windows VM";
        }

        if (!string.IsNullOrWhiteSpace(licenseType) && licenseType.Equals("AHUB", StringComparison.OrdinalIgnoreCase))
        {
            return "SQL VM";
        }

        return "Other";
    }

    private static bool ResolveHybridBenefitEnabled(string resourceFamily, string? licenseType, bool inventoryFlag)
    {
        if (inventoryFlag)
        {
            return true;
        }

        return resourceFamily switch
        {
            "Windows VM" => string.Equals(licenseType, "Windows_Server", StringComparison.OrdinalIgnoreCase),
            "SQL VM" => string.Equals(licenseType, "AHUB", StringComparison.OrdinalIgnoreCase),
            "Azure SQL Database" => string.Equals(licenseType, "BasePrice", StringComparison.OrdinalIgnoreCase),
            "SQL Managed Instance" => string.Equals(licenseType, "BasePrice", StringComparison.OrdinalIgnoreCase),
            _ => false,
        };
    }

    private static int ResolveRecommendationScore(decimal annualSavings, string resourceFamily, bool hybridBenefitEnabled)
    {
        var score = annualSavings switch
        {
            >= 1000m => 90,
            >= 500m => 70,
            >= 200m => 50,
            _ => 25,
        };

        if (string.Equals(resourceFamily, "SQL VM", StringComparison.OrdinalIgnoreCase)
            || string.Equals(resourceFamily, "Azure SQL Database", StringComparison.OrdinalIgnoreCase)
            || string.Equals(resourceFamily, "SQL Managed Instance", StringComparison.OrdinalIgnoreCase))
        {
            score += 5;
        }

        if (hybridBenefitEnabled)
        {
            score += 5;
        }

        return Math.Min(score, 100);
    }

    private static string ResolveRecommendationLabel(decimal annualSavings)
    {
        if (annualSavings >= 1000m)
        {
            return "Strong candidate";
        }

        if (annualSavings >= 500m)
        {
            return "Evaluate";
        }

        if (annualSavings >= 200m)
        {
            return "Low priority";
        }

        return "Not recommended";
    }

    private static string NormalizeKey(string? value)
        => value?.Trim().ToUpperInvariant() ?? string.Empty;

    private static string? NormalizeBillingPeriod(string? billingPeriod)
    {
        if (string.IsNullOrWhiteSpace(billingPeriod))
        {
            return null;
        }

        var digits = new string(billingPeriod.Where(char.IsDigit).ToArray());
        return digits.Length == 6 ? digits : null;
    }

    private static decimal RoundMoney(decimal value) => decimal.Round(value, 2);

    /// <summary>
    /// Extracts the Windows edition from an OS version string stored in OperatingSystem.
    /// Examples:
    ///   "WindowsServer 2022-datacenter-azure-edition" → "Datacenter"
    ///   "2019-Datacenter"                             → "Datacenter"
    ///   "Windows"                                     → null
    /// </summary>
    private static string? ExtractWindowsEdition(string? osVersion)
    {
        if (string.IsNullOrWhiteSpace(osVersion)) return null;
        var match = WindowsEditionPattern.Match(osVersion);
        if (!match.Success) return null;
        var raw = match.Groups[1].Value;
        return char.ToUpperInvariant(raw[0]) + raw[1..].ToLowerInvariant();
    }
}