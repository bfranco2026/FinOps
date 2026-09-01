using AzureFinOps.Application.Commitments.Abstractions;
using AzureFinOps.Application.Commitments.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace AzureFinOps.Api.Controllers;

[ApiController]
[Authorize]
[Route("api/v1/commitments")]
[Produces("application/json")]
public class CommitmentsController : ControllerBase
{
    private readonly ICommitmentQueryService _commitmentQueryService;

    public CommitmentsController(ICommitmentQueryService commitmentQueryService)
    {
        _commitmentQueryService = commitmentQueryService;
    }

    /// <summary>
    /// Returns the Reservations and Savings Plans dashboard for the selected billing period.
    /// </summary>
    /// <param name="query">Optional filters for billing period, subscription and benefit kind.</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet]
    [ProducesResponseType(typeof(CommitmentDashboardDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<CommitmentDashboardDto>> GetCommitmentDashboardAsync(
        [FromQuery] CommitmentQueryParameters query,
        CancellationToken cancellationToken)
    {
        var results = await _commitmentQueryService.GetCommitmentDashboardAsync(query, cancellationToken);
        return Ok(results);
    }

    /// <summary>
    /// Returns the resources that consumed the benefit of a given commitment.
    /// </summary>
    /// <param name="commitmentArmId">Fully qualified ARM id of the reservation or savings plan.</param>
    /// <param name="query">Optional filters for billing period and subscription.</param>
    /// <param name="skip">Number of rows to skip.</param>
    /// <param name="take">Page size (max 200).</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("resources")]
    [ProducesResponseType(typeof(CommitmentCoveragePageDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<CommitmentCoveragePageDto>> GetCommitmentResourcesAsync(
        [FromQuery] string commitmentArmId,
        [FromQuery] CommitmentQueryParameters query,
        CancellationToken cancellationToken,
        [FromQuery] int skip = 0,
        [FromQuery] int take = 50)
    {
        if (string.IsNullOrWhiteSpace(commitmentArmId))
        {
            return BadRequest(new { error = "commitmentArmId is required." });
        }

        var results = await _commitmentQueryService.GetCommitmentResourcesAsync(
            commitmentArmId, query, skip, take, cancellationToken);
        return Ok(results);
    }

    /// <summary>
    /// Returns virtual machines billed at on-demand rates without any commitment coverage.
    /// </summary>
    /// <param name="query">Optional filters for billing period and subscription.</param>
    /// <param name="skip">Number of rows to skip.</param>
    /// <param name="take">Page size (max 200).</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("uncovered-resources")]
    [ProducesResponseType(typeof(UncoveredResourcePageDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<UncoveredResourcePageDto>> GetUncoveredResourcesAsync(
        [FromQuery] CommitmentQueryParameters query,
        CancellationToken cancellationToken,
        [FromQuery] int skip = 0,
        [FromQuery] int take = 50)
    {
        var results = await _commitmentQueryService.GetUncoveredResourcesAsync(query, skip, take, cancellationToken);
        return Ok(results);
    }
}
