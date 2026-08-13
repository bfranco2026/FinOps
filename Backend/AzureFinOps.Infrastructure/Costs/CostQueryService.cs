using System.Data;
using System.Globalization;
using System.IO;
using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using Azure.Core;
using Azure.Identity;
using AzureFinOps.Application.Costs.Abstractions;
using AzureFinOps.Application.Costs.Models;
using AzureFinOps.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;

namespace AzureFinOps.Infrastructure.Costs;

public class CostQueryService : ICostQueryService
{
    private readonly AzureFinOpsDbContext _dbContext;
    private readonly IHttpClientFactory _httpClientFactory;
    private readonly string? _azureCostManagementScope;
    private readonly ILogger<CostQueryService> _logger;

    public CostQueryService(
        AzureFinOpsDbContext dbContext,
        IHttpClientFactory httpClientFactory,
        IConfiguration configuration,
        ILogger<CostQueryService> logger)
    {
        _dbContext = dbContext;
        _httpClientFactory = httpClientFactory;
        _logger = logger;
        _azureCostManagementScope = configuration["AzureCostManagement:Scope"]
            ?? Environment.GetEnvironmentVariable("AZURE_COSTMANAGEMENT_SCOPE");
    }

    public async Task<IReadOnlyList<SubscriptionForecastCostDto>> GetAzureForecastBySubscriptionAsync(
        string billingPeriod,
        CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(_azureCostManagementScope)
            || !TryParseBillingPeriod(billingPeriod, out var periodStart))
        {
            WriteForecastTrace($"Skipped: invalid scope or billingPeriod. hasScope={!string.IsNullOrWhiteSpace(_azureCostManagementScope)}, billingPeriod={billingPeriod}");
            _logger.LogWarning(
                "Azure forecast skipped. Scope configured: {HasScope}, billingPeriod: {BillingPeriod}",
                !string.IsNullOrWhiteSpace(_azureCostManagementScope),
                billingPeriod);
            return Array.Empty<SubscriptionForecastCostDto>();
        }

        WriteForecastTrace($"Start forecast. billingPeriod={billingPeriod}, scope={_azureCostManagementScope}");

        var periodEnd = new DateTime(periodStart.Year, periodStart.Month, DateTime.DaysInMonth(periodStart.Year, periodStart.Month), 23, 59, 59, DateTimeKind.Utc);
        var effectivePeriodStart = GetEffectiveForecastStart(periodStart);
        var isManagementGroupScope = _azureCostManagementScope.Contains("/managementGroups/", StringComparison.OrdinalIgnoreCase);
        if (effectivePeriodStart > periodEnd)
        {
            WriteForecastTrace($"Skipped: billingPeriod entirely in the past. from={effectivePeriodStart:O}, to={periodEnd:O}, billingPeriod={billingPeriod}");
            _logger.LogInformation(
                "Azure forecast skipped because billingPeriod {BillingPeriod} is entirely in the past.",
                billingPeriod);
            return Array.Empty<SubscriptionForecastCostDto>();
        }
        var subscriptions = await GetSubscriptionScopesByBillingPeriodAsync(billingPeriod, cancellationToken);
        if (subscriptions.Count == 0)
        {
            WriteForecastTrace($"No local subscriptions for billingPeriod={billingPeriod}");
            _logger.LogWarning("Azure forecast skipped. No subscriptions found in local CostFact for billingPeriod {BillingPeriod}", billingPeriod);
            return Array.Empty<SubscriptionForecastCostDto>();
        }

        WriteForecastTrace($"Loaded local subscriptions: {subscriptions.Count} for billingPeriod={billingPeriod}");
        WriteForecastTrace($"Forecast time window. from={effectivePeriodStart:O}, to={periodEnd:O}");
        WriteForecastTrace($"Scope strategy. isManagementGroupScope={isManagementGroupScope}");

        string tokenValue;
        try
        {
            var credential = new DefaultAzureCredential();
            var token = await credential.GetTokenAsync(
                new TokenRequestContext(["https://management.azure.com/.default"]),
                cancellationToken);
            tokenValue = token.Token;
        }
        catch
        {
            WriteForecastTrace($"Token acquisition failed for scope={_azureCostManagementScope}");
            _logger.LogError("Azure forecast skipped. Failed to acquire management token for scope {Scope}", _azureCostManagementScope);
            return Array.Empty<SubscriptionForecastCostDto>();
        }

        var client = _httpClientFactory.CreateClient("AzureManagementApi");
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", tokenValue);

        var results = new List<SubscriptionForecastCostDto>(subscriptions.Count);
        foreach (var subscription in subscriptions)
        {
            (decimal Cost, string? Currency, int RowCount)? forecast = null;

            if (!string.IsNullOrWhiteSpace(subscription.SubscriptionId))
            {
                WriteForecastTrace($"Try direct subscription scope. id={subscription.SubscriptionId}");
                forecast = await RequestForecastForSubscriptionScopeAsync(
                    client,
                    subscription.SubscriptionId,
                    effectivePeriodStart,
                    periodEnd,
                    cancellationToken);

                if (forecast is not null && forecast.Value.RowCount > 0)
                {
                    _logger.LogInformation(
                        "Azure forecast resolved by direct subscription scope. billingPeriod={BillingPeriod}, subscriptionId={SubscriptionId}, rows={Rows}",
                        billingPeriod,
                        subscription.SubscriptionId,
                        forecast.Value.RowCount);
                }
            }

            if (isManagementGroupScope && (forecast is null || forecast.Value.RowCount == 0))
            {
                WriteForecastTrace($"Skipping management-group filtered fallbacks for subscription due to throttling risk. id={subscription.SubscriptionId}, name={subscription.SubscriptionName}");
            }

            if (!isManagementGroupScope && (forecast is null || forecast.Value.RowCount == 0) && !string.IsNullOrWhiteSpace(subscription.SubscriptionId))
            {
                WriteForecastTrace($"Try filtered by SubscriptionId. id={subscription.SubscriptionId}, name={subscription.SubscriptionName}");
                forecast = await RequestForecastForSubscriptionAsync(
                    client,
                    _azureCostManagementScope,
                    "SubscriptionId",
                    subscription.SubscriptionId,
                    effectivePeriodStart,
                    periodEnd,
                    cancellationToken);

                if (forecast is null)
                {
                    _logger.LogWarning(
                        "Azure forecast filtered request failed for SubscriptionId. billingPeriod={BillingPeriod}, subscriptionId={SubscriptionId}, subscriptionName={SubscriptionName}",
                        billingPeriod,
                        subscription.SubscriptionId,
                        subscription.SubscriptionName);
                }
            }

            if (!isManagementGroupScope && (forecast is null || forecast.Value.RowCount == 0))
            {
                WriteForecastTrace($"Try filtered by SubscriptionName. name={subscription.SubscriptionName}");
                forecast = await RequestForecastForSubscriptionAsync(
                    client,
                    _azureCostManagementScope,
                    "SubscriptionName",
                    subscription.SubscriptionName,
                    effectivePeriodStart,
                    periodEnd,
                    cancellationToken);

                if (forecast is null)
                {
                    _logger.LogWarning(
                        "Azure forecast filtered request failed for SubscriptionName. billingPeriod={BillingPeriod}, subscriptionName={SubscriptionName}",
                        billingPeriod,
                        subscription.SubscriptionName);
                }
            }

            if (!isManagementGroupScope
                && (forecast is null || forecast.Value.RowCount == 0)
                && !string.IsNullOrWhiteSpace(subscription.SubscriptionId))
            {
                WriteForecastTrace($"Try direct subscription scope fallback. id={subscription.SubscriptionId}");
                forecast = await RequestForecastForSubscriptionScopeAsync(
                    client,
                    subscription.SubscriptionId,
                    effectivePeriodStart,
                    periodEnd,
                    cancellationToken);

                if (forecast is not null && forecast.Value.RowCount > 0)
                {
                    _logger.LogInformation(
                        "Azure forecast resolved by direct subscription scope fallback. billingPeriod={BillingPeriod}, subscriptionId={SubscriptionId}, rows={Rows}",
                        billingPeriod,
                        subscription.SubscriptionId,
                        forecast.Value.RowCount);
                }
            }

            if (forecast is null || forecast.Value.RowCount == 0)
            {
                WriteForecastTrace($"No rows for subscription. id={subscription.SubscriptionId}, name={subscription.SubscriptionName}");
                continue;
            }

            WriteForecastTrace($"Success for subscription. id={subscription.SubscriptionId}, name={subscription.SubscriptionName}, rows={forecast.Value.RowCount}, cost={forecast.Value.Cost}");

            results.Add(new SubscriptionForecastCostDto(
                billingPeriod,
                subscription.SubscriptionName,
                decimal.Round(forecast.Value.Cost, 2),
                forecast.Value.Currency));
        }

        if (!isManagementGroupScope && results.Count == 0)
        {
            WriteForecastTrace($"Running grouped fallback for billingPeriod={billingPeriod}");
            var groupedForecast = await RequestForecastGroupedBySubscriptionAsync(
                client,
                _azureCostManagementScope,
                effectivePeriodStart,
                periodEnd,
                cancellationToken);

            _logger.LogInformation(
                "Azure grouped forecast fallback returned {Count} rows for billingPeriod {BillingPeriod}",
                groupedForecast.Count,
                billingPeriod);
            WriteForecastTrace($"Grouped fallback returned rows={groupedForecast.Count}");

            foreach (var subscription in subscriptions)
            {
                var match = groupedForecast.FirstOrDefault(x =>
                    (!string.IsNullOrWhiteSpace(subscription.SubscriptionId)
                        && string.Equals(x.SubscriptionId, subscription.SubscriptionId, StringComparison.OrdinalIgnoreCase))
                    || string.Equals(x.SubscriptionName, subscription.SubscriptionName, StringComparison.OrdinalIgnoreCase));

                if (match is null)
                {
                    continue;
                }

                results.Add(new SubscriptionForecastCostDto(
                    billingPeriod,
                    subscription.SubscriptionName,
                    decimal.Round(match.Cost, 2),
                    match.Currency));
            }
        }

        _logger.LogInformation(
            "Azure forecast final result rows: {Count} for billingPeriod {BillingPeriod}",
            results.Count,
            billingPeriod);
        WriteForecastTrace($"Final result rows={results.Count} for billingPeriod={billingPeriod}");

        return results;
    }

    public async Task<IReadOnlyList<SubscriptionForecastCostDto>> GetAzureForecastRemainingYearBySubscriptionAsync(
        int year,
        CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(_azureCostManagementScope))
        {
            _logger.LogWarning("Azure remaining-year forecast skipped because scope is not configured.");
            return Array.Empty<SubscriptionForecastCostDto>();
        }

        var todayUtc = DateTime.UtcNow.Date;
        if (year != todayUtc.Year)
        {
            _logger.LogInformation(
                "Azure remaining-year forecast skipped because requested year {Year} is not the current year {CurrentYear}.",
                year,
                todayUtc.Year);
            return Array.Empty<SubscriptionForecastCostDto>();
        }

        var periodStart = todayUtc;
        var periodEnd = new DateTime(year, 12, 31, 23, 59, 59, DateTimeKind.Utc);
        if (periodStart > periodEnd)
        {
            return Array.Empty<SubscriptionForecastCostDto>();
        }

        var subscriptions = await GetSubscriptionScopesByYearAsync(year, cancellationToken);
        if (subscriptions.Count == 0)
        {
            _logger.LogWarning(
                "Azure remaining-year forecast skipped. No subscriptions found in local CostFact for year {Year}",
                year);
            return Array.Empty<SubscriptionForecastCostDto>();
        }

        string tokenValue;
        try
        {
            var credential = new DefaultAzureCredential();
            var token = await credential.GetTokenAsync(
                new TokenRequestContext(["https://management.azure.com/.default"]),
                cancellationToken);
            tokenValue = token.Token;
        }
        catch
        {
            _logger.LogError("Azure remaining-year forecast skipped. Failed to acquire management token for scope {Scope}", _azureCostManagementScope);
            return Array.Empty<SubscriptionForecastCostDto>();
        }

        var client = _httpClientFactory.CreateClient("AzureManagementApi");
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", tokenValue);

        var results = new List<SubscriptionForecastCostDto>(subscriptions.Count);
        foreach (var subscription in subscriptions)
        {
            if (string.IsNullOrWhiteSpace(subscription.SubscriptionId))
            {
                continue;
            }

            var forecast = await RequestForecastForSubscriptionScopeAsync(
                client,
                subscription.SubscriptionId,
                periodStart,
                periodEnd,
                cancellationToken);

            if (forecast is null || forecast.Value.RowCount == 0)
            {
                continue;
            }

            results.Add(new SubscriptionForecastCostDto(
                year.ToString(CultureInfo.InvariantCulture),
                subscription.SubscriptionName,
                decimal.Round(forecast.Value.Cost, 2),
                forecast.Value.Currency));
        }

        _logger.LogInformation(
            "Azure remaining-year forecast final result rows: {Count} for year {Year}",
            results.Count,
            year);

        return results;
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
                        FROM cost.vw_ResourceCategoryCost
            WHERE (@StartDate IS NULL OR ChargePeriodStart >= @StartDate)
              AND (@EndDate IS NULL OR ChargePeriodStart <= @EndDate)
              AND (@SubscriptionName IS NULL OR SubscriptionName = @SubscriptionName)
              AND (@BillingPeriod IS NULL OR BillingPeriod = @BillingPeriod)
              AND (@ResourceType IS NULL OR ResourceType = @ResourceType)
                            AND (@CategoryCode IS NULL OR CategoryCode = @CategoryCode)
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
                        FROM cost.vw_ResourceCategoryCost
            WHERE (@StartDate IS NULL OR ChargePeriodStart >= @StartDate)
              AND (@EndDate IS NULL OR ChargePeriodStart <= @EndDate)
              AND (@SubscriptionName IS NULL OR SubscriptionName = @SubscriptionName)
              AND (@BillingPeriod IS NULL OR BillingPeriod = @BillingPeriod)
              AND (@ResourceType IS NULL OR ResourceType = @ResourceType)
                            AND (@CategoryCode IS NULL OR CategoryCode = @CategoryCode)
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
                        FROM cost.vw_ResourceCategoryCost
            WHERE (@StartDate IS NULL OR ChargePeriodStart >= @StartDate)
              AND (@EndDate IS NULL OR ChargePeriodStart <= @EndDate)
              AND (@SubscriptionName IS NULL OR SubscriptionName = @SubscriptionName)
              AND (@BillingPeriod IS NULL OR BillingPeriod = @BillingPeriod)
              AND (@ResourceType IS NULL OR ResourceType = @ResourceType)
                            AND (@CategoryCode IS NULL OR CategoryCode = @CategoryCode)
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

    public Task<IReadOnlyList<ResourceCategoryCostDto>> GetByResourceCategoryAsync(
        CostQueryParameters query,
        int take = 10,
        CancellationToken cancellationToken = default)
    {
        const string sql = """
            WITH FilteredCosts AS (
                SELECT
                    CategoryCode,
                    CategoryLabel,
                    BillingCurrency,
                    ResourceId,
                    ResourceName,
                    BilledCost,
                    EffectiveCost
                FROM cost.vw_ResourceCategoryCost
                WHERE (@StartDate IS NULL OR ChargePeriodStart >= @StartDate)
                  AND (@EndDate IS NULL OR ChargePeriodStart <= @EndDate)
                  AND (@SubscriptionName IS NULL OR SubscriptionName = @SubscriptionName)
                  AND (@BillingPeriod IS NULL OR BillingPeriod = @BillingPeriod)
                  AND (@ResourceType IS NULL OR ResourceType = @ResourceType)
                  AND (@CategoryCode IS NULL OR CategoryCode = @CategoryCode)
            ),
            CategoryAgg AS (
                SELECT TOP (@Take)
                    CategoryCode,
                    CategoryLabel,
                    BillingCurrency,
                    SUM(ISNULL(BilledCost, 0)) AS TotalBilledCost,
                    SUM(ISNULL(EffectiveCost, 0)) AS TotalEffectiveCost,
                    COUNT(DISTINCT COALESCE(NULLIF(ResourceId, ''), NULLIF(ResourceName, ''))) AS ResourceCount
                FROM FilteredCosts
                GROUP BY CategoryCode, CategoryLabel, BillingCurrency
                ORDER BY SUM(ISNULL(BilledCost, 0)) DESC, CategoryLabel
            ),
            GrandTotal AS (
                SELECT SUM(TotalBilledCost) AS GrandBilledCost
                FROM CategoryAgg
            )
            SELECT
                agg.CategoryCode,
                agg.CategoryLabel,
                agg.BillingCurrency,
                agg.TotalBilledCost,
                agg.TotalEffectiveCost,
                agg.ResourceCount,
                CAST(
                    CASE
                        WHEN ISNULL(total.GrandBilledCost, 0) = 0 THEN 0
                        ELSE (agg.TotalBilledCost * 100.0) / total.GrandBilledCost
                    END AS decimal(9, 2)
                ) AS PercentOfTotal
            FROM CategoryAgg AS agg
            CROSS JOIN GrandTotal AS total
            ORDER BY agg.TotalBilledCost DESC, agg.CategoryLabel;
            """;

        var parameters = CreateParametersWithTake(query, take);
        return QueryAsync(
            sql,
            reader => new ResourceCategoryCostDto(
                ReadRequiredString(reader, 0),
                ReadRequiredString(reader, 1),
                ReadNullableString(reader, 2),
                reader.IsDBNull(3) ? 0m : reader.GetDecimal(3),
                reader.IsDBNull(4) ? 0m : reader.GetDecimal(4),
                reader.IsDBNull(5) ? 0 : reader.GetInt32(5),
                reader.IsDBNull(6) ? 0m : reader.GetDecimal(6)),
            parameters,
            cancellationToken);
    }

    public async Task<CategorizedResourcePageDto> GetResourcesByCategoryAsync(
        string categoryCode,
        CostQueryParameters query,
        int skip = 0,
        int take = 25,
        CancellationToken cancellationToken = default)
    {
        const string sql = """
            WITH FilteredCosts AS (
                SELECT
                    CategoryCode,
                    CategoryLabel,
                    SubcategoryCode,
                    SubcategoryLabel,
                    CostNatureCode,
                    CostNatureLabel,
                    BillingCurrency,
                    ResourceGroup,
                    ResourceId,
                    ResourceName,
                    ResourceType,
                    SubscriptionName,
                    BilledCost,
                    EffectiveCost,
                    COALESCE(NULLIF(ResourceId, ''), NULLIF(ResourceName, ''), CONCAT(CategoryCode, ':', CostFactId)) AS ResourceKey
                FROM cost.vw_ResourceCategoryCost
                WHERE (@StartDate IS NULL OR ChargePeriodStart >= @StartDate)
                  AND (@EndDate IS NULL OR ChargePeriodStart <= @EndDate)
                  AND (@SubscriptionName IS NULL OR SubscriptionName = @SubscriptionName)
                  AND (@BillingPeriod IS NULL OR BillingPeriod = @BillingPeriod)
                  AND (@ResourceType IS NULL OR ResourceType = @ResourceType)
                  AND CategoryCode = @CategoryCode
            ),
            ResourceAgg AS (
                SELECT
                    ResourceKey,
                    MAX(CategoryCode) AS CategoryCode,
                    MAX(CategoryLabel) AS CategoryLabel,
                    MAX(SubcategoryCode) AS SubcategoryCode,
                    MAX(SubcategoryLabel) AS SubcategoryLabel,
                    MAX(ResourceId) AS ResourceId,
                    MAX(ResourceName) AS ResourceName,
                    MAX(ResourceType) AS ResourceType,
                    MAX(ResourceGroup) AS ResourceGroup,
                    MAX(SubscriptionName) AS SubscriptionName,
                    MAX(BillingCurrency) AS BillingCurrency,
                    SUM(ISNULL(BilledCost, 0)) AS BilledCost,
                    SUM(ISNULL(EffectiveCost, 0)) AS EffectiveCost
                FROM FilteredCosts
                GROUP BY ResourceKey
            ),
            ResourceAggPaged AS (
                SELECT
                    agg.ResourceKey,
                    agg.CategoryCode,
                    agg.CategoryLabel,
                    agg.SubcategoryCode,
                    agg.SubcategoryLabel,
                    agg.ResourceId,
                    agg.ResourceName,
                    agg.ResourceType,
                    agg.ResourceGroup,
                    agg.SubscriptionName,
                    agg.BillingCurrency,
                    agg.BilledCost,
                    agg.EffectiveCost,
                    COUNT(*) OVER() AS TotalResources,
                    SUM(agg.BilledCost) OVER() AS TotalBilledCost,
                    SUM(agg.EffectiveCost) OVER() AS TotalEffectiveCost
                FROM ResourceAgg AS agg
            )
            SELECT
                paged.CategoryCode,
                paged.CategoryLabel,
                paged.SubcategoryCode,
                paged.SubcategoryLabel,
                nature.CostNatureCode,
                nature.CostNatureLabel,
                paged.ResourceId,
                paged.ResourceName,
                paged.ResourceType,
                paged.ResourceGroup,
                paged.SubscriptionName,
                paged.BillingCurrency,
                paged.BilledCost,
                paged.EffectiveCost,
                paged.TotalResources,
                paged.TotalBilledCost,
                paged.TotalEffectiveCost
            FROM ResourceAggPaged AS paged
            OUTER APPLY (
                SELECT TOP (1)
                    filtered.CostNatureCode,
                    filtered.CostNatureLabel
                FROM FilteredCosts AS filtered
                WHERE filtered.ResourceKey = paged.ResourceKey
                ORDER BY ISNULL(filtered.BilledCost, 0) DESC, filtered.CostNatureCode
            ) AS nature
            ORDER BY paged.BilledCost DESC, paged.ResourceName
            OFFSET @Skip ROWS FETCH NEXT @Take ROWS ONLY;
            """;

        var normalizedQuery = query with { CategoryCode = categoryCode };
        var parameters = CreateParametersWithPaging(normalizedQuery, skip, take);
        var resources = await QueryAsync(
            sql,
            reader => new CategorizedResourceRow(
                ReadRequiredString(reader, 0),
                ReadRequiredString(reader, 1),
                ReadRequiredString(reader, 2),
                ReadRequiredString(reader, 3),
                ReadRequiredString(reader, 4),
                ReadRequiredString(reader, 5),
                ReadNullableString(reader, 6),
                ReadNullableString(reader, 7),
                ReadNullableString(reader, 8),
                ReadNullableString(reader, 9),
                ReadNullableString(reader, 10),
                ReadNullableString(reader, 11),
                reader.IsDBNull(12) ? 0m : reader.GetDecimal(12),
                reader.IsDBNull(13) ? 0m : reader.GetDecimal(13),
                reader.IsDBNull(14) ? 0 : reader.GetInt32(14),
                reader.IsDBNull(15) ? 0m : reader.GetDecimal(15),
                reader.IsDBNull(16) ? 0m : reader.GetDecimal(16)),
            parameters,
            cancellationToken);

        var firstRow = resources.FirstOrDefault();
        var resourceItems = resources
            .Select(row => new CategorizedResourceCostDto(
                row.CategoryCode,
                row.CategoryLabel,
                row.SubcategoryCode,
                row.SubcategoryLabel,
                row.CostNatureCode,
                row.CostNatureLabel,
                row.ResourceId,
                row.ResourceName,
                row.ResourceType,
                row.ResourceGroup,
                row.SubscriptionName,
                row.BillingCurrency,
                row.BilledCost,
                row.EffectiveCost))
            .ToList();

        return new CategorizedResourcePageDto(
            categoryCode,
            firstRow?.CategoryLabel ?? categoryCode,
            firstRow?.BillingCurrency,
            firstRow?.TotalBilledCost ?? 0m,
            firstRow?.TotalEffectiveCost ?? 0m,
            firstRow?.TotalResources ?? 0,
            skip,
            take,
            resourceItems);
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

    private async Task<IReadOnlyList<SubscriptionScope>> GetSubscriptionScopesByBillingPeriodAsync(
        string billingPeriod,
        CancellationToken cancellationToken)
    {
        const string sql = """
            SELECT DISTINCT SubscriptionId, SubscriptionName
            FROM cost.CostFact
            WHERE BillingPeriod = @BillingPeriod
              AND SubscriptionName IS NOT NULL
              AND LTRIM(RTRIM(SubscriptionName)) <> ''
            ORDER BY SubscriptionName;
            """;

        await using var connection = _dbContext.Database.GetDbConnection();
        if (connection.State != ConnectionState.Open)
        {
            await connection.OpenAsync(cancellationToken);
        }

        await using var command = connection.CreateCommand();
        command.CommandText = sql;
        command.CommandType = CommandType.Text;

        var billingPeriodParameter = command.CreateParameter();
        billingPeriodParameter.ParameterName = "@BillingPeriod";
        billingPeriodParameter.Value = billingPeriod;
        command.Parameters.Add(billingPeriodParameter);

        var results = new List<SubscriptionScope>();
        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        while (await reader.ReadAsync(cancellationToken))
        {
            var subscriptionId = reader.IsDBNull(0) ? null : reader.GetString(0)?.Trim();
            var subscriptionName = reader.IsDBNull(1) ? null : reader.GetString(1)?.Trim();

            if (!string.IsNullOrWhiteSpace(subscriptionName))
            {
                results.Add(new SubscriptionScope(subscriptionId, subscriptionName));
            }
        }

        return results;
    }

    private async Task<IReadOnlyList<SubscriptionScope>> GetSubscriptionScopesByYearAsync(
        int year,
        CancellationToken cancellationToken)
    {
        const string sql = """
            SELECT DISTINCT SubscriptionId, SubscriptionName
            FROM cost.CostFact
            WHERE YEAR(UsageDate) = @Year
              AND SubscriptionName IS NOT NULL
              AND LTRIM(RTRIM(SubscriptionName)) <> ''
            ORDER BY SubscriptionName;
            """;

        await using var connection = _dbContext.Database.GetDbConnection();
        if (connection.State != ConnectionState.Open)
        {
            await connection.OpenAsync(cancellationToken);
        }

        await using var command = connection.CreateCommand();
        command.CommandText = sql;
        command.CommandType = CommandType.Text;

        var yearParameter = command.CreateParameter();
        yearParameter.ParameterName = "@Year";
        yearParameter.Value = year;
        command.Parameters.Add(yearParameter);

        var results = new List<SubscriptionScope>();
        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        while (await reader.ReadAsync(cancellationToken))
        {
            var subscriptionId = reader.IsDBNull(0) ? null : reader.GetString(0)?.Trim();
            var subscriptionName = reader.IsDBNull(1) ? null : reader.GetString(1)?.Trim();

            if (!string.IsNullOrWhiteSpace(subscriptionName))
            {
                results.Add(new SubscriptionScope(subscriptionId, subscriptionName));
            }
        }

        return results;
    }

    private static bool TryParseBillingPeriod(string billingPeriod, out DateTime periodStart)
    {
        periodStart = default;

        if (string.IsNullOrWhiteSpace(billingPeriod)
            || billingPeriod.Length != 6
            || !int.TryParse(billingPeriod[..4], NumberStyles.None, CultureInfo.InvariantCulture, out var year)
            || !int.TryParse(billingPeriod[4..], NumberStyles.None, CultureInfo.InvariantCulture, out var month)
            || month is < 1 or > 12)
        {
            return false;
        }

        periodStart = new DateTime(year, month, 1, 0, 0, 0, DateTimeKind.Utc);
        return true;
    }

    private async Task<(decimal Cost, string? Currency, int RowCount)?> RequestForecastForSubscriptionAsync(
        HttpClient client,
        string scope,
        string dimensionName,
        string dimensionValue,
        DateTime periodStart,
        DateTime periodEnd,
        CancellationToken cancellationToken)
    {
        var url = $"https://management.azure.com/{scope.Trim('/')}/providers/Microsoft.CostManagement/forecast?api-version=2025-03-01";
        var payload = new
        {
            type = "Usage",
            timeframe = "Custom",
            includeActualCost = false,
            includeFreshPartialCost = false,
            timePeriod = new
            {
                from = periodStart.ToString("yyyy-MM-ddTHH:mm:ssZ", CultureInfo.InvariantCulture),
                to = periodEnd.ToString("yyyy-MM-ddTHH:mm:ssZ", CultureInfo.InvariantCulture),
            },
            dataset = new
            {
                granularity = "Monthly",
                aggregation = new
                {
                    totalCost = new
                    {
                        name = "Cost",
                        function = "Sum",
                    },
                },
                filter = new
                {
                    dimensions = new
                    {
                        name = dimensionName,
                        @operator = "In",
                        values = new[] { dimensionValue },
                    },
                },
            },
        };

        var content = new StringContent(JsonSerializer.Serialize(payload), Encoding.UTF8, "application/json");
        using var request = new HttpRequestMessage(HttpMethod.Post, url)
        {
            Content = content,
        };

        using var response = await client.SendAsync(request, cancellationToken);
        if (!response.IsSuccessStatusCode)
        {
            var errorBody = await response.Content.ReadAsStringAsync(cancellationToken);
            WriteForecastTrace($"Filtered call failed. status={(int)response.StatusCode}, reason={response.StatusCode}, dimension={dimensionName}, value={dimensionValue}, body={Truncate(errorBody, 300)}");
            _logger.LogWarning(
                "Azure filtered forecast call failed. status={StatusCode} ({Reason}), dimension={Dimension}, value={Value}, body={Body}",
                (int)response.StatusCode,
                response.StatusCode,
                dimensionName,
                dimensionValue,
                Truncate(errorBody, 1200));
            return null;
        }

        using var stream = await response.Content.ReadAsStreamAsync(cancellationToken);
        using var document = await JsonDocument.ParseAsync(stream, cancellationToken: cancellationToken);

        if (!document.RootElement.TryGetProperty("properties", out var properties)
            || !properties.TryGetProperty("rows", out var rows)
            || rows.ValueKind != JsonValueKind.Array)
        {
            return null;
        }

        decimal totalCost = 0m;
        string? currency = null;
        var rowCount = 0;

        foreach (var row in rows.EnumerateArray())
        {
            if (row.ValueKind != JsonValueKind.Array || row.GetArrayLength() == 0)
            {
                continue;
            }

            rowCount += 1;

            var firstValue = row[0];
            if (firstValue.ValueKind == JsonValueKind.Number && firstValue.TryGetDecimal(out var rowCost))
            {
                totalCost += rowCost;
            }

            if (row.GetArrayLength() > 3 && row[3].ValueKind == JsonValueKind.String)
            {
                currency = row[3].GetString();
            }
        }

        return (totalCost, currency, rowCount);
    }

    private async Task<IReadOnlyList<GroupedSubscriptionForecast>> RequestForecastGroupedBySubscriptionAsync(
        HttpClient client,
        string scope,
        DateTime periodStart,
        DateTime periodEnd,
        CancellationToken cancellationToken)
    {
        var url = $"https://management.azure.com/{scope.Trim('/')}/providers/Microsoft.CostManagement/forecast?api-version=2025-03-01";
        var payload = new
        {
            type = "Usage",
            timeframe = "Custom",
            includeActualCost = false,
            includeFreshPartialCost = false,
            timePeriod = new
            {
                from = periodStart.ToString("yyyy-MM-ddTHH:mm:ssZ", CultureInfo.InvariantCulture),
                to = periodEnd.ToString("yyyy-MM-ddTHH:mm:ssZ", CultureInfo.InvariantCulture),
            },
            dataset = new
            {
                granularity = "Monthly",
                aggregation = new
                {
                    totalCost = new
                    {
                        name = "Cost",
                        function = "Sum",
                    },
                },
                grouping = new object[]
                {
                    new
                    {
                        type = "Dimension",
                        name = "SubscriptionId",
                    },
                    new
                    {
                        type = "Dimension",
                        name = "SubscriptionName",
                    }
                },
            },
        };

        var content = new StringContent(JsonSerializer.Serialize(payload), Encoding.UTF8, "application/json");
        using var request = new HttpRequestMessage(HttpMethod.Post, url)
        {
            Content = content,
        };

        using var response = await client.SendAsync(request, cancellationToken);
        if (!response.IsSuccessStatusCode)
        {
            var errorBody = await response.Content.ReadAsStringAsync(cancellationToken);
            WriteForecastTrace($"Grouped call failed. status={(int)response.StatusCode}, reason={response.StatusCode}, body={Truncate(errorBody, 300)}");
            _logger.LogWarning(
                "Azure grouped forecast call failed. status={StatusCode} ({Reason}), body={Body}",
                (int)response.StatusCode,
                response.StatusCode,
                Truncate(errorBody, 1200));
            return Array.Empty<GroupedSubscriptionForecast>();
        }

        using var stream = await response.Content.ReadAsStreamAsync(cancellationToken);
        using var document = await JsonDocument.ParseAsync(stream, cancellationToken: cancellationToken);

        if (!document.RootElement.TryGetProperty("properties", out var properties)
            || !properties.TryGetProperty("rows", out var rows)
            || rows.ValueKind != JsonValueKind.Array)
        {
            return Array.Empty<GroupedSubscriptionForecast>();
        }

        var columnsByName = GetColumnIndexByName(properties);
        if (!columnsByName.TryGetValue("totalCost", out var costIndex)
            && !columnsByName.TryGetValue("Cost", out costIndex))
        {
            return Array.Empty<GroupedSubscriptionForecast>();
        }

        columnsByName.TryGetValue("Currency", out var currencyIndex);
        columnsByName.TryGetValue("SubscriptionId", out var subscriptionIdIndex);
        columnsByName.TryGetValue("SubscriptionName", out var subscriptionNameIndex);

        var result = new List<GroupedSubscriptionForecast>();
        foreach (var row in rows.EnumerateArray())
        {
            if (row.ValueKind != JsonValueKind.Array)
            {
                continue;
            }

            var rowLength = row.GetArrayLength();
            if (costIndex >= rowLength || row[costIndex].ValueKind != JsonValueKind.Number || !row[costIndex].TryGetDecimal(out var cost))
            {
                continue;
            }

            string? currency = null;
            if (currencyIndex >= 0 && currencyIndex < rowLength && row[currencyIndex].ValueKind == JsonValueKind.String)
            {
                currency = row[currencyIndex].GetString();
            }

            string? subscriptionId = null;
            if (subscriptionIdIndex >= 0 && subscriptionIdIndex < rowLength && row[subscriptionIdIndex].ValueKind == JsonValueKind.String)
            {
                subscriptionId = row[subscriptionIdIndex].GetString();
            }

            string? subscriptionName = null;
            if (subscriptionNameIndex >= 0 && subscriptionNameIndex < rowLength && row[subscriptionNameIndex].ValueKind == JsonValueKind.String)
            {
                subscriptionName = row[subscriptionNameIndex].GetString();
            }

            if (string.IsNullOrWhiteSpace(subscriptionName))
            {
                continue;
            }

            result.Add(new GroupedSubscriptionForecast(
                subscriptionId,
                subscriptionName,
                cost,
                currency));
        }

        return result;
    }

    private async Task<(decimal Cost, string? Currency, int RowCount)?> RequestForecastForSubscriptionScopeAsync(
        HttpClient client,
        string subscriptionId,
        DateTime periodStart,
        DateTime periodEnd,
        CancellationToken cancellationToken)
    {
        var normalizedSubscriptionId = NormalizeSubscriptionId(subscriptionId);
        if (string.IsNullOrWhiteSpace(normalizedSubscriptionId))
        {
            WriteForecastTrace($"Direct subscription scope skipped due invalid subscriptionId format: {subscriptionId}");
            return null;
        }

        var scope = $"subscriptions/{normalizedSubscriptionId}";
        var url = $"https://management.azure.com/{scope}/providers/Microsoft.CostManagement/forecast?api-version=2025-03-01";
        var payload = new
        {
            type = "Usage",
            timeframe = "Custom",
            includeActualCost = false,
            includeFreshPartialCost = false,
            timePeriod = new
            {
                from = periodStart.ToString("yyyy-MM-ddTHH:mm:ssZ", CultureInfo.InvariantCulture),
                to = periodEnd.ToString("yyyy-MM-ddTHH:mm:ssZ", CultureInfo.InvariantCulture),
            },
            dataset = new
            {
                granularity = "Monthly",
                aggregation = new
                {
                    totalCost = new
                    {
                        name = "Cost",
                        function = "Sum",
                    },
                },
            },
        };

        var content = new StringContent(JsonSerializer.Serialize(payload), Encoding.UTF8, "application/json");
        using var request = new HttpRequestMessage(HttpMethod.Post, url)
        {
            Content = content,
        };

        using var response = await client.SendAsync(request, cancellationToken);
        if (!response.IsSuccessStatusCode)
        {
            var errorBody = await response.Content.ReadAsStringAsync(cancellationToken);
            WriteForecastTrace($"Direct subscription scope call failed. status={(int)response.StatusCode}, reason={response.StatusCode}, subscriptionId={subscriptionId}, body={Truncate(errorBody, 300)}");
            _logger.LogWarning(
                "Azure direct subscription forecast call failed. status={StatusCode} ({Reason}), subscriptionId={SubscriptionId}, body={Body}",
                (int)response.StatusCode,
                response.StatusCode,
                normalizedSubscriptionId,
                Truncate(errorBody, 1200));
            return null;
        }

        using var stream = await response.Content.ReadAsStreamAsync(cancellationToken);
        using var document = await JsonDocument.ParseAsync(stream, cancellationToken: cancellationToken);

        if (!document.RootElement.TryGetProperty("properties", out var properties)
            || !properties.TryGetProperty("rows", out var rows)
            || rows.ValueKind != JsonValueKind.Array)
        {
            return null;
        }

        decimal totalCost = 0m;
        string? currency = null;
        var rowCount = 0;

        foreach (var row in rows.EnumerateArray())
        {
            if (row.ValueKind != JsonValueKind.Array || row.GetArrayLength() == 0)
            {
                continue;
            }

            rowCount += 1;

            var firstValue = row[0];
            if (firstValue.ValueKind == JsonValueKind.Number && firstValue.TryGetDecimal(out var rowCost))
            {
                totalCost += rowCost;
            }

            if (row.GetArrayLength() > 3 && row[3].ValueKind == JsonValueKind.String)
            {
                currency = row[3].GetString();
            }
        }

        return (totalCost, currency, rowCount);
    }

    private static Dictionary<string, int> GetColumnIndexByName(JsonElement properties)
    {
        var result = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);
        if (!properties.TryGetProperty("columns", out var columns) || columns.ValueKind != JsonValueKind.Array)
        {
            return result;
        }

        var index = 0;
        foreach (var column in columns.EnumerateArray())
        {
            if (column.ValueKind == JsonValueKind.Object
                && column.TryGetProperty("name", out var name)
                && name.ValueKind == JsonValueKind.String)
            {
                var key = name.GetString();
                if (!string.IsNullOrWhiteSpace(key))
                {
                    result[key] = index;
                }
            }

            index += 1;
        }

        return result;
    }

    private static string Truncate(string? value, int maxLength)
    {
        if (string.IsNullOrWhiteSpace(value))
        {
            return string.Empty;
        }

        return value.Length <= maxLength
            ? value
            : value[..maxLength] + "...";
    }

    private static DateTime GetEffectiveForecastStart(DateTime billingPeriodStart)
    {
        var todayUtc = DateTime.UtcNow.Date;
        var monthStartUtc = new DateTime(billingPeriodStart.Year, billingPeriodStart.Month, 1, 0, 0, 0, DateTimeKind.Utc);
        var monthEndUtc = new DateTime(billingPeriodStart.Year, billingPeriodStart.Month, DateTime.DaysInMonth(billingPeriodStart.Year, billingPeriodStart.Month), 23, 59, 59, DateTimeKind.Utc);

        // Azure Cost Management forecast rejects windows that start in the past.
        // Caller will skip request when returned start is greater than period end.
        if (todayUtc > monthEndUtc.Date) return monthEndUtc.AddSeconds(1);

        return todayUtc > monthStartUtc.Date ? todayUtc : monthStartUtc;
    }

    private static string? NormalizeSubscriptionId(string? subscriptionId)
    {
        if (string.IsNullOrWhiteSpace(subscriptionId))
        {
            return null;
        }

        var value = subscriptionId.Trim();

        // Accept either GUID or full resource path: /subscriptions/{guid}
        const string marker = "/subscriptions/";
        var markerIndex = value.IndexOf(marker, StringComparison.OrdinalIgnoreCase);
        if (markerIndex >= 0)
        {
            value = value[(markerIndex + marker.Length)..];
        }

        var slashIndex = value.IndexOf('/');
        if (slashIndex >= 0)
        {
            value = value[..slashIndex];
        }

        return Guid.TryParse(value, out var parsed) ? parsed.ToString() : null;
    }

    private static void WriteForecastTrace(string message)
    {
        try
        {
            var logDirectory = Path.Combine(AppContext.BaseDirectory, "logs");
            Directory.CreateDirectory(logDirectory);
            var filePath = Path.Combine(logDirectory, "forecast-debug.log");
            var line = $"{DateTime.UtcNow:O} {message}{Environment.NewLine}";
            File.AppendAllText(filePath, line, Encoding.UTF8);
        }
        catch
        {
            // Intentionally ignore trace write failures to avoid impacting API flow.
        }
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
            new DbParameterModel("@ResourceType", query.ResourceType),
            new DbParameterModel("@CategoryCode", query.CategoryCode)
        ];
    }

    private static IEnumerable<DbParameterModel> CreateParametersWithTake(CostQueryParameters query, int take)
    {
        var parameters = CreateCommonParameters(query).ToList();
        parameters.Add(new DbParameterModel("@Take", take));
        return parameters;
    }

    private static IEnumerable<DbParameterModel> CreateParametersWithPaging(CostQueryParameters query, int skip, int take)
    {
        var parameters = CreateCommonParameters(query).ToList();
        parameters.Add(new DbParameterModel("@Skip", skip));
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

    private static string ReadRequiredString(IDataReader reader, int index)
    {
        return reader.IsDBNull(index) ? string.Empty : reader.GetString(index);
    }

    private sealed record TrendAggregate(DateOnly MonthStart, decimal BilledCost, decimal EffectiveCost);

    private sealed record SubscriptionScope(string? SubscriptionId, string SubscriptionName);

    private sealed record GroupedSubscriptionForecast(string? SubscriptionId, string SubscriptionName, decimal Cost, string? Currency);

    private sealed record CategorizedResourceRow(
        string CategoryCode,
        string CategoryLabel,
        string SubcategoryCode,
        string SubcategoryLabel,
        string CostNatureCode,
        string CostNatureLabel,
        string? ResourceId,
        string? ResourceName,
        string? ResourceType,
        string? ResourceGroup,
        string? SubscriptionName,
        string? BillingCurrency,
        decimal BilledCost,
        decimal EffectiveCost,
        int TotalResources,
        decimal TotalBilledCost,
        decimal TotalEffectiveCost);

    private sealed record DbParameterModel(string Name, object? Value);
}