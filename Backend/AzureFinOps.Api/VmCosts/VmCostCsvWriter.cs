using System.Globalization;
using System.Text;
using AzureFinOps.Application.VmCosts.Models;

namespace AzureFinOps.Api.VmCosts;

/// <summary>
/// Gera os CSVs do modulo Custo por VM em streaming, prontos para o Excel pt-BR:
/// UTF-8 com BOM, separador ';', quebra CRLF, virgula decimal sem separador de
/// milhar e custos com 6 casas (o Excel do VMInventory grava round(x, 6)).
/// </summary>
public static class VmCostCsvWriter
{
    public const string ContentType = "text/csv; charset=utf-8";

    private const char Separator = ';';
    private const string NewLine = "\r\n";
    private const string DecimalFormat = "0.000000";

    /// <summary>InventoryCoverage = Partial: snapshots cobrem so parte do mes.</summary>
    private const string PartialCoverage = "Partial";

    /// <summary>Cabecalho identico ao da aba Cost_per_VM do Excel atual.</summary>
    public static IReadOnlyList<string> PerVmHeader { get; } =
    [
        "VM",
        "Subscription",
        "Resource group",
        "Application",
        "Env",
        "Size",
        .. VmCostCategories.All.Select(c => c.Name),
        "VM Total",
        "Total excl. ASR",
    ];

    private static readonly UTF8Encoding Utf8WithBom = new(encoderShouldEmitUTF8Identifier: true);

    public static string PerVmFileName(string billingPeriod) => $"Cost_per_VM_{FormatPeriodForFileName(billingPeriod)}.csv";

    public static string SummaryFileName(string billingPeriod) => $"VM_Cost_Summary_{FormatPeriodForFileName(billingPeriod)}.csv";

    /// <summary>
    /// Escreve a Cost_per_VM: cabecalho, uma linha por VM e a linha "Total"
    /// (somas acumuladas durante o streaming, sobre todas as linhas escritas).
    /// </summary>
    public static async Task WritePerVmAsync(
        Stream output,
        IAsyncEnumerable<VmCostPerVmDto> rows,
        CancellationToken cancellationToken = default)
    {
        await using var writer = CreateWriter(output);
        await WriteRowAsync(writer, PerVmHeader);

        var sums = new decimal[VmCostCategories.All.Count + 2];
        await foreach (var row in rows.WithCancellation(cancellationToken))
        {
            var values = AllCostValues(row);
            for (var i = 0; i < values.Length; i++)
            {
                sums[i] += values[i];
            }

            var fields = new List<string>(PerVmHeader.Count)
            {
                EscapeText(row.VmName),
                EscapeText(row.SubscriptionName),
                EscapeText(row.ResourceGroup),
                EscapeText(row.Application),
                EscapeText(row.Env),
                EscapeText(row.Size),
            };
            fields.AddRange(values.Select(FormatDecimal));
            await WriteRowAsync(writer, fields);
        }

        var totalRow = new List<string>(PerVmHeader.Count) { "Total", string.Empty, string.Empty, string.Empty, string.Empty, string.Empty };
        totalRow.AddRange(sums.Select(FormatDecimal));
        await WriteRowAsync(writer, totalRow);

        await writer.FlushAsync(cancellationToken);
    }

    /// <summary>Escreve a aba Summary, uma secao apos a outra separadas por linha em branco.</summary>
    public static async Task WriteSummaryAsync(
        Stream output,
        VmCostSummaryDto summary,
        CancellationToken cancellationToken = default)
    {
        await using var writer = CreateWriter(output);
        var totals = summary.Totals;

        await WriteRowAsync(writer, [$"Azure Cost per VM - {FormatMonthName(summary.BillingPeriod)}"]);
        await WriteRowAsync(writer, ["Source", BuildSourceText(summary)]);
        await writer.WriteAsync(NewLine);

        await WriteRowAsync(writer, ["Block", "USD", "% of total"]);
        await WriteRowAsync(writer, ["Allocated to inventoried VMs", FormatDecimal(totals.Allocated), FormatPercent(totals.Allocated, totals.TotalBilled)]);
        await WriteRowAsync(writer, ["Unallocated (shared services, orphans, DR tests, out of inventory)", FormatDecimal(totals.Unallocated), FormatPercent(totals.Unallocated, totals.TotalBilled)]);
        await WriteRowAsync(writer, ["Total accounted", FormatDecimal(totals.TotalAccounted), FormatPercent(totals.TotalAccounted, totals.TotalBilled)]);
        await WriteRowAsync(writer, ["Total billed in exports (BilledCost)", FormatDecimal(totals.TotalBilled), string.Empty]);
        await WriteRowAsync(writer, ["Difference (should be ~0)", FormatDecimal(totals.Difference), string.Empty]);
        await writer.WriteAsync(NewLine);

        await WriteRowAsync(writer, ["Category", "USD", "% of allocated", "Basis"]);
        var categoryTotal = 0m;
        foreach (var category in summary.Categories)
        {
            categoryTotal += category.Cost;
            await WriteRowAsync(writer,
            [
                EscapeText(category.Category),
                FormatDecimal(category.Cost),
                FormatDecimal(category.PercentOfAllocated),
                FormatBasis(category.Basis),
            ]);
        }

        await WriteRowAsync(writer, ["Total", FormatDecimal(categoryTotal), FormatPercent(categoryTotal, totals.Allocated), string.Empty]);
        await writer.WriteAsync(NewLine);

        await WriteRowAsync(writer, ["Top 10 VMs by total cost"]);
        await WriteRowAsync(writer, ["VM", "USD", "Subscription"]);
        foreach (var vm in summary.TopVms)
        {
            await WriteRowAsync(writer, [EscapeText(vm.VmName), FormatDecimal(vm.VmTotal), EscapeText(vm.SubscriptionName)]);
        }

        if (summary.ReservationOrdersWithoutPurchase.Count > 0)
        {
            await writer.WriteAsync(NewLine);
            await WriteRowAsync(writer, ["Reservation orders with usage but no purchase in the month"]);
            foreach (var order in summary.ReservationOrdersWithoutPurchase)
            {
                await WriteRowAsync(writer, [EscapeText(order)]);
            }
        }

        await writer.FlushAsync(cancellationToken);
    }

    /// <summary>Formato numerico do CSV: digitos invariantes, virgula decimal, 6 casas, sem milhar.</summary>
    public static string FormatDecimal(decimal value) =>
        value.ToString(DecimalFormat, CultureInfo.InvariantCulture).Replace('.', ',');

    /// <summary>
    /// Campo CSV: aspas quando contem ';', '"', CR ou LF (aspas internas duplicadas).
    /// </summary>
    public static string Quote(string? value)
    {
        if (string.IsNullOrEmpty(value))
        {
            return string.Empty;
        }

        if (value.IndexOfAny([Separator, '"', '\r', '\n']) < 0)
        {
            return value;
        }

        return $"\"{value.Replace("\"", "\"\"", StringComparison.Ordinal)}\"";
    }

    /// <summary>
    /// Texto vindo de dados (nomes, tags). Prefixa com apostrofo valores que o
    /// Excel interpretaria como formula (CSV injection, OWASP).
    /// </summary>
    public static string EscapeText(string? value)
    {
        if (string.IsNullOrEmpty(value))
        {
            return string.Empty;
        }

        return value[0] is '=' or '+' or '-' or '@' or '\t' or '\r' ? "'" + value : value;
    }

    private static decimal[] AllCostValues(IVmCostCategoryValues row) =>
        [.. VmCostCategories.ToArray(row), row.VmTotal, row.TotalExclAsr];

    private static string FormatPercent(decimal part, decimal whole) =>
        whole == 0m ? string.Empty : FormatDecimal(part / whole);

    private static string FormatBasis(string basis) => basis switch
    {
        VmCostBasis.Direct => "Direct",
        VmCostBasis.UsageBased => "Usage-based",
        VmCostBasis.AllocationRule => "Allocation rule",
        _ => EscapeText(basis),
    };

    private static string BuildSourceText(VmCostSummaryDto summary)
    {
        var runs = summary.SourceRuns.Count == 0
            ? "none"
            : string.Join(", ", summary.SourceRuns.Select(r =>
                $"{r.ExportName ?? "?"} {r.RunId ?? "?"} submitted {r.RunSubmittedUtc ?? "?"}"));

        string inventory;
        if (string.Equals(summary.InventoryCoverage, PartialCoverage, StringComparison.OrdinalIgnoreCase))
        {
            inventory = $"inventory: snapshots {FormatDate(summary.InventorySnapshotFrom)} to {FormatDate(summary.InventorySnapshotTo)} (partial month)";
        }
        else
        {
            var snapshot = summary.InventorySnapshotFrom.HasValue || summary.InventorySnapshotTo.HasValue
                ? $" (snapshots {FormatDate(summary.InventorySnapshotFrom)} to {FormatDate(summary.InventorySnapshotTo)})"
                : string.Empty;
            inventory = $"Inventory coverage: {summary.InventoryCoverage}{snapshot}";
        }

        var text = $"Export runs: {runs} | Computed at {summary.ComputedAtUtc.ToString("yyyy-MM-dd HH:mm:ss", CultureInfo.InvariantCulture)} UTC"
            + $" | Closed on {FormatDate(summary.ClosedOnDate)}"
            + $" | {inventory}";

        // Texto sem ';' nem quebras de linha: fica numa unica celula sem aspas.
        return EscapeText(text.Replace(';', ',').Replace('\r', ' ').Replace('\n', ' '));
    }

    private static string FormatDate(DateOnly? date) =>
        date?.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture) ?? "?";

    private static string FormatMonthName(string billingPeriod) =>
        TryParsePeriod(billingPeriod, out var month)
            ? month.ToString("MMMM yyyy", CultureInfo.InvariantCulture)
            : billingPeriod;

    private static string FormatPeriodForFileName(string billingPeriod) =>
        TryParsePeriod(billingPeriod, out var month)
            ? month.ToString("yyyy-MM", CultureInfo.InvariantCulture)
            : billingPeriod;

    private static bool TryParsePeriod(string billingPeriod, out DateTime month) =>
        DateTime.TryParseExact(billingPeriod, "yyyyMM", CultureInfo.InvariantCulture, DateTimeStyles.None, out month);

    private static StreamWriter CreateWriter(Stream output) =>
        new(output, Utf8WithBom, bufferSize: 16 * 1024, leaveOpen: true) { NewLine = NewLine };

    private static async Task WriteRowAsync(StreamWriter writer, IEnumerable<string> fields)
    {
        await writer.WriteAsync(string.Join(Separator, fields.Select(Quote)));
        await writer.WriteAsync(NewLine);
    }
}
