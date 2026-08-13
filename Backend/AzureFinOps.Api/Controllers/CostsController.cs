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
    /// Returns month-over-month billed and effective costs using seasonal-aware forecast with linear fallback.
    /// </summary>
    /// <param name="query">Optional filters for date range, subscription, billing period and resource type.</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("monthly-trend-advanced")]
    [ProducesResponseType(typeof(IReadOnlyList<MonthlyTrendPointDto>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<IReadOnlyList<MonthlyTrendPointDto>>> GetMonthlyTrendAdvancedAsync(
        [FromQuery] CostQueryParameters query,
        CancellationToken cancellationToken)
    {
        if (query.StartDate.HasValue && query.EndDate.HasValue && query.StartDate > query.EndDate)
        {
            return BadRequest("startDate must be less than or equal to endDate.");
        }

        var results = await _costQueryService.GetMonthlyTrendWithSeasonalForecastAsync(query, cancellationToken);
        return Ok(results);
    }

    /// <summary>
    /// Returns month-over-month billed and effective costs with average line and next-month forecast.
    /// </summary>
    /// <param name="query">Optional filters for date range, subscription, billing period and resource type.</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("monthly-trend")]
    [ProducesResponseType(typeof(IReadOnlyList<MonthlyTrendPointDto>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<IReadOnlyList<MonthlyTrendPointDto>>> GetMonthlyTrendAsync(
        [FromQuery] CostQueryParameters query,
        CancellationToken cancellationToken)
    {
        if (query.StartDate.HasValue && query.EndDate.HasValue && query.StartDate > query.EndDate)
        {
            return BadRequest("startDate must be less than or equal to endDate.");
        }

        var results = await _costQueryService.GetMonthlyTrendWithForecastAsync(query, cancellationToken);
        return Ok(results);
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

    /// <summary>
    /// Returns the top costliest resources for the selected filters.
    /// </summary>
    /// <param name="query">Optional filters for date range, subscription, billing period and resource type.</param>
    /// <param name="take">Maximum number of rows returned. Default is 15.</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("top-resources")]
    [ProducesResponseType(typeof(IReadOnlyList<TopResourceCostDto>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<IReadOnlyList<TopResourceCostDto>>> GetTopResourcesAsync(
        [FromQuery] CostQueryParameters query,
        [FromQuery] int take = 15,
        CancellationToken cancellationToken = default)
    {
        if (take <= 0 || take > 100)
        {
            return BadRequest("take must be between 1 and 100.");
        }

        if (query.StartDate.HasValue && query.EndDate.HasValue && query.StartDate > query.EndDate)
        {
            return BadRequest("startDate must be less than or equal to endDate.");
        }

        var results = await _costQueryService.GetTopResourcesAsync(query, take, cancellationToken);
        return Ok(results);
    }

    /// <summary>
    /// Returns the top costliest virtual machines for the selected filters.
    /// </summary>
    /// <param name="query">Optional filters for date range, subscription, billing period and resource type.</param>
    /// <param name="take">Maximum number of rows returned. Default is 10.</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("top-vms")]
    [ProducesResponseType(typeof(IReadOnlyList<TopVirtualMachineCostDto>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<IReadOnlyList<TopVirtualMachineCostDto>>> GetTopVirtualMachinesAsync(
        [FromQuery] CostQueryParameters query,
        [FromQuery] int take = 10,
        CancellationToken cancellationToken = default)
    {
        if (take <= 0 || take > 100)
        {
            return BadRequest("take must be between 1 and 100.");
        }

        if (query.StartDate.HasValue && query.EndDate.HasValue && query.StartDate > query.EndDate)
        {
            return BadRequest("startDate must be less than or equal to endDate.");
        }

        var results = await _costQueryService.GetTopVirtualMachinesAsync(query, take, cancellationToken);
        return Ok(results);
    }

    /// <summary>
    /// Returns aggregated billed and effective totals grouped by resource category.
    /// </summary>
    /// <param name="query">Optional filters for date range, subscription, billing period, resource type, and category.</param>
    /// <param name="take">Maximum number of categories returned. Default is 10.</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("by-resource-category")]
    [ProducesResponseType(typeof(IReadOnlyList<ResourceCategoryCostDto>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<IReadOnlyList<ResourceCategoryCostDto>>> GetByResourceCategoryAsync(
        [FromQuery] CostQueryParameters query,
        [FromQuery] int take = 10,
        CancellationToken cancellationToken = default)
    {
        if (take <= 0 || take > 100)
        {
            return BadRequest("take must be between 1 and 100.");
        }

        if (query.StartDate.HasValue && query.EndDate.HasValue && query.StartDate > query.EndDate)
        {
            return BadRequest("startDate must be less than or equal to endDate.");
        }

        var results = await _costQueryService.GetByResourceCategoryAsync(query, take, cancellationToken);
        return Ok(results);
    }

    /// <summary>
    /// Returns a paginated ranked list of resources for the selected category.
    /// </summary>
    /// <param name="categoryCode">Business category code such as VirtualMachine, SqlServer, Backup, Storage, Application, or Network.</param>
    /// <param name="query">Optional filters for date range, subscription, billing period, and resource type.</param>
    /// <param name="skip">Number of rows skipped for pagination.</param>
    /// <param name="take">Maximum number of rows returned. Default is 25.</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("resources-by-category/{categoryCode}")]
    [ProducesResponseType(typeof(CategorizedResourcePageDto), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<CategorizedResourcePageDto>> GetResourcesByCategoryAsync(
        [FromRoute] string categoryCode,
        [FromQuery] CostQueryParameters query,
        [FromQuery] int skip = 0,
        [FromQuery] int take = 25,
        CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(categoryCode))
        {
            return BadRequest("categoryCode must be provided.");
        }

        if (skip < 0)
        {
            return BadRequest("skip must be greater than or equal to 0.");
        }

        if (take <= 0 || take > 200)
        {
            return BadRequest("take must be between 1 and 200.");
        }

        if (query.StartDate.HasValue && query.EndDate.HasValue && query.StartDate > query.EndDate)
        {
            return BadRequest("startDate must be less than or equal to endDate.");
        }

        var result = await _costQueryService.GetResourcesByCategoryAsync(categoryCode.Trim(), query, skip, take, cancellationToken);
        return Ok(result);
    }

    /// <summary>
    /// Returns Azure Cost Management official forecast grouped by subscription for a billing period.
    /// </summary>
    /// <param name="billingPeriod">Billing period in YYYYMM format.</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("azure-forecast-by-subscription")]
    [ProducesResponseType(typeof(IReadOnlyList<SubscriptionForecastCostDto>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<IReadOnlyList<SubscriptionForecastCostDto>>> GetAzureForecastBySubscriptionAsync(
        [FromQuery] string billingPeriod,
        CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(billingPeriod) || billingPeriod.Length != 6 || !billingPeriod.All(char.IsDigit))
        {
            return BadRequest("billingPeriod must be provided in YYYYMM format.");
        }

        var results = await _costQueryService.GetAzureForecastBySubscriptionAsync(billingPeriod, cancellationToken);
        return Ok(results);
    }

    /// <summary>
    /// Returns Azure Cost Management forecast for the remaining portion of the selected year grouped by subscription.
    /// </summary>
    /// <param name="year">Target year in YYYY format.</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("azure-forecast-remaining-year-by-subscription")]
    [ProducesResponseType(typeof(IReadOnlyList<SubscriptionForecastCostDto>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<IReadOnlyList<SubscriptionForecastCostDto>>> GetAzureForecastRemainingYearBySubscriptionAsync(
        [FromQuery] int year,
        CancellationToken cancellationToken = default)
    {
        if (year < 2000 || year > 9999)
        {
            return BadRequest("year must be provided in YYYY format.");
        }

        var results = await _costQueryService.GetAzureForecastRemainingYearBySubscriptionAsync(year, cancellationToken);
        return Ok(results);
    }
}