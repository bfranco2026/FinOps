using System.Text;
using AzureFinOps.Api.VmCosts;
using AzureFinOps.Application.VmCosts.Models;

namespace AzureFinOps.Tests.VmCosts;

public class VmCostCsvWriterTests
{
    private const string ExpectedPerVmHeader =
        "VM,Subscription,Resource group,Application,Env,Size,Compute (PAYG),Reservation (amortized),OS License,Disks,Public IP,"
        + "Network (VM),Backup - protected instance,Backup - storage,Backup - restore points,ASR - replica disks,ASR - vault license,"
        + "VM Total,Total excl. ASR";

    [Fact]
    public async Task WritePerVmAsync_AnyRows_StartsWithUtf8Bom()
    {
        var bytes = await WritePerVmBytesAsync([TestData.Vm("vm-a", compute: 1m)]);

        Assert.True(bytes.Length > 3);
        Assert.Equal(new byte[] { 0xEF, 0xBB, 0xBF }, bytes[..3]);
    }

    [Fact]
    public async Task WritePerVmAsync_AnyRows_WritesExactHeaderWithCommas()
    {
        var lines = await WritePerVmLinesAsync([]);

        Assert.Equal(ExpectedPerVmHeader, lines[0]);
    }

    [Fact]
    public async Task WritePerVmAsync_AnyRows_UsesCrLfLineEndings()
    {
        var text = DecodeWithoutBom(await WritePerVmBytesAsync([TestData.Vm("vm-a", compute: 1m)]));

        Assert.EndsWith("\r\n", text, StringComparison.Ordinal);
        Assert.DoesNotContain("\n", text.Replace("\r\n", string.Empty, StringComparison.Ordinal), StringComparison.Ordinal);
        Assert.Equal(3, text.Split("\r\n", StringSplitOptions.RemoveEmptyEntries).Length);
    }

    [Fact]
    public async Task WritePerVmAsync_DecimalValues_UsesDecimalPointSixPlacesNoThousands()
    {
        var lines = await WritePerVmLinesAsync([TestData.Vm("vm-a", compute: 1234.5678912m, reservation: 1000000m)]);
        var fields = lines[1].Split(',');

        Assert.Equal("1234.567891", fields[6]);
        Assert.Equal("1000000.000000", fields[7]);
        Assert.Equal("0.000000", fields[8]);
        Assert.Equal("1001234.567891", fields[17]);
    }

    [Fact]
    public async Task WritePerVmAsync_MultipleRows_WritesTotalRowWithColumnSums()
    {
        var lines = await WritePerVmLinesAsync(
        [
            TestData.Vm("vm-a", compute: 10.5m, asrReplica: 2m),
            TestData.Vm("vm-b", compute: 4.25m, reservation: 3m, asrVault: 1m),
        ]);

        Assert.Equal(4, lines.Count);
        var total = lines[3].Split(',');
        Assert.Equal(19, total.Length);
        Assert.Equal("Total", total[0]);
        Assert.All(total[1..6], f => Assert.Equal(string.Empty, f));
        Assert.Equal("14.750000", total[6]);
        Assert.Equal("3.000000", total[7]);
        Assert.Equal("2.000000", total[15]);
        Assert.Equal("1.000000", total[16]);
        Assert.Equal("20.750000", total[17]);
        Assert.Equal("17.750000", total[18]);
    }

    [Fact]
    public async Task WritePerVmAsync_NoRows_WritesHeaderAndZeroTotalRow()
    {
        var lines = await WritePerVmLinesAsync([]);

        Assert.Equal(2, lines.Count);
        Assert.StartsWith("Total,,,,,,0.000000,", lines[1], StringComparison.Ordinal);
    }

    [Fact]
    public async Task WritePerVmAsync_TextWithSeparatorOrQuote_QuotesAndDoublesQuotes()
    {
        var row = TestData.Vm("vm-a", compute: 1m, application: "Billing, \"Core\"");

        var lines = await WritePerVmLinesAsync([row]);

        Assert.Contains(",\"Billing, \"\"Core\"\"\",", lines[1], StringComparison.Ordinal);
    }

    [Fact]
    public async Task WritePerVmAsync_TextStartingWithFormulaChar_PrefixesApostrophe()
    {
        var row = TestData.Vm("vm-a", compute: 1m, application: "=HYPERLINK(\"x\")");

        var lines = await WritePerVmLinesAsync([row]);

        Assert.Contains(",\"'=HYPERLINK(\"\"x\"\")\",", lines[1], StringComparison.Ordinal);
    }

    [Theory]
    [InlineData("plain", "plain")]
    [InlineData("a,b", "\"a,b\"")]
    [InlineData("a;b", "a;b")]
    [InlineData("say \"hi\"", "\"say \"\"hi\"\"\"")]
    [InlineData("line1\r\nline2", "\"line1\r\nline2\"")]
    [InlineData("line1\nline2", "\"line1\nline2\"")]
    [InlineData("", "")]
    [InlineData(null, "")]
    public void Quote_SpecialCharacters_QuotesOnlyWhenNeeded(string? input, string expected)
    {
        Assert.Equal(expected, VmCostCsvWriter.Quote(input));
    }

    [Theory]
    [InlineData("0", "0.000000")]
    [InlineData("-12.3456785", "-12.345679")]
    [InlineData("0.0000004", "0.000000")]
    [InlineData("0.0000005", "0.000001")]
    [InlineData("98765432.1", "98765432.100000")]
    public void FormatDecimal_Values_InvariantDigitsWithDecimalPoint(string input, string expected)
    {
        var value = decimal.Parse(input, System.Globalization.CultureInfo.InvariantCulture);

        Assert.Equal(expected, VmCostCsvWriter.FormatDecimal(value));
    }

    [Fact]
    public void FileNames_BillingPeriod_UseYearDashMonth()
    {
        Assert.Equal("Cost_per_VM_2026-11.csv", VmCostCsvWriter.PerVmFileName("202611"));
        Assert.Equal("VM_Cost_Summary_2026-11.csv", VmCostCsvWriter.SummaryFileName("202611"));
    }

    [Fact]
    public async Task WriteSummaryAsync_Summary_WritesSectionsInExcelLayout()
    {
        var lines = await WriteSummaryLinesAsync(TestData.Summary(reservationOrders: ["/providers/microsoft.capacity/reservationorders/abc"]));

        Assert.Equal("Azure Cost per VM - November 2026", lines[0]);

        Assert.StartsWith("Source,Export runs: ", lines[1], StringComparison.Ordinal);
        Assert.Contains("swmintl-focus-cost run;1 submitted 2026-12-04T03:00:00Z", lines[1], StringComparison.Ordinal);
        Assert.Contains("Computed at 2026-12-06 10:30:00 UTC", lines[1], StringComparison.Ordinal);
        Assert.Contains("Inventory coverage: Full (snapshots 2026-11-01 to 2026-11-30)", lines[1], StringComparison.Ordinal);
        Assert.Equal(string.Empty, lines[2]);

        Assert.Equal("Block,USD,% of total", lines[3]);
        Assert.Equal("Allocated to inventoried VMs,1000.000000,0.666667", lines[4]);
        Assert.Equal("\"Unallocated (shared services, orphans, DR tests, out of inventory)\",500.000000,0.333333", lines[5]);
        Assert.Equal("Total accounted,1500.000000,1.000000", lines[6]);
        Assert.Equal("Total billed in exports (BilledCost),1500.000000,", lines[7]);
        Assert.Equal("Difference (should be ~0),0.000000,", lines[8]);
        Assert.Equal(string.Empty, lines[9]);

        Assert.Equal("Category,USD,% of allocated,Basis", lines[10]);
        Assert.Equal("Compute (PAYG),750.000000,0.750000,Direct", lines[11]);
        Assert.Equal("Reservation (amortized),250.000000,0.250000,Usage-based", lines[12]);
        Assert.Equal("Backup - protected instance,0.000000,0.000000,Allocation rule", lines[17]);
        Assert.Equal("ASR - vault license,0.000000,0.000000,Allocation rule", lines[21]);
        Assert.Equal("Total,1000.000000,1.000000,", lines[22]);
        Assert.Equal(string.Empty, lines[23]);

        Assert.Equal("Top 10 VMs by total cost", lines[24]);
        Assert.Equal("VM,USD,Subscription", lines[25]);
        Assert.Equal("vm-a,600.000000,Prod", lines[26]);
        Assert.Equal("vm-b,400.000000,Dev", lines[27]);
        Assert.Equal(string.Empty, lines[28]);

        Assert.Equal("Reservation orders with usage but no purchase in the month", lines[29]);
        Assert.Equal("/providers/microsoft.capacity/reservationorders/abc", lines[30]);
        Assert.Equal(31, lines.Count);
    }

    [Fact]
    public async Task WriteSummaryAsync_PartialCoverage_DescribesPartialMonthInSource()
    {
        var lines = await WriteSummaryLinesAsync(TestData.Summary(inventoryCoverage: "Partial"));

        Assert.Contains("inventory: snapshots 2026-11-01 to 2026-11-30 (partial month)", lines[1], StringComparison.Ordinal);
        Assert.StartsWith("Source,Export runs: ", lines[1], StringComparison.Ordinal);
    }

    [Fact]
    public async Task WriteSummaryAsync_NoReservationOrders_OmitsAlertSection()
    {
        var lines = await WriteSummaryLinesAsync(TestData.Summary());

        Assert.DoesNotContain(lines, l => l.StartsWith("Reservation orders", StringComparison.Ordinal));
        Assert.Equal("vm-b,400.000000,Dev", lines[^1]);
    }

    [Fact]
    public async Task WriteSummaryAsync_Summary_StartsWithBom()
    {
        using var stream = new MemoryStream();
        await VmCostCsvWriter.WriteSummaryAsync(stream, TestData.Summary());

        Assert.Equal(new byte[] { 0xEF, 0xBB, 0xBF }, stream.ToArray()[..3]);
    }

    private static async Task<byte[]> WritePerVmBytesAsync(IEnumerable<VmCostPerVmDto> rows)
    {
        using var stream = new MemoryStream();
        await VmCostCsvWriter.WritePerVmAsync(stream, TestData.ToAsync(rows));
        return stream.ToArray();
    }

    private static async Task<List<string>> WritePerVmLinesAsync(IEnumerable<VmCostPerVmDto> rows) =>
        SplitLines(DecodeWithoutBom(await WritePerVmBytesAsync(rows)));

    private static async Task<List<string>> WriteSummaryLinesAsync(VmCostSummaryDto summary)
    {
        using var stream = new MemoryStream();
        await VmCostCsvWriter.WriteSummaryAsync(stream, summary);
        return SplitLines(DecodeWithoutBom(stream.ToArray()));
    }

    private static string DecodeWithoutBom(byte[] bytes)
    {
        Assert.Equal(new byte[] { 0xEF, 0xBB, 0xBF }, bytes[..3]);
        return new UTF8Encoding(false).GetString(bytes, 3, bytes.Length - 3);
    }

    /// <summary>Divide por CRLF; a ultima linha termina com CRLF, entao o ultimo item vazio e removido.</summary>
    private static List<string> SplitLines(string text)
    {
        var lines = text.Split("\r\n").ToList();
        Assert.Equal(string.Empty, lines[^1]);
        lines.RemoveAt(lines.Count - 1);
        return lines;
    }
}
