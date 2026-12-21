using AzureFinOps.Application.VmCosts.Models;

namespace AzureFinOps.Application.VmCosts.Abstractions;

/// <summary>
/// Consultas do modulo Custo por VM. Todas as consultas consideram somente
/// meses com cost.VmCostPeriodSummary.Status = 'Published'. Os parametros
/// chegam ja validados pelo controller (billingPeriod AAAAMM, sort na whitelist).
/// </summary>
public interface IVmCostQueryService
{
    /// <summary>Meses publicados, do mais recente para o mais antigo.</summary>
    Task<IReadOnlyList<VmCostPeriodDto>> GetPeriodsAsync(CancellationToken cancellationToken = default);

    /// <summary>true quando o mes esta publicado.</summary>
    Task<bool> IsPeriodPublishedAsync(string billingPeriod, CancellationToken cancellationToken = default);

    /// <summary>Summary do mes, ou null quando o mes nao esta publicado.</summary>
    Task<VmCostSummaryDto?> GetSummaryAsync(string billingPeriod, CancellationToken cancellationToken = default);

    /// <summary>Pagina da Cost_per_VM, ou null quando o mes nao esta publicado.</summary>
    Task<VmCostPerVmPageDto?> GetPerVmAsync(VmCostQueryParameters query, CancellationToken cancellationToken = default);

    /// <summary>
    /// Todas as linhas do filtro (sem paginacao), na ordenacao pedida, lidas em
    /// streaming. Vazio quando o mes nao esta publicado.
    /// </summary>
    IAsyncEnumerable<VmCostPerVmDto> StreamPerVmAsync(VmCostQueryParameters query, CancellationToken cancellationToken = default);

    /// <summary>Custo mensal de uma VM nos meses publicados, em ordem crescente.</summary>
    Task<IReadOnlyList<VmCostHistoryPointDto>> GetVmHistoryAsync(string vmResourceId, CancellationToken cancellationToken = default);
}
