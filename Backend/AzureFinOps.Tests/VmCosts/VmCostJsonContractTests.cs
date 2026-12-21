using System.Text.Json;
using AzureFinOps.Application.VmCosts.Models;

namespace AzureFinOps.Tests.VmCosts;

/// <summary>Garante o formato JSON (camelCase, datas) consumido pelo frontend.</summary>
public class VmCostJsonContractTests
{
    private static readonly JsonSerializerOptions WebOptions = new(JsonSerializerDefaults.Web);

    [Fact]
    public void Serialize_Period_UsesCamelCaseAndIsoDates()
    {
        var dto = new VmCostPeriodDto("202611", new DateOnly(2026, 12, 6), new DateTime(2026, 12, 6, 10, 0, 0, DateTimeKind.Utc), "Partial", new DateOnly(2026, 11, 10), null);

        var json = JsonSerializer.Serialize(dto, WebOptions);

        Assert.Equal(
            """{"billingPeriod":"202611","closedOnDate":"2026-12-06","computedAtUtc":"2026-12-06T10:00:00Z","inventoryCoverage":"Partial","inventorySnapshotFrom":"2026-11-10","inventorySnapshotTo":null}""",
            json);
    }

    [Fact]
    public void Serialize_Summary_ExposesContractProperties()
    {
        using var document = JsonDocument.Parse(JsonSerializer.Serialize(TestData.Summary(), WebOptions));
        var root = document.RootElement;

        string[] expected =
        [
            "billingPeriod", "closedOnDate", "computedAtUtc", "inventoryCoverage", "inventorySnapshotFrom", "inventorySnapshotTo",
            "sourceRuns", "vmCount", "totals", "categories", "topVms", "unallocatedByReason", "reservationOrdersWithoutPurchase", "trend",
        ];
        Assert.Equal(expected, root.EnumerateObject().Select(p => p.Name).ToArray());
        Assert.Equal(
            ["allocated", "unallocated", "totalAccounted", "totalBilled", "difference"],
            root.GetProperty("totals").EnumerateObject().Select(p => p.Name).ToArray());
        Assert.Equal(
            ["category", "basis", "cost", "percentOfAllocated"],
            root.GetProperty("categories")[0].EnumerateObject().Select(p => p.Name).ToArray());
        Assert.Equal(
            ["exportName", "runId", "runSubmittedUtc"],
            root.GetProperty("sourceRuns")[0].EnumerateObject().Select(p => p.Name).ToArray());
    }

    [Fact]
    public void Serialize_PerVmRow_ExposesContractProperties()
    {
        using var document = JsonDocument.Parse(JsonSerializer.Serialize(TestData.Vm("vm-a", compute: 1.25m), WebOptions));

        string[] expected =
        [
            "vmResourceId", "vmName", "subscriptionName", "resourceGroup", "application", "env", "size",
            "computePayg", "reservationAmortized", "osLicense", "disks", "publicIp", "networkVm",
            "backupProtectedInstance", "backupStorage", "backupRestorePoints", "asrReplicaDisks", "asrVaultLicense",
            "vmTotal", "totalExclAsr",
        ];
        Assert.Equal(expected, document.RootElement.EnumerateObject().Select(p => p.Name).ToArray());
        Assert.Equal(1.25m, document.RootElement.GetProperty("computePayg").GetDecimal());
    }
}
