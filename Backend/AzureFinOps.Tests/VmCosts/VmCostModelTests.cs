using AzureFinOps.Application.VmCosts.Models;
using AzureFinOps.Infrastructure.VmCosts;

namespace AzureFinOps.Tests.VmCosts;

public class VmCostModelTests
{
    [Fact]
    public void Categories_All_HasElevenInExcelOrderWithBasis()
    {
        var expected = new (string Name, string Basis)[]
        {
            ("Compute (PAYG)", "Direct"),
            ("Reservation (amortized)", "UsageBased"),
            ("OS License", "Direct"),
            ("Disks", "Direct"),
            ("Public IP", "Direct"),
            ("Network (VM)", "Direct"),
            ("Backup - protected instance", "AllocationRule"),
            ("Backup - storage", "AllocationRule"),
            ("Backup - restore points", "Direct"),
            ("ASR - replica disks", "Direct"),
            ("ASR - vault license", "AllocationRule"),
        };

        Assert.Equal(expected, VmCostCategories.All.Select(c => (c.Name, c.Basis)).ToArray());
    }

    [Theory]
    [InlineData("vmTotal", "VmTotal")]
    [InlineData("VMNAME", "VmName")]
    [InlineData("subscriptionName", "SubscriptionName")]
    [InlineData(null, "VmTotal")]
    [InlineData("", "VmTotal")]
    public void SortTryGetColumn_WhitelistedField_ReturnsViewColumn(string? sortBy, string expected)
    {
        Assert.True(VmCostPerVmSort.TryGetColumn(sortBy, out var column));
        Assert.Equal(expected, column);
    }

    [Theory]
    [InlineData("Status")]
    [InlineData("BillingPeriod")]
    [InlineData("VmTotal]; SELECT 1 --")]
    public void SortTryGetColumn_UnknownField_ReturnsFalse(string sortBy)
    {
        Assert.False(VmCostPerVmSort.TryGetColumn(sortBy, out var column));
        Assert.Equal(string.Empty, column);
    }

    [Fact]
    public void ParseSourceRuns_ValidJson_ReadsAllKeys()
    {
        var runs = VmCostSummaryJson.ParseSourceRuns(
            """[{"exportName":"swmintl-focus-cost","runId":"abc","runSubmittedUtc":"2026-12-04T03:00:00Z"},{"ExportName":"x","runId":null}]""");

        Assert.Equal(2, runs.Count);
        Assert.Equal(new VmCostSourceRunDto("swmintl-focus-cost", "abc", "2026-12-04T03:00:00Z"), runs[0]);
        Assert.Equal(new VmCostSourceRunDto("x", null, null), runs[1]);
    }

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("not json")]
    [InlineData("{\"a\":1}")]
    public void ParseSourceRuns_EmptyOrInvalid_ReturnsEmpty(string? json)
    {
        Assert.Empty(VmCostSummaryJson.ParseSourceRuns(json));
    }

    [Fact]
    public void ParseStringArray_ValidJson_ReturnsNonEmptyValues()
    {
        var orders = VmCostSummaryJson.ParseStringArray("""["/order/1", "", null, "/order/2"]""");

        Assert.Equal(["/order/1", "/order/2"], orders);
    }

    [Theory]
    [InlineData(null)]
    [InlineData("[1,2]")]
    [InlineData("oops")]
    public void ParseStringArray_NullOrInvalid_ReturnsEmpty(string? json)
    {
        Assert.Empty(VmCostSummaryJson.ParseStringArray(json));
    }
}
