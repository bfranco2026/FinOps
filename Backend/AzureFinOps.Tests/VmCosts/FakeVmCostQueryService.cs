using System.Runtime.CompilerServices;
using AzureFinOps.Application.VmCosts.Abstractions;
using AzureFinOps.Application.VmCosts.Models;

namespace AzureFinOps.Tests.VmCosts;

/// <summary>
/// Fake em memoria do IVmCostQueryService. Os testes deste projeto nao usam
/// SQL Server: testes de integracao das consultas (VmCostQueryService) exigem
/// um banco com as tabelas/view do modulo e nao fazem parte desta suite.
/// </summary>
internal sealed class FakeVmCostQueryService : IVmCostQueryService
{
    public HashSet<string> PublishedPeriods { get; } = [];

    public List<VmCostPerVmDto> Rows { get; } = [];

    public VmCostQueryParameters? LastQuery { get; private set; }

    public Task<IReadOnlyList<VmCostPeriodDto>> GetPeriodsAsync(CancellationToken cancellationToken = default)
    {
        IReadOnlyList<VmCostPeriodDto> periods = PublishedPeriods
            .OrderByDescending(p => p, StringComparer.Ordinal)
            .Select(p => new VmCostPeriodDto(p, new DateOnly(2026, 12, 6), new DateTime(2026, 12, 6, 10, 0, 0, DateTimeKind.Utc), "Full", null, null))
            .ToList();
        return Task.FromResult(periods);
    }

    public Task<bool> IsPeriodPublishedAsync(string billingPeriod, CancellationToken cancellationToken = default) =>
        Task.FromResult(PublishedPeriods.Contains(billingPeriod));

    public Task<VmCostSummaryDto?> GetSummaryAsync(string billingPeriod, CancellationToken cancellationToken = default) =>
        Task.FromResult(PublishedPeriods.Contains(billingPeriod) ? TestData.Summary(billingPeriod) : null);

    public Task<VmCostPerVmPageDto?> GetPerVmAsync(VmCostQueryParameters query, CancellationToken cancellationToken = default)
    {
        LastQuery = query;
        if (!PublishedPeriods.Contains(query.BillingPeriod!))
        {
            return Task.FromResult<VmCostPerVmPageDto?>(null);
        }

        var page = new VmCostPerVmPageDto(
            query.BillingPeriod!,
            Rows.Count,
            Rows.Skip(query.Skip).Take(query.Take).ToList(),
            VmCostPerVmTotalsDto.Zero,
            new VmCostFilterOptionsDto([], [], []));
        return Task.FromResult<VmCostPerVmPageDto?>(page);
    }

    public async IAsyncEnumerable<VmCostPerVmDto> StreamPerVmAsync(
        VmCostQueryParameters query,
        [EnumeratorCancellation] CancellationToken cancellationToken = default)
    {
        LastQuery = query;
        if (!PublishedPeriods.Contains(query.BillingPeriod!))
        {
            yield break;
        }

        foreach (var row in Rows)
        {
            await Task.Yield();
            yield return row;
        }
    }

    public Task<IReadOnlyList<VmCostHistoryPointDto>> GetVmHistoryAsync(string vmResourceId, CancellationToken cancellationToken = default) =>
        Task.FromResult<IReadOnlyList<VmCostHistoryPointDto>>([new VmCostHistoryPointDto("202611", 10m, 9m)]);
}
