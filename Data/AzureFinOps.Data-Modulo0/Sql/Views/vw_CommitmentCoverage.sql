-- View: cost.vw_CommitmentCoverage
-- Modulo 7 - relaciona cada Reservation / Savings Plan com os recursos que
-- efetivamente consumiram o beneficio, no grao diario.
--
-- Origem: FOCUS ja entrega CommitmentDiscountId + ResourceId por dia; o
-- CommitmentDiscountStatus separa a parcela utilizada da ociosa. Os metadados
-- da reserva (SKU contratada, termo, vencimento) vem de cost.AzureCommitment.
--
-- CommitmentDiscountStatus pode vir nulo em exports FOCUS mais antigos; nesse
-- caso as linhas com commitment sao tratadas como utilizadas.
--
-- Executed via dynamic SQL so CREATE OR ALTER survives EF idempotent scripts.
EXEC(N'
CREATE OR ALTER VIEW cost.vw_CommitmentCoverage AS
SELECT
    cf.CostFactId,
    cf.ChargePeriodStart,
    cf.BillingPeriod,
    cf.CommitmentDiscountId                                   AS CommitmentArmId,
    COALESCE(ac.CommitmentName, cf.CommitmentDiscountName)    AS CommitmentName,
    ac.CommitmentId,
    COALESCE(ac.BenefitKind, cf.CommitmentDiscountType)       AS BenefitKind,
    cf.CommitmentDiscountCategory                             AS CommitmentCategory,
    ac.SkuName                                                AS ReservedSku,
    ac.RegionName                                             AS ReservedRegionName,
    ac.Term,
    ac.ExpiryDateUtc,
    ac.Renew,
    ac.InstanceFlexibility,
    ac.Utilization30DPercent,

    cf.SubscriptionId,
    cf.SubscriptionName,
    cf.ResourceGroup,
    cf.ResourceId,
    cf.ResourceName,
    cf.ResourceType,
    cf.RegionName,
    inv.Sku                                                   AS ResourceSku,
    inv.VCpuCount,
    inv.MemoryGB,

    cf.BillingCurrency,
    cf.EffectiveCost,
    cf.ListCost,
    ISNULL(cf.ListCost, 0) - ISNULL(cf.EffectiveCost, 0)      AS SavingsVsList,
    cf.CommitmentDiscountQuantity,
    cf.CommitmentDiscountUnit,
    cf.PricingQuantity,
    -- Varias VMs dividem a mesma reserva no mesmo dia, entao a unidade de
    -- consumo e hora normalizada e nao dia.
    COALESCE(cf.CommitmentDiscountQuantity, cf.PricingQuantity, 0) AS ReservedQuantityUsed,

    CASE
        WHEN ac.SkuName IS NULL OR inv.Sku IS NULL THEN ''Unknown''
        WHEN LOWER(ac.SkuName) = LOWER(inv.Sku) THEN ''Exact Match''
        ELSE ''Flexibility''
    END AS CoverageType
FROM cost.CostFact cf
LEFT JOIN cost.AzureCommitment ac
    ON LOWER(ac.CommitmentArmId) = LOWER(cf.CommitmentDiscountId)
LEFT JOIN cost.AzureInventory inv
    ON LOWER(inv.ResourceId) = LOWER(cf.ResourceId)
WHERE cf.CommitmentDiscountId IS NOT NULL
  AND (cf.CommitmentDiscountStatus IS NULL OR cf.CommitmentDiscountStatus <> ''Unused'')
  AND cf.ResourceId IS NOT NULL;
');
