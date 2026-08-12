using AzureFinOps.Application.Costs.Abstractions;
using AzureFinOps.Application.Costs.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace AzureFinOps.Api.Controllers;

[ApiController]
[Authorize]
[Route("api/v1/costs")]
[Produces("application/json")]
public class CostsController : ControllerBase
{
    private readonly ICostQueryService _costQueryService;

    public CostsController(ICostQueryService costQueryService)
    {
        _costQueryService = costQueryService;
    }

    /// <summary>
    /// Returns daily billed and effective cost totals grouped by subscription.
    /// </summary>
    /// <param name="query">Optional filters for date range, subscription and billing period.</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("daily-by-subscription")]
    [ProducesResponseType(typeof(IReadOnlyList<DailySubscriptionCostDto>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<IReadOnlyList<DailySubscriptionCostDto>>> GetDailyBySubscriptionAsync(
        [FromQuery] CostQueryParameters query,
        CancellationToken cancellationToken)
    {
        if (query.StartDate.HasValue && query.EndDate.HasValue && query.StartDate > query.EndDate)
        {
            return BadRequest("startDate must be less than or equal to endDate.");
        }

        var results = await _costQueryService.GetDailyBySubscriptionAsync(query, cancellationToken);
        return Ok(results);
    }

    /// <summary>
    /// Returns total billed and effective cost grouped by business application.
    /// </summary>
    /// <param name="query">Optional filters for date range, subscription and billing period.</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("by-application")]
    [ProducesResponseType(typeof(IReadOnlyList<ApplicationCostDto>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<IReadOnlyList<ApplicationCostDto>>> GetByApplicationAsync(
        [FromQuery] CostQueryParameters query,
        CancellationToken cancellationToken)
    {
        if (query.StartDate.HasValue && query.EndDate.HasValue && query.StartDate > query.EndDate)
        {
            return BadRequest("startDate must be less than or equal to endDate.");
        }

        var results = await _costQueryService.GetByApplicationAsync(query, cancellationToken);
        return Ok(results);
    }

    /// <summary>
    /// Returns chargeback totals grouped by billing period and cost center.
    /// </summary>
    /// <param name="query">Optional filters for date range, subscription and billing period.</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("chargeback-by-cost-center")]
    [ProducesResponseType(typeof(IReadOnlyList<ChargebackCostDto>), StatusCodes.Status200OK)]
    [ProducesResponseType(typeof(IReadOnlyList<ChargebackCostDto>), StatusCodes.Status204NoContent)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<IReadOnlyList<ChargebackCostDto>>> GetChargebackByCostCenterAsync(
        [FromQuery] CostQueryParameters query,
        CancellationToken cancellationToken)
    {
        if (query.StartDate.HasValue && query.EndDate.HasValue && query.StartDate > query.EndDate)
        {
            return BadRequest("startDate must be less than or equal to endDate.");
        }

        var results = await _costQueryService.GetChargebackByCostCenterAsync(query, cancellationToken);
        if (results.Count == 0)
        {
            return NoContent();
        }

        return Ok(results);
    }
}