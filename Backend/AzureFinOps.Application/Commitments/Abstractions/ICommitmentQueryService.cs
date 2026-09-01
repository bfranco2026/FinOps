using AzureFinOps.Application.Commitments.Models;

namespace AzureFinOps.Application.Commitments.Abstractions;

public interface ICommitmentQueryService
{
    Task<CommitmentDashboardDto> GetCommitmentDashboardAsync(
        CommitmentQueryParameters query,
        CancellationToken cancellationToken = default);

    Task<CommitmentCoveragePageDto> GetCommitmentResourcesAsync(
        string commitmentArmId,
        CommitmentQueryParameters query,
        int skip,
        int take,
        CancellationToken cancellationToken = default);

    Task<UncoveredResourcePageDto> GetUncoveredResourcesAsync(
        CommitmentQueryParameters query,
        int skip,
        int take,
        CancellationToken cancellationToken = default);
}
