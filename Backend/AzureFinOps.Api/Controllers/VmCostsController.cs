using System.Text.RegularExpressions;
using AzureFinOps.Api.VmCosts;
using AzureFinOps.Application.VmCosts.Abstractions;
using AzureFinOps.Application.VmCosts.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace AzureFinOps.Api.Controllers;

/// <summary>
/// Dashboard Custo por VM. Somente meses consolidados (Status = 'Published')
/// sao expostos: o mes corrente e meses nao publicados retornam 404.
/// </summary>
[ApiController]
[Authorize]
[Route("api/v1/vm-costs")]
[Produces("application/json")]
public partial class VmCostsController : ControllerBase
{
    public const string PeriodNotPublishedDetail = "Período não consolidado.";

    private const int MaxVmResourceIdLength = 1024;
    private const int MaxFilterLength = 256;

    private readonly IVmCostQueryService _vmCostQueryService;

    public VmCostsController(IVmCostQueryService vmCostQueryService)
    {
        _vmCostQueryService = vmCostQueryService;
    }

    /// <summary>
    /// Returns the published (consolidated) months, most recent first.
    /// </summary>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("periods")]
    [ProducesResponseType(typeof(IReadOnlyList<VmCostPeriodDto>), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<IReadOnlyList<VmCostPeriodDto>>> GetPeriodsAsync(CancellationToken cancellationToken)
    {
        var results = await _vmCostQueryService.GetPeriodsAsync(cancellationToken);
        return Ok(results);
    }

    /// <summary>
    /// Returns the Summary of a published month: totals, category breakdown, top 10 VMs,
    /// unallocated by reason, alerts and the trend of up to 12 published months.
    /// </summary>
    /// <param name="billingPeriod">Billing period in YYYYMM format.</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("summary")]
    [ProducesResponseType(typeof(VmCostSummaryDto), StatusCodes.Status200OK)]
    [ProducesResponseType(typeof(ProblemDetails), StatusCodes.Status400BadRequest)]
    [ProducesResponseType(typeof(ProblemDetails), StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<VmCostSummaryDto>> GetSummaryAsync(
        [FromQuery] string? billingPeriod,
        CancellationToken cancellationToken)
    {
        if (!IsValidBillingPeriod(billingPeriod))
        {
            return InvalidBillingPeriod();
        }

        var summary = await _vmCostQueryService.GetSummaryAsync(billingPeriod!, cancellationToken);
        if (summary is null)
        {
            return PeriodNotPublished();
        }

        return Ok(summary);
    }

    /// <summary>
    /// Returns the Cost_per_VM rows of a published month, filtered, sorted and paged,
    /// with the Total row over the whole filtered set and the filter options.
    /// </summary>
    /// <param name="query">Billing period (required), filters, sort and paging.</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("per-vm")]
    [ProducesResponseType(typeof(VmCostPerVmPageDto), StatusCodes.Status200OK)]
    [ProducesResponseType(typeof(ProblemDetails), StatusCodes.Status400BadRequest)]
    [ProducesResponseType(typeof(ProblemDetails), StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<VmCostPerVmPageDto>> GetPerVmAsync(
        [FromQuery] VmCostQueryParameters query,
        CancellationToken cancellationToken)
    {
        var validation = ValidatePerVmQuery(query, requirePaging: true);
        if (validation is not null)
        {
            return validation;
        }

        var page = await _vmCostQueryService.GetPerVmAsync(query, cancellationToken);
        if (page is null)
        {
            return PeriodNotPublished();
        }

        return Ok(page);
    }

    /// <summary>
    /// Returns the monthly cost of one VM over the published months, ascending.
    /// </summary>
    /// <param name="vmResourceId">ARM resource id of the VM.</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("vm-history")]
    [ProducesResponseType(typeof(IReadOnlyList<VmCostHistoryPointDto>), StatusCodes.Status200OK)]
    [ProducesResponseType(typeof(ProblemDetails), StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<ActionResult<IReadOnlyList<VmCostHistoryPointDto>>> GetVmHistoryAsync(
        [FromQuery] string? vmResourceId,
        CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(vmResourceId) || vmResourceId.Length > MaxVmResourceIdLength)
        {
            return BadRequestProblem($"vmResourceId is required and must have at most {MaxVmResourceIdLength} characters.");
        }

        var results = await _vmCostQueryService.GetVmHistoryAsync(vmResourceId, cancellationToken);
        return Ok(results);
    }

    /// <summary>
    /// Downloads the Summary of a published month as CSV (VM_Cost_Summary_yyyy-MM.csv).
    /// </summary>
    /// <param name="billingPeriod">Billing period in YYYYMM format.</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("summary/export.csv")]
    [ProducesResponseType(typeof(FileResult), StatusCodes.Status200OK, "text/csv")]
    [ProducesResponseType(typeof(ProblemDetails), StatusCodes.Status400BadRequest)]
    [ProducesResponseType(typeof(ProblemDetails), StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> ExportSummaryCsvAsync(
        [FromQuery] string? billingPeriod,
        CancellationToken cancellationToken)
    {
        if (!IsValidBillingPeriod(billingPeriod))
        {
            return InvalidBillingPeriod();
        }

        var summary = await _vmCostQueryService.GetSummaryAsync(billingPeriod!, cancellationToken);
        if (summary is null)
        {
            return PeriodNotPublished();
        }

        PrepareCsvResponse(VmCostCsvWriter.SummaryFileName(summary.BillingPeriod));
        await VmCostCsvWriter.WriteSummaryAsync(Response.Body, summary, cancellationToken);
        return new EmptyResult();
    }

    /// <summary>
    /// Downloads all Cost_per_VM rows of the filter (no paging, same sort) as CSV
    /// (Cost_per_VM_yyyy-MM.csv), streamed, with a final Total row.
    /// </summary>
    /// <param name="query">Billing period (required), filters and sort. skip/take are ignored.</param>
    /// <param name="cancellationToken">Request cancellation token.</param>
    [HttpGet("per-vm/export.csv")]
    [ProducesResponseType(typeof(FileResult), StatusCodes.Status200OK, "text/csv")]
    [ProducesResponseType(typeof(ProblemDetails), StatusCodes.Status400BadRequest)]
    [ProducesResponseType(typeof(ProblemDetails), StatusCodes.Status404NotFound)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    public async Task<IActionResult> ExportPerVmCsvAsync(
        [FromQuery] VmCostQueryParameters query,
        CancellationToken cancellationToken)
    {
        var validation = ValidatePerVmQuery(query, requirePaging: false);
        if (validation is not null)
        {
            return validation;
        }

        if (!await _vmCostQueryService.IsPeriodPublishedAsync(query.BillingPeriod!, cancellationToken))
        {
            return PeriodNotPublished();
        }

        PrepareCsvResponse(VmCostCsvWriter.PerVmFileName(query.BillingPeriod!));
        await VmCostCsvWriter.WritePerVmAsync(
            Response.Body,
            _vmCostQueryService.StreamPerVmAsync(query, cancellationToken),
            cancellationToken);
        return new EmptyResult();
    }

    /// <summary>billingPeriod AAAAMM (somente digitos ASCII).</summary>
    public static bool IsValidBillingPeriod(string? billingPeriod) =>
        billingPeriod is not null && BillingPeriodRegex().IsMatch(billingPeriod);

    [GeneratedRegex(@"^[0-9]{6}\z", RegexOptions.CultureInvariant, matchTimeoutMilliseconds: 100)]
    private static partial Regex BillingPeriodRegex();

    private ObjectResult? ValidatePerVmQuery(VmCostQueryParameters? query, bool requirePaging)
    {
        if (query is null || !IsValidBillingPeriod(query.BillingPeriod))
        {
            return InvalidBillingPeriod();
        }

        if (!VmCostPerVmSort.TryGetColumn(query.SortBy, out _))
        {
            return BadRequestProblem(
                $"sortBy must be one of: {string.Join(", ", VmCostPerVmSort.AllowedSortFields)}.");
        }

        if (!VmCostPerVmSort.TryParseDirection(query.SortDir, out _))
        {
            return BadRequestProblem("sortDir must be 'asc' or 'desc'.");
        }

        if (IsTooLong(query.SubscriptionName) || IsTooLong(query.Application) || IsTooLong(query.Env) || IsTooLong(query.Search))
        {
            return BadRequestProblem($"Filters must have at most {MaxFilterLength} characters.");
        }

        if (requirePaging)
        {
            if (query.Skip < 0)
            {
                return BadRequestProblem("skip must be greater than or equal to 0.");
            }

            if (query.Take < 1 || query.Take > VmCostPerVmSort.MaxTake)
            {
                return BadRequestProblem($"take must be between 1 and {VmCostPerVmSort.MaxTake}.");
            }
        }

        return null;
    }

    private static bool IsTooLong(string? value) => value is not null && value.Length > MaxFilterLength;

    private void PrepareCsvResponse(string fileName)
    {
        Response.StatusCode = StatusCodes.Status200OK;
        Response.ContentType = VmCostCsvWriter.ContentType;
        Response.Headers.ContentDisposition = $"attachment; filename=\"{fileName}\"";
        Response.Headers.CacheControl = "no-store";
    }

    private ObjectResult InvalidBillingPeriod() =>
        BadRequestProblem("billingPeriod must be provided in YYYYMM format.");

    private ObjectResult BadRequestProblem(string detail) =>
        CreateProblem(StatusCodes.Status400BadRequest, "Bad Request", detail);

    private ObjectResult PeriodNotPublished() =>
        CreateProblem(StatusCodes.Status404NotFound, "Not Found", PeriodNotPublishedDetail);

    private ObjectResult CreateProblem(int statusCode, string title, string detail)
    {
        var problem = new ProblemDetails
        {
            Status = statusCode,
            Title = title,
            Detail = detail,
            Type = statusCode == StatusCodes.Status404NotFound
                ? "https://tools.ietf.org/html/rfc9110#section-15.5.5"
                : "https://tools.ietf.org/html/rfc9110#section-15.5.1",
            Instance = HttpContext?.Request.Path.Value,
        };

        return new ObjectResult(problem) { StatusCode = statusCode };
    }
}
