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

    public async Task<IReadOnlyList<MonthlyTrendPointDto>> GetMonthlyTrendWithSeasonalForecastAsync(
        CostQueryParameters query,
        CancellationToken cancellationToken = default)
    {
        var history = await GetMonthlyTrendAggregatesAsync(query, cancellationToken);
        if (history.Count == 0)
        {
            return Array.Empty<MonthlyTrendPointDto>();
        }

        var average = history.Average(x => x.BilledCost);
        var points = history
            .Select(x => new MonthlyTrendPointDto(
                x.MonthStart,
                x.BilledCost,
                x.EffectiveCost,
                decimal.Round(average, 2),
                false))
            .ToList();

        var forecastMonth = history[^1].MonthStart.AddMonths(1);
        var linearBilled = CalculateLinearForecast(history.Select(x => x.BilledCost).ToList());
        var linearEffective = CalculateLinearForecast(history.Select(x => x.EffectiveCost).ToList());

        var seasonalBilled = CalculateSeasonalForecast(history, forecastMonth, x => x.BilledCost);
        var seasonalEffective = CalculateSeasonalForecast(history, forecastMonth, x => x.EffectiveCost);

        points.Add(new MonthlyTrendPointDto(
            forecastMonth,
            decimal.Round(seasonalBilled ?? linearBilled, 2),
            decimal.Round(seasonalEffective ?? linearEffective, 2),
            decimal.Round(average, 2),
            true));

        return points;
    }

    public async Task<IReadOnlyList<MonthlyTrendPointDto>> GetMonthlyTrendWithForecastAsync(
        CostQueryParameters query,
        CancellationToken cancellationToken = default)
    {
        var history = await GetMonthlyTrendAggregatesAsync(query, cancellationToken);

        if (history.Count == 0)
        {
            return Array.Empty<MonthlyTrendPointDto>();
        }

        var average = history.Average(x => x.BilledCost);
        var points = history
            .Select(x => new MonthlyTrendPointDto(
                x.MonthStart,
                x.BilledCost,
                x.EffectiveCost,
                decimal.Round(average, 2),
                false))
            .ToList();

        var forecastMonth = history[^1].MonthStart.AddMonths(1);
        var forecastBilled = CalculateLinearForecast(history.Select(x => x.BilledCost).ToList());
        var forecastEffective = CalculateLinearForecast(history.Select(x => x.EffectiveCost).ToList());

        points.Add(new MonthlyTrendPointDto(
            forecastMonth,
            decimal.Round(forecastBilled, 2),
            decimal.Round(forecastEffective, 2),
            decimal.Round(average, 2),
            true));

        return points;
    }

    private Task<IReadOnlyList<TrendAggregate>> GetMonthlyTrendAggregatesAsync(
        CostQueryParameters query,
        CancellationToken cancellationToken)
    {
        const string sql = """
            SELECT
                DATEFROMPARTS(YEAR(ChargePeriodStart), MONTH(ChargePeriodStart), 1) AS MonthStart,
                SUM(ISNULL(BilledCost, 0)) AS BilledCost,
                SUM(ISNULL(EffectiveCost, 0)) AS EffectiveCost
            FROM cost.CostFact
            WHERE (@StartDate IS NULL OR ChargePeriodStart >= @StartDate)
              AND (@EndDate IS NULL OR ChargePeriodStart <= @EndDate)
              AND (@SubscriptionName IS NULL OR SubscriptionName = @SubscriptionName)
              AND (@BillingPeriod IS NULL OR BillingPeriod = @BillingPeriod)
              AND (@ResourceType IS NULL OR ResourceType = @ResourceType)
            GROUP BY DATEFROMPARTS(YEAR(ChargePeriodStart), MONTH(ChargePeriodStart), 1)
            ORDER BY MonthStart;
            """;

        var parameters = CreateCommonParameters(query);
        return QueryAsync(
            sql,
            reader => new TrendAggregate(
                DateOnly.FromDateTime(reader.GetDateTime(0)),
                reader.IsDBNull(1) ? 0m : reader.GetDecimal(1),
                reader.IsDBNull(2) ? 0m : reader.GetDecimal(2)),
            parameters,
            cancellationToken);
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

    public Task<IReadOnlyList<TopResourceCostDto>> GetTopResourcesAsync(
        CostQueryParameters query,
        int take = 15,
        CancellationToken cancellationToken = default)
    {
        const string sql = """
            SELECT TOP (@Take)
                ResourceId,
                ResourceName,
                ResourceType,
                SubscriptionName,
                BillingCurrency,
                SUM(ISNULL(BilledCost, 0)) AS BilledCost
            FROM cost.CostFact
            WHERE (@StartDate IS NULL OR ChargePeriodStart >= @StartDate)
              AND (@EndDate IS NULL OR ChargePeriodStart <= @EndDate)
              AND (@SubscriptionName IS NULL OR SubscriptionName = @SubscriptionName)
              AND (@BillingPeriod IS NULL OR BillingPeriod = @BillingPeriod)
              AND (@ResourceType IS NULL OR ResourceType = @ResourceType)
            GROUP BY ResourceId, ResourceName, ResourceType, SubscriptionName, BillingCurrency
            ORDER BY SUM(ISNULL(BilledCost, 0)) DESC, ResourceName;
            """;

        var parameters = CreateParametersWithTake(query, take);
        return QueryAsync(
            sql,
            reader => new TopResourceCostDto(
                ReadNullableString(reader, 0),
                ReadNullableString(reader, 1),
                ReadNullableString(reader, 2),
                ReadNullableString(reader, 3),
                ReadNullableString(reader, 4),
                reader.IsDBNull(5) ? 0m : reader.GetDecimal(5)),
            parameters,
            cancellationToken);
    }

    public Task<IReadOnlyList<TopVirtualMachineCostDto>> GetTopVirtualMachinesAsync(
        CostQueryParameters query,
        int take = 10,
        CancellationToken cancellationToken = default)
    {
        const string sql = """
            SELECT TOP (@Take)
                ResourceId,
                ResourceName,
                ResourceGroup,
                SubscriptionName,
                BillingCurrency,
                SUM(ISNULL(BilledCost, 0)) AS BilledCost
            FROM cost.CostFact
            WHERE (@StartDate IS NULL OR ChargePeriodStart >= @StartDate)
              AND (@EndDate IS NULL OR ChargePeriodStart <= @EndDate)
              AND (@SubscriptionName IS NULL OR SubscriptionName = @SubscriptionName)
              AND (@BillingPeriod IS NULL OR BillingPeriod = @BillingPeriod)
              AND (@ResourceType IS NULL OR ResourceType = @ResourceType)
              AND ResourceType LIKE '%virtualmachines%'
            GROUP BY ResourceId, ResourceName, ResourceGroup, SubscriptionName, BillingCurrency
            ORDER BY SUM(ISNULL(BilledCost, 0)) DESC, ResourceName;
            """;

        var parameters = CreateParametersWithTake(query, take);
        return QueryAsync(
            sql,
            reader => new TopVirtualMachineCostDto(
                ReadNullableString(reader, 0),
                ReadNullableString(reader, 1),
                ReadNullableString(reader, 2),
                ReadNullableString(reader, 3),
                ReadNullableString(reader, 4),
                reader.IsDBNull(5) ? 0m : reader.GetDecimal(5)),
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
            new DbParameterModel("@BillingPeriod", query.BillingPeriod),
            new DbParameterModel("@ResourceType", query.ResourceType)
        ];
    }

    private static IEnumerable<DbParameterModel> CreateParametersWithTake(CostQueryParameters query, int take)
    {
        var parameters = CreateCommonParameters(query).ToList();
        parameters.Add(new DbParameterModel("@Take", take));
        return parameters;
    }

    private static decimal CalculateLinearForecast(IReadOnlyList<decimal> values)
    {
        if (values.Count == 0)
        {
            return 0m;
        }

        if (values.Count == 1)
        {
            return Math.Max(0m, values[0]);
        }

        decimal sumX = 0;
        decimal sumY = 0;
        decimal sumXY = 0;
        decimal sumXX = 0;

        for (var i = 0; i < values.Count; i++)
        {
            var x = (decimal)i;
            var y = values[i];
            sumX += x;
            sumY += y;
            sumXY += x * y;
            sumXX += x * x;
        }

        var count = values.Count;
        var denominator = (count * sumXX) - (sumX * sumX);
        var slope = denominator == 0m
            ? 0m
            : ((count * sumXY) - (sumX * sumY)) / denominator;

        var intercept = (sumY - (slope * sumX)) / count;
        var nextX = count;
        var prediction = intercept + (slope * nextX);

        return Math.Max(0m, prediction);
    }

    private static decimal? CalculateSeasonalForecast(
        IReadOnlyList<TrendAggregate> history,
        DateOnly nextMonth,
        Func<TrendAggregate, decimal> valueSelector)
    {
        var seasonalCandidates = history
            .Where(x => x.MonthStart.Month == nextMonth.Month)
            .Select(valueSelector)
            .ToList();

        if (seasonalCandidates.Count == 0)
        {
            return null;
        }

        var seasonalAverage = seasonalCandidates.Average();
        var linear = CalculateLinearForecast(history.Select(valueSelector).ToList());

        // Blend seasonal signal with linear trend to reduce noisy spikes.
        return Math.Max(0m, (seasonalAverage * 0.65m) + (linear * 0.35m));
    }

    private static string? ReadNullableString(IDataReader reader, int index)
    {
        return reader.IsDBNull(index) ? null : reader.GetString(index);
    }

    private sealed record TrendAggregate(DateOnly MonthStart, decimal BilledCost, decimal EffectiveCost);

    private sealed record DbParameterModel(string Name, object? Value);
}