using AzureFinOps.Application.Advisors.Abstractions;
using AzureFinOps.Application.Advisors.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace AzureFinOps.Api.Controllers;

[ApiController]
[Authorize]
[Route("api/v1/advisors")]
[Produces("application/json")]
public class AdvisorsController : ControllerBase
{
    private readonly IAdvisorQueryService _advisorQueryService;

    public AdvisorsController(IAdvisorQueryService advisorQueryService)
    {
        _advisorQueryService = advisorQueryService;
    }

    /// <summary>
    /// Returns the Azure Hybrid Benefit dashboard data for the selected billing period and filters.
    /// </summary>
    /// <param name="query">Optional filters for billing period, subscription, resource family and AHB state.</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("hybrid-benefit")]
    [ProducesResponseType(typeof(HybridBenefitDashboardDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<HybridBenefitDashboardDto>> GetHybridBenefitDashboardAsync(
        [FromQuery] HybridBenefitQueryParameters query,
        CancellationToken cancellationToken)
    {
        var results = await _advisorQueryService.GetHybridBenefitDashboardAsync(query, cancellationToken);
        return Ok(results);
    }
}