using AzureFinOps.Application.Costs.Models;

namespace AzureFinOps.Application.Costs.Abstractions;

public interface ICostQueryService
{
    Task<IReadOnlyList<MonthlyTrendPointDto>> GetMonthlyTrendWithSeasonalForecastAsync(
        CostQueryParameters query,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyList<MonthlyTrendPointDto>> GetMonthlyTrendWithForecastAsync(
        CostQueryParameters query,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyList<DailySubscriptionCostDto>> GetDailyBySubscriptionAsync(
        CostQueryParameters query,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyList<ApplicationCostDto>> GetByApplicationAsync(
        CostQueryParameters query,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyList<ChargebackCostDto>> GetChargebackByCostCenterAsync(
        CostQueryParameters query,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyList<TopResourceCostDto>> GetTopResourcesAsync(
        CostQueryParameters query,
        int take = 15,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyList<TopVirtualMachineCostDto>> GetTopVirtualMachinesAsync(
        CostQueryParameters query,
        int take = 10,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyList<SubscriptionForecastCostDto>> GetAzureForecastBySubscriptionAsync(
        string billingPeriod,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyList<SubscriptionForecastCostDto>> GetAzureForecastRemainingYearBySubscriptionAsync(
        int year,
        CancellationToken cancellationToken = default);
}