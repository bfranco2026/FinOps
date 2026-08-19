using AzureFinOps.Application.Advisors.Models;

namespace AzureFinOps.Application.Advisors.Abstractions;

public interface IAdvisorQueryService
{
    Task<HybridBenefitDashboardDto> GetHybridBenefitDashboardAsync(
        HybridBenefitQueryParameters query,
        CancellationToken cancellationToken = default);
}