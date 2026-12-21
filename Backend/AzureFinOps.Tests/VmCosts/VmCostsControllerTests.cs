using System.Text;
using AzureFinOps.Api.Controllers;
using AzureFinOps.Application.VmCosts.Models;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;

namespace AzureFinOps.Tests.VmCosts;

public class VmCostsControllerTests
{
    private readonly FakeVmCostQueryService _service = new();
    private readonly VmCostsController _controller;

    public VmCostsControllerTests()
    {
        _service.PublishedPeriods.Add("202611");
        _controller = new VmCostsController(_service)
        {
            ControllerContext = new ControllerContext { HttpContext = new DefaultHttpContext() },
        };
        _controller.HttpContext.Response.Body = new MemoryStream();
    }

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("2026-11")]
    [InlineData("20261")]
    [InlineData("2026111")]
    [InlineData("abcdef")]
    [InlineData("２０２６１１")]
    [InlineData("202611 ")]
    [InlineData("202611\n")]
    public async Task GetSummaryAsync_InvalidBillingPeriod_Returns400ProblemDetails(string? billingPeriod)
    {
        var result = await _controller.GetSummaryAsync(billingPeriod, CancellationToken.None);

        AssertProblem(result.Result, StatusCodes.Status400BadRequest);
    }

    [Theory]
    [InlineData("202612")]
    [InlineData("202610")]
    public async Task GetSummaryAsync_PeriodNotPublished_Returns404WithMessage(string billingPeriod)
    {
        var result = await _controller.GetSummaryAsync(billingPeriod, CancellationToken.None);

        var problem = AssertProblem(result.Result, StatusCodes.Status404NotFound);
        Assert.Equal("Período não consolidado.", problem.Detail);
    }

    [Fact]
    public async Task GetSummaryAsync_PublishedPeriod_Returns200()
    {
        var result = await _controller.GetSummaryAsync("202611", CancellationToken.None);

        var ok = Assert.IsType<OkObjectResult>(result.Result);
        var dto = Assert.IsType<VmCostSummaryDto>(ok.Value);
        Assert.Equal("202611", dto.BillingPeriod);
    }

    [Fact]
    public async Task GetPerVmAsync_InvalidBillingPeriod_Returns400()
    {
        var result = await _controller.GetPerVmAsync(new VmCostQueryParameters(BillingPeriod: "2026/11"), CancellationToken.None);

        AssertProblem(result.Result, StatusCodes.Status400BadRequest);
        Assert.Null(_service.LastQuery);
    }

    [Fact]
    public async Task GetPerVmAsync_PeriodNotPublished_Returns404()
    {
        var result = await _controller.GetPerVmAsync(new VmCostQueryParameters(BillingPeriod: "202612"), CancellationToken.None);

        var problem = AssertProblem(result.Result, StatusCodes.Status404NotFound);
        Assert.Equal(VmCostsController.PeriodNotPublishedDetail, problem.Detail);
    }

    [Theory]
    [InlineData("vmTotal; DROP TABLE cost.CostFact --")]
    [InlineData("Cost")]
    [InlineData("1")]
    [InlineData("VmTotal DESC")]
    [InlineData("status")]
    public async Task GetPerVmAsync_SortByNotWhitelisted_Returns400(string sortBy)
    {
        var result = await _controller.GetPerVmAsync(
            new VmCostQueryParameters(BillingPeriod: "202611", SortBy: sortBy),
            CancellationToken.None);

        AssertProblem(result.Result, StatusCodes.Status400BadRequest);
        Assert.Null(_service.LastQuery);
    }

    [Theory]
    [InlineData("vmTotal")]
    [InlineData("VMTOTAL")]
    [InlineData("vmName")]
    [InlineData("asrVaultLicense")]
    [InlineData("totalExclAsr")]
    [InlineData(null)]
    public async Task GetPerVmAsync_SortByWhitelisted_Returns200(string? sortBy)
    {
        var result = await _controller.GetPerVmAsync(
            new VmCostQueryParameters(BillingPeriod: "202611", SortBy: sortBy),
            CancellationToken.None);

        Assert.IsType<OkObjectResult>(result.Result);
    }

    [Fact]
    public async Task GetPerVmAsync_InvalidSortDir_Returns400()
    {
        var result = await _controller.GetPerVmAsync(
            new VmCostQueryParameters(BillingPeriod: "202611", SortDir: "sideways"),
            CancellationToken.None);

        AssertProblem(result.Result, StatusCodes.Status400BadRequest);
    }

    [Theory]
    [InlineData(0)]
    [InlineData(-1)]
    [InlineData(501)]
    public async Task GetPerVmAsync_TakeOutOfBounds_Returns400(int take)
    {
        var result = await _controller.GetPerVmAsync(
            new VmCostQueryParameters(BillingPeriod: "202611", Take: take),
            CancellationToken.None);

        AssertProblem(result.Result, StatusCodes.Status400BadRequest);
    }

    [Theory]
    [InlineData(1)]
    [InlineData(50)]
    [InlineData(500)]
    public async Task GetPerVmAsync_TakeWithinBounds_Returns200(int take)
    {
        var result = await _controller.GetPerVmAsync(
            new VmCostQueryParameters(BillingPeriod: "202611", Take: take),
            CancellationToken.None);

        Assert.IsType<OkObjectResult>(result.Result);
    }

    [Fact]
    public async Task GetPerVmAsync_NegativeSkip_Returns400()
    {
        var result = await _controller.GetPerVmAsync(
            new VmCostQueryParameters(BillingPeriod: "202611", Skip: -1),
            CancellationToken.None);

        AssertProblem(result.Result, StatusCodes.Status400BadRequest);
    }

    [Fact]
    public async Task GetVmHistoryAsync_MissingVmResourceId_Returns400()
    {
        var result = await _controller.GetVmHistoryAsync(" ", CancellationToken.None);

        AssertProblem(result.Result, StatusCodes.Status400BadRequest);
    }

    [Fact]
    public async Task ExportSummaryCsvAsync_PeriodNotPublished_Returns404AndWritesNothing()
    {
        var result = await _controller.ExportSummaryCsvAsync("202612", CancellationToken.None);

        AssertProblem(result, StatusCodes.Status404NotFound);
        Assert.Equal(0, _controller.Response.Body.Length);
    }

    [Fact]
    public async Task ExportSummaryCsvAsync_InvalidPeriod_Returns400()
    {
        var result = await _controller.ExportSummaryCsvAsync("2026-11", CancellationToken.None);

        AssertProblem(result, StatusCodes.Status400BadRequest);
    }

    [Fact]
    public async Task ExportSummaryCsvAsync_PublishedPeriod_StreamsCsvAttachment()
    {
        var result = await _controller.ExportSummaryCsvAsync("202611", CancellationToken.None);

        Assert.IsType<EmptyResult>(result);
        Assert.Equal("text/csv; charset=utf-8", _controller.Response.ContentType);
        Assert.Equal("attachment; filename=\"VM_Cost_Summary_2026-11.csv\"", _controller.Response.Headers.ContentDisposition.ToString());
        Assert.StartsWith("Azure Cost per VM - November 2026\r\n", ReadBody(), StringComparison.Ordinal);
    }

    [Fact]
    public async Task ExportPerVmCsvAsync_PeriodNotPublished_Returns404()
    {
        var result = await _controller.ExportPerVmCsvAsync(new VmCostQueryParameters(BillingPeriod: "202612"), CancellationToken.None);

        AssertProblem(result, StatusCodes.Status404NotFound);
        Assert.Equal(0, _controller.Response.Body.Length);
    }

    [Fact]
    public async Task ExportPerVmCsvAsync_SortByNotWhitelisted_Returns400()
    {
        var result = await _controller.ExportPerVmCsvAsync(
            new VmCostQueryParameters(BillingPeriod: "202611", SortBy: "VmName; --"),
            CancellationToken.None);

        AssertProblem(result, StatusCodes.Status400BadRequest);
    }

    [Fact]
    public async Task ExportPerVmCsvAsync_PagingValuesIgnored_StreamsAllRowsWithTotal()
    {
        _service.Rows.Add(TestData.Vm("vm-a", compute: 1.5m));
        _service.Rows.Add(TestData.Vm("vm-b", compute: 2m));

        var result = await _controller.ExportPerVmCsvAsync(
            new VmCostQueryParameters(BillingPeriod: "202611", Skip: 1, Take: 0, SortBy: "vmName", SortDir: "asc"),
            CancellationToken.None);

        Assert.IsType<EmptyResult>(result);
        Assert.Equal("attachment; filename=\"Cost_per_VM_2026-11.csv\"", _controller.Response.Headers.ContentDisposition.ToString());
        var lines = ReadBody().Split("\r\n", StringSplitOptions.RemoveEmptyEntries);
        Assert.Equal(4, lines.Length);
        Assert.StartsWith("vm-a;", lines[1], StringComparison.Ordinal);
        Assert.StartsWith("vm-b;", lines[2], StringComparison.Ordinal);
        Assert.StartsWith("Total;;;;;;3,500000;", lines[3], StringComparison.Ordinal);
        Assert.Equal("vmName", _service.LastQuery?.SortBy);
    }

    [Theory]
    [InlineData("202611", true)]
    [InlineData("000000", true)]
    [InlineData("20261a", false)]
    [InlineData("٢٠٢٦١١", false)]
    public void IsValidBillingPeriod_Values_MatchesSixAsciiDigits(string value, bool expected)
    {
        Assert.Equal(expected, VmCostsController.IsValidBillingPeriod(value));
    }

    private string ReadBody()
    {
        var bytes = ((MemoryStream)_controller.Response.Body).ToArray();
        Assert.Equal(new byte[] { 0xEF, 0xBB, 0xBF }, bytes[..3]);
        return new UTF8Encoding(false).GetString(bytes, 3, bytes.Length - 3);
    }

    private static ProblemDetails AssertProblem(IActionResult? result, int statusCode)
    {
        var objectResult = Assert.IsAssignableFrom<ObjectResult>(result);
        Assert.Equal(statusCode, objectResult.StatusCode);
        var problem = Assert.IsAssignableFrom<ProblemDetails>(objectResult.Value);
        Assert.Equal(statusCode, problem.Status);
        return problem;
    }
}
