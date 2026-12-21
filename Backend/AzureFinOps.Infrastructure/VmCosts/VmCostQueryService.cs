using System.Data;
using System.Data.Common;
using System.Runtime.CompilerServices;
using AzureFinOps.Application.VmCosts.Abstractions;
using AzureFinOps.Application.VmCosts.Models;
using AzureFinOps.Data;
using Microsoft.EntityFrameworkCore;

namespace AzureFinOps.Infrastructure.VmCosts;

/// <summary>
/// Consultas do modulo Custo por VM sobre cost.VmCostPeriodSummary,
/// cost.vw_VmCostPerVm e cost.VmCostUnallocated.
/// Regra de precisao: TODA consulta filtra Status = 'Published'. Meses nao
/// consolidados (mes corrente, sem fechamento ou inconsistentes) nunca saem daqui.
/// Integration tests against SQL Server require a database and are not part of
/// AzureFinOps.Tests.
/// </summary>
public class VmCostQueryService : IVmCostQueryService
{
    private const int TopVmCount = 10;
    private const int TrendPeriodCount = 12;

    /// <summary>Colunas da Cost_per_VM na ordem lida por <see cref="MapPerVmRow"/>.</summary>
    private const string PerVmColumns = """
        VmResourceId, VmName, SubscriptionName, ResourceGroup, Application, Env, Size,
        ComputePayg, ReservationAmortized, OsLicense, Disks, PublicIp, NetworkVm,
        BackupProtectedInstance, BackupStorage, BackupRestorePoints, AsrReplicaDisks, AsrVaultLicense,
        VmTotal, TotalExclAsr
        """;

    /// <summary>Somas das 13 colunas de custo, na ordem lida por <see cref="MapTotals"/>.</summary>
    private const string SumColumns = """
        SUM(ComputePayg), SUM(ReservationAmortized), SUM(OsLicense), SUM(Disks), SUM(PublicIp), SUM(NetworkVm),
        SUM(BackupProtectedInstance), SUM(BackupStorage), SUM(BackupRestorePoints), SUM(AsrReplicaDisks), SUM(AsrVaultLicense),
        SUM(VmTotal), SUM(TotalExclAsr)
        """;

    /// <summary>
    /// Filtros da Cost_per_VM. search: contains case-insensitive sem curingas
    /// (CHARINDEX evita interpretar % e _ digitados pelo usuario).
    /// </summary>
    private const string PerVmWhere = """
        WHERE BillingPeriod = @BillingPeriod
          AND Status = 'Published'
          AND (@SubscriptionName IS NULL OR SubscriptionName = @SubscriptionName)
          AND (@Application IS NULL OR Application = @Application)
          AND (@Env IS NULL OR Env = @Env)
          AND (@Search IS NULL OR CHARINDEX(UPPER(@Search), UPPER(VmName)) > 0)
        """;

    private readonly AzureFinOpsDbContext _dbContext;

    public VmCostQueryService(AzureFinOpsDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<IReadOnlyList<VmCostPeriodDto>> GetPeriodsAsync(CancellationToken cancellationToken = default)
    {
        const string sql = """
            SELECT BillingPeriod, ClosedOnDate, ComputedAtUtc, InventoryCoverage, InventorySnapshotFrom, InventorySnapshotTo
            FROM cost.VmCostPeriodSummary
            WHERE Status = 'Published'
            ORDER BY BillingPeriod DESC;
            """;

        return await QueryAsync(
            sql,
            reader => new VmCostPeriodDto(
                ReadRequiredString(reader, 0),
                ReadDate(reader, 1),
                ReadUtcDateTime(reader, 2),
                ReadRequiredString(reader, 3),
                ReadNullableDate(reader, 4),
                ReadNullableDate(reader, 5)),
            [],
            cancellationToken);
    }

    public async Task<bool> IsPeriodPublishedAsync(string billingPeriod, CancellationToken cancellationToken = default)
    {
        const string sql = """
            SELECT COUNT(*)
            FROM cost.VmCostPeriodSummary
            WHERE BillingPeriod = @BillingPeriod
              AND Status = 'Published';
            """;

        var rows = await QueryAsync(
            sql,
            reader => reader.GetInt32(0),
            [PeriodParameter(billingPeriod)],
            cancellationToken);
        return rows.Count > 0 && rows[0] > 0;
    }

    public async Task<VmCostSummaryDto?> GetSummaryAsync(string billingPeriod, CancellationToken cancellationToken = default)
    {
        const string headerSql = """
            SELECT BillingPeriod, ClosedOnDate, ComputedAtUtc, InventoryCoverage, InventorySnapshotFrom, InventorySnapshotTo,
                   SourceRunsJson, VmCount, Allocated, Unallocated, TotalBilled, Difference, ReservationOrdersWithoutPurchaseJson
            FROM cost.VmCostPeriodSummary
            WHERE BillingPeriod = @BillingPeriod
              AND Status = 'Published';
            """;

        var headers = await QueryAsync(
            headerSql,
            reader => new SummaryHeader(
                ReadRequiredString(reader, 0),
                ReadDate(reader, 1),
                ReadUtcDateTime(reader, 2),
                ReadRequiredString(reader, 3),
                ReadNullableDate(reader, 4),
                ReadNullableDate(reader, 5),
                ReadNullableString(reader, 6),
                reader.GetInt32(7),
                ReadDecimal(reader, 8),
                ReadDecimal(reader, 9),
                ReadDecimal(reader, 10),
                ReadDecimal(reader, 11),
                ReadNullableString(reader, 12)),
            [PeriodParameter(billingPeriod)],
            cancellationToken);

        var header = headers.FirstOrDefault();
        if (header is null)
        {
            return null;
        }

        var categoryTotals = await GetTotalsAsync(
            new VmCostQueryParameters(BillingPeriod: billingPeriod),
            cancellationToken);

        var categoryValues = VmCostCategories.ToArray(categoryTotals.Totals);
        var categories = VmCostCategories.All
            .Select((definition, index) => new VmCostCategoryDto(
                definition.Name,
                definition.Basis,
                categoryValues[index],
                header.Allocated == 0m ? 0m : categoryValues[index] / header.Allocated))
            .ToList();

        var topVms = await GetTopVmsAsync(billingPeriod, cancellationToken);
        var unallocated = await GetUnallocatedByReasonAsync(billingPeriod, cancellationToken);
        var trend = await GetTrendAsync(billingPeriod, cancellationToken);

        return new VmCostSummaryDto(
            header.BillingPeriod,
            header.ClosedOnDate,
            header.ComputedAtUtc,
            header.InventoryCoverage,
            header.InventorySnapshotFrom,
            header.InventorySnapshotTo,
            VmCostSummaryJson.ParseSourceRuns(header.SourceRunsJson),
            header.VmCount,
            new VmCostSummaryTotalsDto(
                header.Allocated,
                header.Unallocated,
                header.Allocated + header.Unallocated,
                header.TotalBilled,
                header.Difference),
            categories,
            topVms,
            unallocated,
            VmCostSummaryJson.ParseStringArray(header.ReservationOrdersWithoutPurchaseJson),
            trend);
    }

    public async Task<VmCostPerVmPageDto?> GetPerVmAsync(VmCostQueryParameters query, CancellationToken cancellationToken = default)
    {
        var billingPeriod = query.BillingPeriod ?? string.Empty;
        if (!await IsPeriodPublishedAsync(billingPeriod, cancellationToken))
        {
            return null;
        }

        var orderBy = BuildOrderBy(query);
        var skip = Math.Max(0, query.Skip);
        var take = Math.Clamp(query.Take, 1, VmCostPerVmSort.MaxTake);

        var totals = await GetTotalsAsync(query, cancellationToken);

        var pageSql = $"""
            SELECT {PerVmColumns}
            FROM cost.vw_VmCostPerVm
            {PerVmWhere}
            ORDER BY {orderBy}
            OFFSET @Skip ROWS FETCH NEXT @Take ROWS ONLY;
            """;

        var parameters = BuildFilterParameters(query);
        parameters.Add(new DbParameterModel("@Skip", skip));
        parameters.Add(new DbParameterModel("@Take", take));

        var items = await QueryAsync(pageSql, MapPerVmRow, parameters, cancellationToken);
        var filterOptions = await GetFilterOptionsAsync(billingPeriod, cancellationToken);

        return new VmCostPerVmPageDto(billingPeriod, totals.Count, items, totals.Totals, filterOptions);
    }

    public async IAsyncEnumerable<VmCostPerVmDto> StreamPerVmAsync(
        VmCostQueryParameters query,
        [EnumeratorCancellation] CancellationToken cancellationToken = default)
    {
        var orderBy = BuildOrderBy(query);
        var sql = $"""
            SELECT {PerVmColumns}
            FROM cost.vw_VmCostPerVm
            {PerVmWhere}
            ORDER BY {orderBy};
            """;

        var connection = await OpenConnectionAsync(cancellationToken);
        await using var command = CreateCommand(connection, sql, BuildFilterParameters(query));
        await using var reader = await command.ExecuteReaderAsync(CommandBehavior.SequentialAccess, cancellationToken);
        while (await reader.ReadAsync(cancellationToken))
        {
            yield return MapPerVmRow(reader);
        }
    }

    public async Task<IReadOnlyList<VmCostHistoryPointDto>> GetVmHistoryAsync(
        string vmResourceId,
        CancellationToken cancellationToken = default)
    {
        const string sql = """
            SELECT BillingPeriod, VmTotal, TotalExclAsr
            FROM cost.vw_VmCostPerVm
            WHERE VmResourceId = @VmResourceId
              AND Status = 'Published'
            ORDER BY BillingPeriod ASC;
            """;

        return await QueryAsync(
            sql,
            reader => new VmCostHistoryPointDto(
                ReadRequiredString(reader, 0),
                ReadDecimal(reader, 1),
                ReadDecimal(reader, 2)),
            [new DbParameterModel("@VmResourceId", vmResourceId.Trim().ToLowerInvariant())],
            cancellationToken);
    }

    private async Task<(int Count, VmCostPerVmTotalsDto Totals)> GetTotalsAsync(
        VmCostQueryParameters query,
        CancellationToken cancellationToken)
    {
        var sql = $"""
            SELECT COUNT(*), {SumColumns}
            FROM cost.vw_VmCostPerVm
            {PerVmWhere};
            """;

        var rows = await QueryAsync(
            sql,
            reader => (reader.GetInt32(0), MapTotals(reader, 1)),
            BuildFilterParameters(query),
            cancellationToken);

        return rows.Count == 0 ? (0, VmCostPerVmTotalsDto.Zero) : rows[0];
    }

    private async Task<IReadOnlyList<VmCostTopVmDto>> GetTopVmsAsync(string billingPeriod, CancellationToken cancellationToken)
    {
        var sql = $"""
            SELECT TOP ({TopVmCount}) VmResourceId, VmName, SubscriptionName, VmTotal
            FROM cost.vw_VmCostPerVm
            WHERE BillingPeriod = @BillingPeriod
              AND Status = 'Published'
            ORDER BY VmTotal DESC, VmName ASC, VmResourceId ASC;
            """;

        return await QueryAsync(
            sql,
            reader => new VmCostTopVmDto(
                ReadRequiredString(reader, 0),
                ReadRequiredString(reader, 1),
                ReadNullableString(reader, 2),
                ReadDecimal(reader, 3)),
            [PeriodParameter(billingPeriod)],
            cancellationToken);
    }

    private async Task<IReadOnlyList<VmCostUnallocatedReasonDto>> GetUnallocatedByReasonAsync(
        string billingPeriod,
        CancellationToken cancellationToken)
    {
        const string sql = """
            SELECT u.Reason, SUM(u.Cost) AS Cost
            FROM cost.VmCostUnallocated u
            INNER JOIN cost.VmCostPeriodSummary s
                ON s.BillingPeriod = u.BillingPeriod
            WHERE u.BillingPeriod = @BillingPeriod
              AND s.Status = 'Published'
            GROUP BY u.Reason
            ORDER BY SUM(u.Cost) DESC, u.Reason ASC;
            """;

        return await QueryAsync(
            sql,
            reader => new VmCostUnallocatedReasonDto(ReadRequiredString(reader, 0), ReadDecimal(reader, 1)),
            [PeriodParameter(billingPeriod)],
            cancellationToken);
    }

    /// <summary>
    /// Ate 12 meses publicados terminando no mes pedido, em ordem crescente.
    /// Total = soma alocada as VMs (mesma base das categorias).
    /// </summary>
    private async Task<IReadOnlyList<VmCostTrendPointDto>> GetTrendAsync(string billingPeriod, CancellationToken cancellationToken)
    {
        var sql = $"""
            WITH p AS
            (
                SELECT TOP ({TrendPeriodCount}) BillingPeriod
                FROM cost.VmCostPeriodSummary
                WHERE Status = 'Published'
                  AND BillingPeriod <= @BillingPeriod
                ORDER BY BillingPeriod DESC
            )
            SELECT p.BillingPeriod,
                   SUM(v.ComputePayg), SUM(v.ReservationAmortized), SUM(v.OsLicense), SUM(v.Disks), SUM(v.PublicIp), SUM(v.NetworkVm),
                   SUM(v.BackupProtectedInstance), SUM(v.BackupStorage), SUM(v.BackupRestorePoints), SUM(v.AsrReplicaDisks), SUM(v.AsrVaultLicense),
                   SUM(v.VmTotal), SUM(v.TotalExclAsr)
            FROM p
            LEFT JOIN cost.vw_VmCostPerVm v
                ON v.BillingPeriod = p.BillingPeriod
               AND v.Status = 'Published'
            GROUP BY p.BillingPeriod
            ORDER BY p.BillingPeriod ASC;
            """;

        return await QueryAsync(
            sql,
            reader =>
            {
                var totals = MapTotals(reader, 1);
                var values = VmCostCategories.ToArray(totals);
                var categories = VmCostCategories.All
                    .Select((definition, index) => new VmCostTrendCategoryDto(definition.Name, values[index]))
                    .ToList();
                return new VmCostTrendPointDto(ReadRequiredString(reader, 0), totals.VmTotal, categories);
            },
            [PeriodParameter(billingPeriod)],
            cancellationToken);
    }

    private async Task<VmCostFilterOptionsDto> GetFilterOptionsAsync(string billingPeriod, CancellationToken cancellationToken)
    {
        const string sql = """
            SELECT DISTINCT 'S' AS Kind, v.SubscriptionName AS Value
            FROM cost.VmCostPeriodVm v
            INNER JOIN cost.VmCostPeriodSummary s ON s.BillingPeriod = v.BillingPeriod
            WHERE v.BillingPeriod = @BillingPeriod AND s.Status = 'Published'
              AND v.SubscriptionName IS NOT NULL AND LTRIM(RTRIM(v.SubscriptionName)) <> ''
            UNION
            SELECT DISTINCT 'A', v.Application
            FROM cost.VmCostPeriodVm v
            INNER JOIN cost.VmCostPeriodSummary s ON s.BillingPeriod = v.BillingPeriod
            WHERE v.BillingPeriod = @BillingPeriod AND s.Status = 'Published'
              AND v.Application IS NOT NULL AND LTRIM(RTRIM(v.Application)) <> ''
            UNION
            SELECT DISTINCT 'E', v.Env
            FROM cost.VmCostPeriodVm v
            INNER JOIN cost.VmCostPeriodSummary s ON s.BillingPeriod = v.BillingPeriod
            WHERE v.BillingPeriod = @BillingPeriod AND s.Status = 'Published'
              AND v.Env IS NOT NULL AND LTRIM(RTRIM(v.Env)) <> ''
            ORDER BY Kind, Value;
            """;

        var rows = await QueryAsync(
            sql,
            reader => (Kind: ReadRequiredString(reader, 0), Value: ReadRequiredString(reader, 1)),
            [PeriodParameter(billingPeriod)],
            cancellationToken);

        return new VmCostFilterOptionsDto(
            rows.Where(r => r.Kind == "S").Select(r => r.Value).ToList(),
            rows.Where(r => r.Kind == "A").Select(r => r.Value).ToList(),
            rows.Where(r => r.Kind == "E").Select(r => r.Value).ToList());
    }

    /// <summary>
    /// ORDER BY montado apenas com valores da whitelist <see cref="VmCostPerVmSort"/>.
    /// Desempate deterministico por VmName e VmResourceId.
    /// </summary>
    private static string BuildOrderBy(VmCostQueryParameters query)
    {
        if (!VmCostPerVmSort.TryGetColumn(query.SortBy, out var column))
        {
            throw new ArgumentException("sortBy is not an allowed sort field.", nameof(query));
        }

        if (!VmCostPerVmSort.TryParseDirection(query.SortDir, out var descending))
        {
            throw new ArgumentException("sortDir must be 'asc' or 'desc'.", nameof(query));
        }

        var direction = descending ? "DESC" : "ASC";
        return $"{column} {direction}, VmName ASC, VmResourceId ASC";
    }

    private static List<DbParameterModel> BuildFilterParameters(VmCostQueryParameters query)
    {
        return
        [
            PeriodParameter(query.BillingPeriod ?? string.Empty),
            new DbParameterModel("@SubscriptionName", NullIfBlank(query.SubscriptionName)),
            new DbParameterModel("@Application", NullIfBlank(query.Application)),
            new DbParameterModel("@Env", NullIfBlank(query.Env)),
            new DbParameterModel("@Search", NullIfBlank(query.Search)),
        ];
    }

    private static DbParameterModel PeriodParameter(string billingPeriod) =>
        new("@BillingPeriod", billingPeriod, DbType.AnsiStringFixedLength, 6);

    private static string? NullIfBlank(string? value) =>
        string.IsNullOrWhiteSpace(value) ? null : value.Trim();

    private static VmCostPerVmDto MapPerVmRow(IDataReader reader)
    {
        return new VmCostPerVmDto(
            ReadRequiredString(reader, 0),
            ReadRequiredString(reader, 1),
            ReadNullableString(reader, 2),
            ReadNullableString(reader, 3),
            ReadNullableString(reader, 4),
            ReadNullableString(reader, 5),
            ReadNullableString(reader, 6),
            ReadDecimal(reader, 7),
            ReadDecimal(reader, 8),
            ReadDecimal(reader, 9),
            ReadDecimal(reader, 10),
            ReadDecimal(reader, 11),
            ReadDecimal(reader, 12),
            ReadDecimal(reader, 13),
            ReadDecimal(reader, 14),
            ReadDecimal(reader, 15),
            ReadDecimal(reader, 16),
            ReadDecimal(reader, 17),
            ReadDecimal(reader, 18),
            ReadDecimal(reader, 19));
    }

    private static VmCostPerVmTotalsDto MapTotals(IDataReader reader, int offset)
    {
        return new VmCostPerVmTotalsDto(
            ReadDecimal(reader, offset),
            ReadDecimal(reader, offset + 1),
            ReadDecimal(reader, offset + 2),
            ReadDecimal(reader, offset + 3),
            ReadDecimal(reader, offset + 4),
            ReadDecimal(reader, offset + 5),
            ReadDecimal(reader, offset + 6),
            ReadDecimal(reader, offset + 7),
            ReadDecimal(reader, offset + 8),
            ReadDecimal(reader, offset + 9),
            ReadDecimal(reader, offset + 10),
            ReadDecimal(reader, offset + 11),
            ReadDecimal(reader, offset + 12));
    }

    private async Task<DbConnection> OpenConnectionAsync(CancellationToken cancellationToken)
    {
        var connection = _dbContext.Database.GetDbConnection();
        if (connection.State != ConnectionState.Open)
        {
            await connection.OpenAsync(cancellationToken);
        }

        return connection;
    }

    private static DbCommand CreateCommand(DbConnection connection, string sql, IEnumerable<DbParameterModel> parameters)
    {
        var command = connection.CreateCommand();
        command.CommandText = sql;
        command.CommandType = CommandType.Text;

        foreach (var parameter in parameters)
        {
            var dbParameter = command.CreateParameter();
            dbParameter.ParameterName = parameter.Name;
            dbParameter.Value = parameter.Value ?? DBNull.Value;
            if (parameter.DbType.HasValue)
            {
                dbParameter.DbType = parameter.DbType.Value;
            }

            if (parameter.Size.HasValue)
            {
                dbParameter.Size = parameter.Size.Value;
            }

            command.Parameters.Add(dbParameter);
        }

        return command;
    }

    private async Task<IReadOnlyList<T>> QueryAsync<T>(
        string sql,
        Func<IDataReader, T> map,
        IEnumerable<DbParameterModel> parameters,
        CancellationToken cancellationToken)
    {
        var connection = await OpenConnectionAsync(cancellationToken);
        await using var command = CreateCommand(connection, sql, parameters);

        var results = new List<T>();
        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        while (await reader.ReadAsync(cancellationToken))
        {
            results.Add(map(reader));
        }

        return results;
    }

    private static decimal ReadDecimal(IDataReader reader, int index)
    {
        return reader.IsDBNull(index) ? 0m : Convert.ToDecimal(reader.GetValue(index));
    }

    private static string? ReadNullableString(IDataReader reader, int index)
    {
        return reader.IsDBNull(index) ? null : reader.GetString(index);
    }

    private static string ReadRequiredString(IDataReader reader, int index)
    {
        return reader.IsDBNull(index) ? string.Empty : reader.GetString(index);
    }

    private static DateOnly ReadDate(IDataReader reader, int index)
    {
        return ReadNullableDate(reader, index) ?? default;
    }

    private static DateOnly? ReadNullableDate(IDataReader reader, int index)
    {
        if (reader.IsDBNull(index))
        {
            return null;
        }

        return reader.GetValue(index) switch
        {
            DateOnly date => date,
            DateTime dateTime => DateOnly.FromDateTime(dateTime),
            var other => DateOnly.FromDateTime(Convert.ToDateTime(other)),
        };
    }

    private static DateTime ReadUtcDateTime(IDataReader reader, int index)
    {
        return reader.IsDBNull(index)
            ? default
            : DateTime.SpecifyKind(reader.GetDateTime(index), DateTimeKind.Utc);
    }

    private sealed record SummaryHeader(
        string BillingPeriod,
        DateOnly ClosedOnDate,
        DateTime ComputedAtUtc,
        string InventoryCoverage,
        DateOnly? InventorySnapshotFrom,
        DateOnly? InventorySnapshotTo,
        string? SourceRunsJson,
        int VmCount,
        decimal Allocated,
        decimal Unallocated,
        decimal TotalBilled,
        decimal Difference,
        string? ReservationOrdersWithoutPurchaseJson);

    private sealed record DbParameterModel(string Name, object? Value, DbType? DbType = null, int? Size = null);
}
