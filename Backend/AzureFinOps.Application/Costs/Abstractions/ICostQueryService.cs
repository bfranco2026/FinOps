using AzureFinOps.Application.Costs.Models;

namespace AzureFinOps.Application.Costs.Abstractions;

public interface ICostQueryService
{
    Task<IReadOnlyList<DailySubscriptionCostDto>> GetDailyBySubscriptionAsync(
        CostQueryParameters query,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyList<ApplicationCostDto>> GetByApplicationAsync(
        CostQueryParameters query,
        CancellationToken cancellationToken = default);

    Task<IReadOnlyList<ChargebackCostDto>> GetChargebackByCostCenterAsync(
        CostQueryParameters query,
        CancellationToken cancellationToken = default);
}