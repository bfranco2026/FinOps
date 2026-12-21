namespace AzureFinOps.Data.Entities;

/// <summary>
/// Tabela FATO - custo normalizado e tipado (alinhada ao FOCUS).
/// Contem BilledCost (custo faturado) e EffectiveCost (amortizado) separados,
/// tags mais usadas extraidas em colunas para consultas rapidas, e um RowHash
/// para idempotencia (dedupe) da carga.
/// Mapeada para: cost.CostFact
/// </summary>
public class CostFact
{
    public long CostFactId { get; set; }

    // Chaves de negocio
    public DateOnly ChargePeriodStart { get; set; }
    public DateOnly? ChargePeriodEnd { get; set; }
    public string? BillingPeriod { get; set; } // AAAAMM

    // Provedor de nuvem (Azure, AWS, GCP...) - base para o modelo multi-cloud.
    public string? ProviderName { get; set; }

    public string? SubscriptionId { get; set; }
    public string? SubscriptionName { get; set; }
    public string? ResourceGroup { get; set; } // derivado do ResourceId
    public string? ResourceId { get; set; }
    public string? ResourceName { get; set; }
    public string? ResourceType { get; set; }

    public string? ServiceCategory { get; set; }
    public string? ServiceName { get; set; }
    public string? ChargeCategory { get; set; }
    public string? ChargeDescription { get; set; }

    public string? RegionId { get; set; }
    public string? RegionName { get; set; }

    // Metricas
    public decimal? BilledCost { get; set; }
    public decimal? EffectiveCost { get; set; }
    public decimal? ListCost { get; set; }
    public decimal? ContractedCost { get; set; }
    public string? BillingCurrency { get; set; }

    public decimal? PricingQuantity { get; set; }
    public string? PricingUnit { get; set; }

    // Commitment
    public string? CommitmentDiscountId { get; set; }
    public string? CommitmentDiscountName { get; set; }
    public string? CommitmentDiscountType { get; set; }
    public string? CommitmentDiscountCategory { get; set; }

    /// <summary>Used = beneficio consumido por um recurso; Unused = capacidade ociosa.</summary>
    public string? CommitmentDiscountStatus { get; set; }

    /// <summary>Quantidade normalizada, base para instance size flexibility.</summary>
    public decimal? CommitmentDiscountQuantity { get; set; }
    public string? CommitmentDiscountUnit { get; set; }

    // SKU / modelo de preco
    public string? SkuId { get; set; }
    public string? SkuPriceId { get; set; }
    public string? PricingCategory { get; set; }

    // Campos usados pela alocacao de custo por VM (modulo Custo por VM).
    // Anulaveis: linhas carregadas antes deste modulo ficam NULL ate a recarga.
    public decimal? ConsumedQuantity { get; set; }
    public string? SkuMeter { get; set; }
    public string? SkuMeterCategory { get; set; }

    // Tags mais usadas (extraidas do JSON no MERGE)
    public string? TagEnvironment { get; set; }
    public string? TagApplication { get; set; }
    public string? TagCostCenter { get; set; }
    public string? TagOwner { get; set; }
    public string? TagsJson { get; set; }

    // Rastreabilidade
    public string? SourceBlobPath { get; set; }
    public byte[]? RowHash { get; set; } // dedupe (idempotencia)
    public DateTime LoadedAtUtc { get; set; }
}
