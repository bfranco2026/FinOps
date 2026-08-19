using AzureFinOps.Application.Advisors.Abstractions;
using AzureFinOps.Application.Advisors.Models;
using AzureFinOps.Data;
using AzureFinOps.Data.Entities;
using Microsoft.EntityFrameworkCore;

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

    private readonly AzureFinOpsDbContext _dbContext;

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

        var inventoryLookup = inventoryRows
            .Where(x => !string.IsNullOrWhiteSpace(x.ResourceId))
            .GroupBy(x => NormalizeKey(x.ResourceId))
            .ToDictionary(group => group.Key, group => group.OrderByDescending(x => x.LastInventoryDateUtc).First());

        var sqlVmLookupByVmId = inventoryRows
            .Where(x => !string.IsNullOrWhiteSpace(x.VmResourceId))
            .Where(x => string.Equals(x.ResourceType, "Microsoft.SqlVirtualMachine/sqlVirtualMachines", StringComparison.OrdinalIgnoreCase))
            .GroupBy(x => NormalizeKey(x.VmResourceId))
            .ToDictionary(group => group.Key, group => group.OrderByDescending(x => x.LastInventoryDateUtc).First());

        var resourceRows = costRows
            .Where(x => !string.IsNullOrWhiteSpace(x.ResourceId))
            .GroupBy(x => NormalizeKey(x.ResourceId))
            .Select(group => BuildResourceRow(group, inventoryLookup, sqlVmLookupByVmId))
            .Where(row => row is not null)
            .Select(row => row!)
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

    private static HybridBenefitResourceDto? BuildResourceRow(
        IGrouping<string, CostFact> group,
        IReadOnlyDictionary<string, AzureInventory> inventoryLookup,
        IReadOnlyDictionary<string, AzureInventory> sqlVmLookupByVmId)
    {
        var first = group.First();
        inventoryLookup.TryGetValue(group.Key, out var inventory);
        sqlVmLookupByVmId.TryGetValue(group.Key, out var sqlVmInventory);

        // Prefer SQL VM metadata when the cost line belongs to a VM linked to SQL IaaS.
        inventory = sqlVmInventory ?? inventory;

        var resourceType = inventory?.ResourceType ?? first.ResourceType;
        var resourceFamily = ResolveResourceFamily(
            resourceType,
            inventory?.LicenseType,
            inventory?.HybridBenefitEnabled ?? false,
            inventory?.OperatingSystem);
        var hybridBenefitEnabled = ResolveHybridBenefitEnabled(resourceFamily, inventory?.LicenseType, inventory?.HybridBenefitEnabled ?? false);
        var currentCost = RoundMoney(group.Sum(row => row.EffectiveCost ?? row.BilledCost ?? 0m));
        var estimatedCostWithoutAhbRaw = group.Sum(row => row.ListCost ?? row.EffectiveCost ?? row.BilledCost ?? 0m);
        // Keep a coherent no-AHB baseline: it cannot be lower than observed effective cost.
        var estimatedCostWithoutAhb = RoundMoney(Math.Max(estimatedCostWithoutAhbRaw, currentCost));
        var savings = RoundMoney(Math.Max(estimatedCostWithoutAhb - currentCost, 0m));
        var savingsPercent = currentCost <= 0 ? 0 : decimal.Round(savings / currentCost * 100m, 1);
        var annualSavings = RoundMoney(savings * 12m);
        var recommendationScore = ResolveRecommendationScore(annualSavings, resourceFamily, hybridBenefitEnabled);
        var recommendationLabel = ResolveRecommendationLabel(annualSavings);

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
            inventory?.SqlEdition,
            inventory?.SqlServiceTier,
            currentCost,
            estimatedCostWithoutAhb,
            savings,
            savingsPercent,
            annualSavings,
            recommendationScore,
            recommendationLabel,
            inventory?.LastInventoryDateUtc);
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
}