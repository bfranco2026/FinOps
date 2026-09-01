-- View: cost.vw_UncoveredComputeResources
-- Modulo 7 - maquinas virtuais com custo on-demand que nao receberam nenhum
-- desconto de commitment no periodo. Base do widget "VMs elegiveis sem RI".
--
-- Reaproveita a classificacao de categoria ja centralizada em
-- cost.vw_ResourceCategoryCost para nao duplicar as regras de ResourceType.
--
-- Executed via dynamic SQL so CREATE OR ALTER survives EF idempotent scripts.
EXEC(N'
CREATE OR ALTER VIEW cost.vw_UncoveredComputeResources AS
WITH vm_costs AS
(
    SELECT
        rc.BillingPeriod,
        rc.SubscriptionId,
        rc.SubscriptionName,
        rc.ResourceGroup,
        rc.ResourceId,
        rc.ResourceName,
        rc.BillingCurrency,
        cf.CommitmentDiscountId,
        cf.EffectiveCost,
        cf.ListCost,
        cf.PricingQuantity,
        cf.ChargePeriodStart
    FROM cost.vw_ResourceCategoryCost rc
    INNER JOIN cost.CostFact cf
        ON cf.CostFactId = rc.CostFactId
    WHERE rc.CategoryCode = ''VirtualMachine''
      AND rc.ResourceId IS NOT NULL
)
SELECT
    v.BillingPeriod,
    v.SubscriptionId,
    v.SubscriptionName,
    v.ResourceGroup,
    v.ResourceId,
    MAX(v.ResourceName)                                        AS ResourceName,
    MAX(v.BillingCurrency)                                     AS BillingCurrency,
    MAX(inv.Sku)                                               AS Sku,
    MAX(inv.Location)                                          AS Location,
    MAX(inv.VCpuCount)                                         AS VCpuCount,
    MAX(inv.MemoryGB)                                          AS MemoryGB,
    MAX(inv.OperatingSystem)                                   AS OperatingSystem,

    SUM(ISNULL(v.EffectiveCost, 0))                            AS OnDemandCost,
    SUM(ISNULL(v.ListCost, 0))                                 AS ListCost,
    SUM(ISNULL(v.PricingQuantity, 0))                          AS BilledQuantity,
    COUNT(DISTINCT v.ChargePeriodStart)                        AS BilledDays
FROM vm_costs v
LEFT JOIN cost.AzureInventory inv
    ON LOWER(inv.ResourceId) = LOWER(v.ResourceId)
GROUP BY v.BillingPeriod, v.SubscriptionId, v.SubscriptionName, v.ResourceGroup, v.ResourceId
HAVING MAX(CASE WHEN v.CommitmentDiscountId IS NOT NULL THEN 1 ELSE 0 END) = 0
   AND SUM(ISNULL(v.EffectiveCost, 0)) > 0;
');
