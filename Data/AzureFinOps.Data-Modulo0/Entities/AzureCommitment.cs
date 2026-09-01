namespace AzureFinOps.Data.Entities;

/// <summary>
/// Metadados de compromissos de compra (Reservations e Savings Plans) coletados
/// das APIs Microsoft.Capacity e Microsoft.BillingBenefits.
/// Complementa o FOCUS, que nao expoe vencimento, termo, renovacao nem a
/// utilizacao agregada exibida no portal.
/// Mapeado para: cost.AzureCommitment.
/// </summary>
public class AzureCommitment
{
    public string CommitmentId { get; set; } = string.Empty;

    /// <summary>ARM id completo; chave de juncao com CostFact.CommitmentDiscountId.</summary>
    public string CommitmentArmId { get; set; } = string.Empty;

    /// <summary>Reservation ou SavingsPlan.</summary>
    public string BenefitKind { get; set; } = string.Empty;

    public string? CommitmentOrderId { get; set; }
    public string? CommitmentName { get; set; }
    public string? SkuName { get; set; }
    public string? ReservedResourceType { get; set; }
    public string? RegionId { get; set; }
    public string? RegionName { get; set; }

    /// <summary>Quantidade de instancias reservadas (nulo para Savings Plan).</summary>
    public int? Quantity { get; set; }

    /// <summary>Compromisso monetario por hora/mes (nulo para Reservation).</summary>
    public decimal? CommitmentAmount { get; set; }
    public string? CommitmentGrain { get; set; }
    public string? CommitmentCurrency { get; set; }

    public string? Term { get; set; }
    public string? BillingPlan { get; set; }
    public string? AppliedScopeType { get; set; }
    public string? InstanceFlexibility { get; set; }
    public string? ProvisioningState { get; set; }
    public string? DisplayProvisioningState { get; set; }
    public bool Archived { get; set; }

    public DateTime? PurchaseDateUtc { get; set; }
    public DateTime? EffectiveDateUtc { get; set; }
    public DateTime? ExpiryDateUtc { get; set; }

    public bool Renew { get; set; }
    public string? RenewSourceArmId { get; set; }
    public string? RenewDestinationArmId { get; set; }

    public decimal? Utilization1DPercent { get; set; }
    public decimal? Utilization7DPercent { get; set; }
    public decimal? Utilization30DPercent { get; set; }
    public string? UtilizationTrend { get; set; }

    public DateTime LastSyncUtc { get; set; }
}
