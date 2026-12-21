using AzureFinOps.Application.VmCosts.Models;

namespace AzureFinOps.Tests.VmCosts;

internal static class TestData
{
    public static VmCostPerVmDto Vm(
        string name,
        decimal compute = 0m,
        decimal reservation = 0m,
        decimal asrReplica = 0m,
        decimal asrVault = 0m,
        string? subscription = "Prod",
        string? application = "App")
    {
        var total = compute + reservation + asrReplica + asrVault;
        return new VmCostPerVmDto(
            $"/subscriptions/x/resourcegroups/rg/providers/microsoft.compute/virtualmachines/{name.ToLowerInvariant()}",
            name,
            subscription,
            "rg-1",
            application,
            "PRD",
            "Standard_D4s_v5",
            compute,
            reservation,
            0m,
            0m,
            0m,
            0m,
            0m,
            0m,
            0m,
            asrReplica,
            asrVault,
            total,
            total - asrReplica - asrVault);
    }

    public static VmCostSummaryDto Summary(
        string billingPeriod = "202611",
        IReadOnlyList<string>? reservationOrders = null,
        string inventoryCoverage = "Full")
    {
        var categories = VmCostCategories.All
            .Select((c, i) => new VmCostCategoryDto(c.Name, c.Basis, i == 0 ? 750m : i == 1 ? 250m : 0m, i == 0 ? 0.75m : i == 1 ? 0.25m : 0m))
            .ToList();

        return new VmCostSummaryDto(
            billingPeriod,
            new DateOnly(2026, 12, 6),
            new DateTime(2026, 12, 6, 10, 30, 0, DateTimeKind.Utc),
            inventoryCoverage,
            new DateOnly(2026, 11, 1),
            new DateOnly(2026, 11, 30),
            [new VmCostSourceRunDto("swmintl-focus-cost", "run;1", "2026-12-04T03:00:00Z")],
            2,
            new VmCostSummaryTotalsDto(1000m, 500m, 1500m, 1500m, 0m),
            categories,
            [new VmCostTopVmDto("/vm/a", "vm-a", "Prod", 600m), new VmCostTopVmDto("/vm/b", "vm-b", "Dev", 400m)],
            [new VmCostUnallocatedReasonDto("Shared service", 500m)],
            reservationOrders ?? [],
            []);
    }

    public static async IAsyncEnumerable<T> ToAsync<T>(IEnumerable<T> items)
    {
        foreach (var item in items)
        {
            await Task.Yield();
            yield return item;
        }
    }
}
