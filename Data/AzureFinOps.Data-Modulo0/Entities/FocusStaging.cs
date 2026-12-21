namespace AzureFinOps.Data.Entities;

/// <summary>
/// Tabela de STAGING - carga bruta do export FOCUS (CSV/Parquet).
/// Todas as colunas de custo/data ficam como string para tolerar variacoes
/// de versao FOCUS e problemas de locale/decimal. A tipagem acontece no MERGE
/// para <see cref="CostFact"/> via a stored procedure usp_MergeStagingToFact.
/// Mapeada para: cost.Focus_Staging
/// </summary>
public class FocusStaging
{
    // Chave tecnica somente para o EF rastrear linhas (nao existe no FOCUS).
    public long StagingId { get; set; }

    // Identificacao / faturamento
    public string? BilledCost { get; set; }
    public string? EffectiveCost { get; set; }
    public string? ListCost { get; set; }
    public string? ContractedCost { get; set; }
    public string? BillingAccountId { get; set; }
    public string? BillingAccountName { get; set; }
    public string? BillingCurrency { get; set; }
    public string? BillingPeriodStart { get; set; }
    public string? BillingPeriodEnd { get; set; }

    // Periodo do consumo
    public string? ChargePeriodStart { get; set; }
    public string? ChargePeriodEnd { get; set; }

    // Classificacao da cobranca
    public string? ChargeCategory { get; set; }
    public string? ChargeClass { get; set; }
    public string? ChargeDescription { get; set; }
    public string? ChargeFrequency { get; set; }

    // Conta / assinatura (sub account)
    public string? SubAccountId { get; set; }
    public string? SubAccountName { get; set; }

    // Servico
    public string? ServiceCategory { get; set; }
    public string? ServiceName { get; set; }

    // Recurso
    public string? ResourceId { get; set; }
    public string? ResourceName { get; set; }
    public string? ResourceType { get; set; }
    public string? RegionId { get; set; }
    public string? RegionName { get; set; }
    public string? AvailabilityZone { get; set; }

    // Medicao / preco
    public string? ConsumedQuantity { get; set; }
    public string? ConsumedUnit { get; set; }
    public string? PricingQuantity { get; set; }
    public string? PricingUnit { get; set; }
    public string? ListUnitPrice { get; set; }
    public string? ContractedUnitPrice { get; set; }

    // Descontos / commitments (reservas / savings plan)
    public string? CommitmentDiscountId { get; set; }
    public string? CommitmentDiscountName { get; set; }
    public string? CommitmentDiscountType { get; set; }
    public string? CommitmentDiscountCategory { get; set; }
    public string? CommitmentDiscountStatus { get; set; }
    public string? CommitmentDiscountQuantity { get; set; }
    public string? CommitmentDiscountUnit { get; set; }

    // SKU / modelo de preco
    public string? SkuId { get; set; }
    public string? SkuPriceId { get; set; }
    public string? PricingCategory { get; set; }

    // Meter (modulo Custo por VM)
    public string? SkuMeter { get; set; }
    public string? SkuMeterCategory { get; set; } // coluna x_SkuMeterCategory

    // Provedor / publicador
    public string? ProviderName { get; set; }
    public string? PublisherName { get; set; }
    public string? InvoiceIssuerName { get; set; }

    // Tags (JSON bruto vindo do FOCUS)
    public string? Tags { get; set; }

    // Rastreabilidade da carga
    public string? SourceBlobPath { get; set; }
    public DateTime LoadedAtUtc { get; set; }
}
