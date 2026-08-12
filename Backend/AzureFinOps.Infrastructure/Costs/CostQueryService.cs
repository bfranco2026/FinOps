using System.Data;
using AzureFinOps.Application.Costs.Abstractions;
using AzureFinOps.Application.Costs.Models;
using AzureFinOps.Data;
using Microsoft.EntityFrameworkCore;

namespace AzureFinOps.Infrastructure.Costs;

public class CostQueryService : ICostQueryService
{
    private readonly AzureFinOpsDbContext _dbContext;

    public CostQueryService(AzureFinOpsDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public Task<IReadOnlyList<DailySubscriptionCostDto>> GetDailyBySubscriptionAsync(
        CostQueryParameters query,
        CancellationToken cancellationToken = default)
    {
        const string sql = """
            SELECT
                UsageDate,
                SubscriptionId,
                SubscriptionName,
                BillingCurrency,
                BilledCost,
                EffectiveCost
            FROM cost.vw_DailyBySubscription
            WHERE (@StartDate IS NULL OR UsageDate >= @StartDate)
              AND (@EndDate IS NULL OR UsageDate <= @EndDate)
              AND (@SubscriptionName IS NULL OR SubscriptionName = @SubscriptionName)
              AND (@BillingPeriod IS NULL OR CONVERT(char(6), UsageDate, 112) = @BillingPeriod)
            ORDER BY UsageDate, SubscriptionName;
            """;

        var parameters = CreateCommonParameters(query);
        return QueryAsync(
            sql,
            reader => new DailySubscriptionCostDto(
                DateOnly.FromDateTime(reader.GetDateTime(0)),
                ReadNullableString(reader, 1),
                ReadNullableString(reader, 2),
                ReadNullableString(reader, 3),
                reader.IsDBNull(4) ? 0m : reader.GetDecimal(4),
                reader.IsDBNull(5) ? 0m : reader.GetDecimal(5)),
            parameters,
            cancellationToken);
    }

    public Task<IReadOnlyList<ApplicationCostDto>> GetByApplicationAsync(
        CostQueryParameters query,
        CancellationToken cancellationToken = default)
    {
        const string sql = """
            SELECT
                Application,
                ServiceCategory,
                ServiceName,
                BillingCurrency,
                BilledCost,
                EffectiveCost
            FROM cost.vw_CostByApplication
            WHERE (@StartDate IS NULL OR CAST(BillingPeriod + '01' AS date) >= @StartDate)
              AND (@EndDate IS NULL OR EOMONTH(CAST(BillingPeriod + '01' AS date)) <= @EndDate)
              AND (@BillingPeriod IS NULL OR BillingPeriod = @BillingPeriod)
            ORDER BY BilledCost DESC, Application;
            """;

        var parameters = CreateCommonParameters(query);
        return QueryAsync(
            sql,
            reader => new ApplicationCostDto(
                ReadNullableString(reader, 0),
                ReadNullableString(reader, 1),
                ReadNullableString(reader, 2),
                ReadNullableString(reader, 3),
                reader.IsDBNull(4) ? 0m : reader.GetDecimal(4),
                reader.IsDBNull(5) ? 0m : reader.GetDecimal(5)),
            parameters,
            cancellationToken);
    }

    public Task<IReadOnlyList<ChargebackCostDto>> GetChargebackByCostCenterAsync(
        CostQueryParameters query,
        CancellationToken cancellationToken = default)
    {
        const string sql = """
            SELECT
                BillingPeriod,
                CostCenter,
                BillingCurrency,
                BilledCost
            FROM cost.vw_ChargebackByCostCenter
            WHERE (@BillingPeriod IS NULL OR BillingPeriod = @BillingPeriod)
            ORDER BY BillingPeriod DESC, CostCenter;
            """;

        var parameters = CreateCommonParameters(query);
        return QueryAsync(
            sql,
            reader => new ChargebackCostDto(
                ReadNullableString(reader, 0),
                ReadNullableString(reader, 1),
                ReadNullableString(reader, 2),
                reader.IsDBNull(3) ? 0m : reader.GetDecimal(3)),
            parameters,
            cancellationToken);
    }

    private async Task<IReadOnlyList<T>> QueryAsync<T>(
        string sql,
        Func<IDataReader, T> map,
        IEnumerable<DbParameterModel> parameters,
        CancellationToken cancellationToken)
    {
        await using var connection = _dbContext.Database.GetDbConnection();
        if (connection.State != ConnectionState.Open)
        {
            await connection.OpenAsync(cancellationToken);
        }

        await using var command = connection.CreateCommand();
        command.CommandText = sql;
        command.CommandType = CommandType.Text;

        foreach (var parameter in parameters)
        {
            var dbParameter = command.CreateParameter();
            dbParameter.ParameterName = parameter.Name;
            dbParameter.Value = parameter.Value ?? DBNull.Value;
            command.Parameters.Add(dbParameter);
        }

        var results = new List<T>();
        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        while (await reader.ReadAsync(cancellationToken))
        {
            results.Add(map(reader));
        }

        return results;
    }

    private static IEnumerable<DbParameterModel> CreateCommonParameters(CostQueryParameters query)
    {
        var startDate = query.StartDate?.ToDateTime(TimeOnly.MinValue);
        var endDate = query.EndDate?.ToDateTime(TimeOnly.MinValue);

        return
        [
            new DbParameterModel("@StartDate", startDate),
            new DbParameterModel("@EndDate", endDate),
            new DbParameterModel("@SubscriptionName", query.SubscriptionName),
            new DbParameterModel("@BillingPeriod", query.BillingPeriod)
        ];
    }

    private static string? ReadNullableString(IDataReader reader, int index)
    {
        return reader.IsDBNull(index) ? null : reader.GetString(index);
    }

    private sealed record DbParameterModel(string Name, object? Value);
}