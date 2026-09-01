using System.Data;
using System.Data.Common;
using AzureFinOps.Application.Commitments.Abstractions;
using AzureFinOps.Application.Commitments.Models;
using AzureFinOps.Data;
using Microsoft.EntityFrameworkCore;

namespace AzureFinOps.Infrastructure.Commitments;

/// <summary>
/// Consultas do Modulo 7 (Reservations e Savings Plans) sobre as views
/// cost.vw_CommitmentUtilization, cost.vw_CommitmentCoverage e
/// cost.vw_UncoveredComputeResources, correlacionadas com os metadados de
/// cost.AzureCommitment.
/// </summary>
public class CommitmentQueryService : ICommitmentQueryService
{
    private const int DashboardPanelSize = 25;

    /// <summary>Mes padrao da Azure: uma VM ligada o mes inteiro consome 730h.</summary>
    private const decimal StandardMonthHours = 730m;

    private readonly AzureFinOpsDbContext _dbContext;

    public CommitmentQueryService(AzureFinOpsDbContext dbContext)
    {
        _dbContext = dbContext;
    }

    public async Task<CommitmentDashboardDto> GetCommitmentDashboardAsync(
        CommitmentQueryParameters query,
        CancellationToken cancellationToken = default)
    {
        var billingPeriod = await ResolveBillingPeriodAsync(query.BillingPeriod, cancellationToken);

        var commitments = await GetCommitmentsAsync(billingPeriod, query, cancellationToken);
        var periodHours = await GetPeriodHoursAsync(billingPeriod, cancellationToken);
        var resourceMap = await GetResourceMapAsync(billingPeriod, query, commitments, periodHours, cancellationToken);
        var coveredResources = BuildCoveredResources(resourceMap, periodHours);
        var totals = await GetSpendTotalsAsync(billingPeriod, query, cancellationToken);
        var subscriptions = await GetSubscriptionsAsync(billingPeriod, cancellationToken);
        var uncovered = await GetUncoveredResourcesAsync(query with { BillingPeriod = billingPeriod }, 0, DashboardPanelSize, cancellationToken);

        var underutilized = commitments
            .Where(x => x.DisplayUtilizationPercent < query.UnderutilizedThresholdPercent)
            .OrderBy(x => x.DisplayUtilizationPercent)
            .ToList();

        var expiring = commitments
            .Where(x => x.DaysToExpiry.HasValue && x.DaysToExpiry.Value >= 0 && x.DaysToExpiry.Value <= query.ExpiringInDays)
            .OrderBy(x => x.DaysToExpiry)
            .ToList();

        var utilizationSamples = commitments
            .Select(x => x.DisplayUtilizationPercent)
            .Where(x => x > 0)
            .ToList();

        var committedCost = commitments.Sum(x => x.UsedCost);
        var totalComputeSpend = committedCost + totals.OnDemandCost;

        var summary = new CommitmentSummaryDto(
            BillingPeriod: billingPeriod,
            TotalCommitments: commitments.Count,
            ReservationCount: commitments.Count(x => string.Equals(x.BenefitKind, "Reservation", StringComparison.OrdinalIgnoreCase)),
            SavingsPlanCount: commitments.Count(x => string.Equals(x.BenefitKind, "SavingsPlan", StringComparison.OrdinalIgnoreCase)),
            ResourcesCovered: totals.ResourcesCovered,
            CoveragePercent: totalComputeSpend <= 0 ? 0m : Math.Round(committedCost / totalComputeSpend * 100m, 2),
            CommittedCost: committedCost,
            OnDemandCost: totals.OnDemandCost,
            UnusedCost: commitments.Sum(x => x.UnusedCost),
            SavingsVsList: commitments.Sum(x => x.SavingsVsList),
            AverageUtilizationPercent: utilizationSamples.Count == 0 ? 0m : Math.Round(utilizationSamples.Average(), 2),
            UnderutilizedCount: underutilized.Count,
            ExpiringCount: expiring.Count,
            BillingCurrency: commitments.FirstOrDefault(x => x.BillingCurrency is not null)?.BillingCurrency ?? totals.BillingCurrency);

        return new CommitmentDashboardDto(
            summary,
            commitments,
            resourceMap,
            coveredResources,
            underutilized.Take(DashboardPanelSize).ToList(),
            expiring.Take(DashboardPanelSize).ToList(),
            uncovered.Items,
            subscriptions);
    }

    public async Task<CommitmentCoveragePageDto> GetCommitmentResourcesAsync(
        string commitmentArmId,
        CommitmentQueryParameters query,
        int skip,
        int take,
        CancellationToken cancellationToken = default)
    {
        var billingPeriod = await ResolveBillingPeriodAsync(query.BillingPeriod, cancellationToken);
        skip = Math.Max(0, skip);
        take = Math.Clamp(take, 1, 200);

        const string sql = """
            WITH coverage AS (
                SELECT
                    ResourceId,
                    MAX(ResourceName)          AS ResourceName,
                    MAX(ResourceType)          AS ResourceType,
                    MAX(SubscriptionName)      AS SubscriptionName,
                    MAX(ResourceGroup)         AS ResourceGroup,
                    MAX(RegionName)            AS RegionName,
                    MAX(ResourceSku)           AS ResourceSku,
                    MAX(ReservedSku)           AS ReservedSku,
                    MAX(VCpuCount)             AS VCpuCount,
                    MAX(MemoryGB)              AS MemoryGB,
                    MIN(CoverageType)          AS CoverageType,
                    SUM(ISNULL(EffectiveCost, 0))               AS EffectiveCost,
                    SUM(ISNULL(SavingsVsList, 0))               AS SavingsVsList,
                    SUM(ISNULL(CommitmentDiscountQuantity, 0))  AS CommitmentQuantity,
                    COUNT(DISTINCT ChargePeriodStart)           AS BilledDays,
                    MAX(BillingCurrency)       AS BillingCurrency
                FROM cost.vw_CommitmentCoverage
                WHERE BillingPeriod = @BillingPeriod
                  AND LOWER(CommitmentArmId) = LOWER(@CommitmentArmId)
                  AND (@SubscriptionName IS NULL OR SubscriptionName = @SubscriptionName)
                GROUP BY ResourceId
            )
            SELECT
                ResourceId, ResourceName, ResourceType, SubscriptionName, ResourceGroup,
                RegionName, ResourceSku, ReservedSku, VCpuCount, MemoryGB, CoverageType,
                EffectiveCost, SavingsVsList, CommitmentQuantity, BilledDays, BillingCurrency,
                COUNT(*) OVER () AS TotalCount
            FROM coverage
            ORDER BY EffectiveCost DESC, ResourceId
            OFFSET @Skip ROWS FETCH NEXT @Take ROWS ONLY;
            """;

        var totalCount = 0;
        var items = await QueryAsync(
            sql,
            reader =>
            {
                totalCount = reader.GetInt32(16);
                return new CommitmentCoverageRowDto(
                    ReadRequiredString(reader, 0),
                    ReadNullableString(reader, 1),
                    ReadNullableString(reader, 2),
                    ReadNullableString(reader, 3),
                    ReadNullableString(reader, 4),
                    ReadNullableString(reader, 5),
                    ReadNullableString(reader, 6),
                    ReadNullableString(reader, 7),
                    reader.IsDBNull(8) ? null : reader.GetInt32(8),
                    reader.IsDBNull(9) ? null : reader.GetInt32(9),
                    ReadRequiredString(reader, 10),
                    ReadDecimal(reader, 11),
                    ReadDecimal(reader, 12),
                    ReadDecimal(reader, 13),
                    reader.GetInt32(14),
                    ReadNullableString(reader, 15));
            },
            [
                new DbParameterModel("@BillingPeriod", billingPeriod),
                new DbParameterModel("@CommitmentArmId", commitmentArmId),
                new DbParameterModel("@SubscriptionName", query.SubscriptionName),
                new DbParameterModel("@Skip", skip),
                new DbParameterModel("@Take", take),
            ],
            cancellationToken);

        var commitmentName = await _dbContext.AzureCommitments
            .AsNoTracking()
            .Where(x => x.CommitmentArmId == commitmentArmId)
            .Select(x => x.CommitmentName)
            .FirstOrDefaultAsync(cancellationToken);

        return new CommitmentCoveragePageDto(commitmentArmId, commitmentName, billingPeriod, totalCount, items);
    }

    public async Task<UncoveredResourcePageDto> GetUncoveredResourcesAsync(
        CommitmentQueryParameters query,
        int skip,
        int take,
        CancellationToken cancellationToken = default)
    {
        var billingPeriod = await ResolveBillingPeriodAsync(query.BillingPeriod, cancellationToken);
        skip = Math.Max(0, skip);
        take = Math.Clamp(take, 1, 200);

        const string sql = """
            SELECT
                ResourceId, ResourceName, SubscriptionName, ResourceGroup, Sku, Location,
                VCpuCount, MemoryGB, OperatingSystem, OnDemandCost, ListCost, BilledDays, BillingCurrency,
                COUNT(*) OVER ()                AS TotalCount,
                SUM(OnDemandCost) OVER ()       AS TotalOnDemandCost
            FROM cost.vw_UncoveredComputeResources
            WHERE BillingPeriod = @BillingPeriod
              AND (@SubscriptionName IS NULL OR SubscriptionName = @SubscriptionName)
            ORDER BY OnDemandCost DESC, ResourceId
            OFFSET @Skip ROWS FETCH NEXT @Take ROWS ONLY;
            """;

        var totalCount = 0;
        var totalOnDemandCost = 0m;
        var items = await QueryAsync(
            sql,
            reader =>
            {
                totalCount = reader.GetInt32(13);
                totalOnDemandCost = ReadDecimal(reader, 14);
                return new UncoveredResourceDto(
                    ReadRequiredString(reader, 0),
                    ReadNullableString(reader, 1),
                    ReadNullableString(reader, 2),
                    ReadNullableString(reader, 3),
                    ReadNullableString(reader, 4),
                    ReadNullableString(reader, 5),
                    reader.IsDBNull(6) ? null : reader.GetInt32(6),
                    reader.IsDBNull(7) ? null : reader.GetInt32(7),
                    ReadNullableString(reader, 8),
                    ReadDecimal(reader, 9),
                    ReadDecimal(reader, 10),
                    reader.GetInt32(11),
                    ReadNullableString(reader, 12));
            },
            [
                new DbParameterModel("@BillingPeriod", billingPeriod),
                new DbParameterModel("@SubscriptionName", query.SubscriptionName),
                new DbParameterModel("@Skip", skip),
                new DbParameterModel("@Take", take),
            ],
            cancellationToken);

        return new UncoveredResourcePageDto(billingPeriod, totalCount, totalOnDemandCost, items);
    }

    private async Task<List<CommitmentListItemDto>> GetCommitmentsAsync(
        string billingPeriod,
        CommitmentQueryParameters query,
        CancellationToken cancellationToken)
    {
        const string sql = """
            SELECT
                ac.CommitmentArmId,
                ac.CommitmentId,
                ac.CommitmentName,
                ac.BenefitKind,
                COALESCE(ac.DisplayProvisioningState, ac.ProvisioningState) AS Status,
                ac.SkuName,
                ac.ReservedResourceType,
                ac.RegionName,
                ac.Quantity,
                ac.Term,
                ac.BillingPlan,
                ac.AppliedScopeType,
                ac.InstanceFlexibility,
                ac.Renew,
                ac.ExpiryDateUtc,
                ac.Utilization1DPercent,
                ac.Utilization7DPercent,
                ac.Utilization30DPercent,
                ISNULL(u.UsedCost, 0)               AS UsedCost,
                ISNULL(u.UnusedCost, 0)             AS UnusedCost,
                ISNULL(u.SavingsVsList, 0)          AS SavingsVsList,
                ISNULL(cov.ResourcesCovered, 0)     AS ResourcesCovered,
                ISNULL(cov.ReservedHoursUsed, 0)    AS ReservedHoursUsed,
                ISNULL(ac.Quantity, 0) * 24 * p.PeriodDays AS ReservedHoursAvailable,
                u.BillingCurrency
            FROM cost.AzureCommitment ac
            CROSS JOIN (
                SELECT COUNT(DISTINCT ChargePeriodStart) AS PeriodDays
                FROM cost.CostFact
                WHERE BillingPeriod = @BillingPeriod
            ) p
            LEFT JOIN cost.vw_CommitmentUtilization u
                   ON LOWER(u.CommitmentArmId) = LOWER(ac.CommitmentArmId)
                  AND u.BillingPeriod = @BillingPeriod
            OUTER APPLY (
                SELECT COUNT(DISTINCT c.ResourceId)             AS ResourcesCovered,
                       SUM(ISNULL(c.ReservedQuantityUsed, 0))   AS ReservedHoursUsed
                FROM cost.vw_CommitmentCoverage c
                WHERE LOWER(c.CommitmentArmId) = LOWER(ac.CommitmentArmId)
                  AND c.BillingPeriod = @BillingPeriod
                  AND (@SubscriptionName IS NULL OR c.SubscriptionName = @SubscriptionName)
            ) cov
            WHERE ac.Archived = 0
              AND COALESCE(ac.DisplayProvisioningState, ac.ProvisioningState) = 'Succeeded'
              AND (@BenefitKind IS NULL OR ac.BenefitKind = @BenefitKind)
            ORDER BY ac.CommitmentName;
            """;

        var rows = await QueryAsync(
            sql,
            reader =>
            {
                var usedCost = ReadDecimal(reader, 18);
                var unusedCost = ReadDecimal(reader, 19);
                var totalCost = usedCost + unusedCost;
                var expiry = reader.IsDBNull(14) ? (DateTime?)null : reader.GetDateTime(14);

                var utilization1D = reader.IsDBNull(15) ? (decimal?)null : reader.GetDecimal(15);
                var utilization7D = reader.IsDBNull(16) ? (decimal?)null : reader.GetDecimal(16);
                var utilization30D = reader.IsDBNull(17) ? (decimal?)null : reader.GetDecimal(17);

                // Utilizacao derivada do FOCUS: parcela do custo amortizado que
                // foi efetivamente consumida por algum recurso no periodo.
                var effectiveUtilization = totalCost <= 0 ? 0m : Math.Round(usedCost / totalCost * 100m, 2);

                return new CommitmentListItemDto(
                    CommitmentArmId: ReadRequiredString(reader, 0),
                    CommitmentId: ReadNullableString(reader, 1),
                    CommitmentName: ReadNullableString(reader, 2),
                    BenefitKind: ReadNullableString(reader, 3) ?? "Unknown",
                    Status: ReadNullableString(reader, 4),
                    ReservedSku: ReadNullableString(reader, 5),
                    ReservedResourceType: ReadNullableString(reader, 6),
                    RegionName: ReadNullableString(reader, 7),
                    Quantity: reader.IsDBNull(8) ? null : reader.GetInt32(8),
                    Term: ReadNullableString(reader, 9),
                    BillingPlan: ReadNullableString(reader, 10),
                    AppliedScopeType: ReadNullableString(reader, 11),
                    InstanceFlexibility: ReadNullableString(reader, 12),
                    Renew: !reader.IsDBNull(13) && reader.GetBoolean(13),
                    ExpiryDateUtc: expiry,
                    DaysToExpiry: expiry.HasValue ? (int)Math.Floor((expiry.Value.Date - DateTime.UtcNow.Date).TotalDays) : null,
                    Utilization1DPercent: utilization1D,
                    Utilization7DPercent: utilization7D,
                    Utilization30DPercent: utilization30D,
                    EffectiveUtilizationPercent: effectiveUtilization,
                    // A utilizacao oficial da API espelha o portal; a do FOCUS so
                    // entra quando a reserva nao foi coletada via Microsoft.Capacity.
                    DisplayUtilizationPercent: utilization30D ?? utilization7D ?? effectiveUtilization,
                    ReservedHoursUsed: ReadDecimal(reader, 22),
                    ReservedHoursAvailable: ReadDecimal(reader, 23),
                    UsedCost: usedCost,
                    UnusedCost: unusedCost,
                    SavingsVsList: ReadDecimal(reader, 20),
                    ResourcesCovered: reader.IsDBNull(21) ? 0 : reader.GetInt32(21),
                    BillingCurrency: ReadNullableString(reader, 24));
            },
            [
                new DbParameterModel("@BillingPeriod", billingPeriod),
                new DbParameterModel("@SubscriptionName", query.SubscriptionName),
                new DbParameterModel("@BenefitKind", query.BenefitKind),
            ],
            cancellationToken);

        return rows.ToList();
    }

    private async Task<IReadOnlyList<CommitmentResourceMapRowDto>> GetResourceMapAsync(
        string billingPeriod,
        CommitmentQueryParameters query,
        IReadOnlyList<CommitmentListItemDto> commitments,
        decimal periodHours,
        CancellationToken cancellationToken)
    {
        const string sql = """
            SELECT
                c.CommitmentArmId,
                COALESCE(ac.CommitmentName, c.CommitmentName)        AS CommitmentName,
                COALESCE(ac.BenefitKind, c.BenefitKind, 'Unknown')   AS BenefitKind,
                COALESCE(ac.SkuName, c.ReservedSku)                  AS ReservedSku,
                c.ResourceId,
                MAX(c.ResourceName)                                  AS ResourceName,
                MAX(c.ResourceGroup)                                 AS ResourceGroup,
                MAX(c.SubscriptionName)                              AS SubscriptionName,
                MAX(c.ResourceSku)                                   AS ResourceSku,
                MAX(c.VCpuCount)                                     AS VCpuCount,
                MIN(c.CoverageType)                                  AS CoverageType,
                SUM(ISNULL(c.ReservedQuantityUsed, 0))               AS ReservedHoursUsed
            FROM cost.vw_CommitmentCoverage c
            INNER JOIN cost.AzureCommitment ac
                    ON LOWER(ac.CommitmentArmId) = LOWER(c.CommitmentArmId)
            WHERE c.BillingPeriod = @BillingPeriod
              AND (@SubscriptionName IS NULL OR c.SubscriptionName = @SubscriptionName)
              AND (@BenefitKind IS NULL OR ac.BenefitKind = @BenefitKind)
              AND ac.Archived = 0
              AND COALESCE(ac.DisplayProvisioningState, ac.ProvisioningState) = 'Succeeded'
            GROUP BY c.CommitmentArmId, c.ResourceId,
                     COALESCE(ac.CommitmentName, c.CommitmentName),
                     COALESCE(ac.BenefitKind, c.BenefitKind, 'Unknown'),
                     COALESCE(ac.SkuName, c.ReservedSku)
            ORDER BY CommitmentName, ReservedHoursUsed DESC;
            """;

        var rows = await QueryAsync(
            sql,
            reader => new CommitmentResourceMapRowDto(
                CommitmentArmId: ReadRequiredString(reader, 0),
                CommitmentName: ReadNullableString(reader, 1),
                BenefitKind: ReadRequiredString(reader, 2),
                ReservedSku: ReadNullableString(reader, 3),
                ResourceId: ReadRequiredString(reader, 4),
                ResourceName: ReadNullableString(reader, 5),
                ResourceGroup: ReadNullableString(reader, 6),
                SubscriptionName: ReadNullableString(reader, 7),
                ResourceSku: ReadNullableString(reader, 8),
                VCpuCount: reader.IsDBNull(9) ? null : reader.GetInt32(9),
                CoverageType: ReadRequiredString(reader, 10),
                ReservedHoursUsed: ReadDecimal(reader, 11),
                ReservedSharePercent: 0m,
                ResourceSharePercent: 0m),
            [
                new DbParameterModel("@BillingPeriod", billingPeriod),
                new DbParameterModel("@SubscriptionName", query.SubscriptionName),
                new DbParameterModel("@BenefitKind", query.BenefitKind),
            ],
            cancellationToken);

        var capacityByCommitment = commitments.ToDictionary(
            x => x.CommitmentArmId,
            x => x.ReservedHoursAvailable,
            StringComparer.OrdinalIgnoreCase);

        // Dois denominadores: a capacidade da reserva (soma das VMs fecha a
        // utilizacao da reserva) e o mes padrao de 730h (soma das reservas
        // mostra o quanto a maquina ficou coberta).
        return rows
            .Select(row =>
            {
                var capacity = capacityByCommitment.GetValueOrDefault(row.CommitmentArmId);

                return row with
                {
                    ReservedSharePercent = capacity <= 0
                        ? 0m
                        : Math.Round(row.ReservedHoursUsed / capacity * 100m, 1),
                    ResourceSharePercent = periodHours <= 0
                        ? 0m
                        : Math.Round(Math.Min(100m, row.ReservedHoursUsed / periodHours * 100m), 1),
                };
            })
            .ToList();
    }

    /// <summary>
    /// Horas cobraveis do periodo: 730h para um mes fechado, proporcional para
    /// o mes corrente ainda em andamento.
    /// </summary>
    private async Task<decimal> GetPeriodHoursAsync(string billingPeriod, CancellationToken cancellationToken)
    {
        const string sql = """
            SELECT COUNT(DISTINCT ChargePeriodStart) AS PeriodDays
            FROM cost.CostFact
            WHERE BillingPeriod = @BillingPeriod;
            """;

        var rows = await QueryAsync(
            sql,
            reader => reader.IsDBNull(0) ? 0 : reader.GetInt32(0),
            [new DbParameterModel("@BillingPeriod", billingPeriod)],
            cancellationToken);

        var periodDays = rows.FirstOrDefault();
        return periodDays <= 0 ? StandardMonthHours : Math.Min(StandardMonthHours, periodDays * 24m);
    }

    private static IReadOnlyList<CoveredResourceDto> BuildCoveredResources(
        IReadOnlyList<CommitmentResourceMapRowDto> resourceMap,
        decimal periodHours)
    {
        return resourceMap
            .GroupBy(x => x.ResourceId, StringComparer.OrdinalIgnoreCase)
            .Select(group =>
            {
                var first = group.First();
                var coveredHours = group.Sum(x => x.ReservedHoursUsed);

                return new CoveredResourceDto(
                    ResourceId: group.Key,
                    ResourceName: first.ResourceName,
                    ResourceGroup: first.ResourceGroup,
                    SubscriptionName: first.SubscriptionName,
                    ResourceSku: first.ResourceSku,
                    VCpuCount: first.VCpuCount,
                    CoveredHours: coveredHours,
                    CoveragePercent: periodHours <= 0
                        ? 0m
                        : Math.Round(Math.Min(100m, coveredHours / periodHours * 100m), 1),
                    ReservationCount: group.Select(x => x.CommitmentArmId).Distinct(StringComparer.OrdinalIgnoreCase).Count());
            })
            .OrderBy(x => x.ResourceName ?? x.ResourceId, StringComparer.OrdinalIgnoreCase)
            .ToList();
    }

    private async Task<SpendTotals> GetSpendTotalsAsync(        string billingPeriod,
        CommitmentQueryParameters query,
        CancellationToken cancellationToken)
    {
        const string sql = """
            SELECT
                (SELECT ISNULL(SUM(OnDemandCost), 0)
                 FROM cost.vw_UncoveredComputeResources
                 WHERE BillingPeriod = @BillingPeriod
                   AND (@SubscriptionName IS NULL OR SubscriptionName = @SubscriptionName))      AS OnDemandCost,
                (SELECT COUNT(DISTINCT ResourceId)
                 FROM cost.vw_CommitmentCoverage
                 WHERE BillingPeriod = @BillingPeriod
                   AND (@SubscriptionName IS NULL OR SubscriptionName = @SubscriptionName))      AS ResourcesCovered,
                (SELECT TOP 1 BillingCurrency
                 FROM cost.CostFact
                 WHERE BillingPeriod = @BillingPeriod AND BillingCurrency IS NOT NULL)           AS BillingCurrency;
            """;

        var rows = await QueryAsync(
            sql,
            reader => new SpendTotals(
                ReadDecimal(reader, 0),
                reader.IsDBNull(1) ? 0 : reader.GetInt32(1),
                ReadNullableString(reader, 2)),
            [
                new DbParameterModel("@BillingPeriod", billingPeriod),
                new DbParameterModel("@SubscriptionName", query.SubscriptionName),
            ],
            cancellationToken);

        return rows.FirstOrDefault() ?? new SpendTotals(0m, 0, null);
    }

    private async Task<IReadOnlyList<string>> GetSubscriptionsAsync(
        string billingPeriod,
        CancellationToken cancellationToken)
    {
        const string sql = """
            SELECT DISTINCT SubscriptionName
            FROM cost.CostFact
            WHERE BillingPeriod = @BillingPeriod
              AND SubscriptionName IS NOT NULL
              AND LTRIM(RTRIM(SubscriptionName)) <> ''
            ORDER BY SubscriptionName;
            """;

        return await QueryAsync(
            sql,
            reader => ReadRequiredString(reader, 0),
            [new DbParameterModel("@BillingPeriod", billingPeriod)],
            cancellationToken);
    }

    private async Task<IReadOnlyList<T>> QueryAsync<T>(
        string sql,
        Func<IDataReader, T> map,
        IEnumerable<DbParameterModel> parameters,
        CancellationToken cancellationToken)
    {
        var connection = _dbContext.Database.GetDbConnection();
        if (connection.State != ConnectionState.Open)
        {
            await connection.OpenAsync(cancellationToken);
        }

        await using var command = connection.CreateCommand();
        command.CommandText = sql;
        command.CommandType = CommandType.Text;

        foreach (var parameter in parameters)
        {
            var dbParameter = command.CreateParameter();
            dbParameter.ParameterName = parameter.Name;
            dbParameter.Value = parameter.Value ?? DBNull.Value;
            command.Parameters.Add(dbParameter);
        }

        var results = new List<T>();
        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        while (await reader.ReadAsync(cancellationToken))
        {
            results.Add(map(reader));
        }

        return results;
    }

    private static string? NormalizeBillingPeriod(string? billingPeriod)
    {
        if (string.IsNullOrWhiteSpace(billingPeriod))
        {
            return null;
        }

        var digits = new string(billingPeriod.Where(char.IsDigit).ToArray());
        return digits.Length == 6 ? digits : null;
    }

    /// <summary>
    /// Sem filtro explicito, cai no ultimo periodo com custo carregado: no inicio
    /// do mes o periodo corrente ainda nao tem consumo de reserva registrado.
    /// </summary>
    private async Task<string> ResolveBillingPeriodAsync(string? requested, CancellationToken cancellationToken)
    {
        var normalized = NormalizeBillingPeriod(requested);
        if (normalized is not null)
        {
            return normalized;
        }

        const string sql = """
            SELECT TOP 1 BillingPeriod
            FROM cost.vw_CommitmentUtilization
            ORDER BY BillingPeriod DESC;
            """;

        var rows = await QueryAsync(sql, reader => ReadRequiredString(reader, 0), [], cancellationToken);
        return rows.FirstOrDefault() ?? DateTime.UtcNow.ToString("yyyyMM");
    }

    private static decimal ReadDecimal(IDataReader reader, int index)
    {
        return reader.IsDBNull(index) ? 0m : Convert.ToDecimal(reader.GetValue(index));
    }

    private static string? ReadNullableString(IDataReader reader, int index)
    {
        return reader.IsDBNull(index) ? null : reader.GetString(index);
    }

    private static string ReadRequiredString(IDataReader reader, int index)
    {
        return reader.IsDBNull(index) ? string.Empty : reader.GetString(index);
    }

    private sealed record SpendTotals(decimal OnDemandCost, int ResourcesCovered, string? BillingCurrency);

    private sealed record DbParameterModel(string Name, object? Value);
}
