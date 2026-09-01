-- View: cost.vw_CommitmentUtilization
-- Modulo 7 - consolida por commitment e periodo de faturamento o custo
-- efetivamente utilizado versus a parcela ociosa (CommitmentDiscountStatus
-- = Unused no FOCUS), que e o indicador de desperdicio da reserva.
--
-- Linhas ChargeCategory = 'Purchase' ficam de fora: representam a compra da
-- reserva (nao o consumo) e carregam apenas o id do reservationOrder, sem o
-- segmento /reservations/{id}, entao nunca correlacionam com um recurso.
--
-- Executed via dynamic SQL so CREATE OR ALTER survives EF idempotent scripts.
EXEC(N'
CREATE OR ALTER VIEW cost.vw_CommitmentUtilization AS
SELECT
    cf.CommitmentDiscountId                                    AS CommitmentArmId,
    cf.BillingPeriod,
    MAX(cf.CommitmentDiscountName)                             AS CommitmentName,
    MAX(cf.CommitmentDiscountType)                             AS CommitmentDiscountType,
    MAX(cf.CommitmentDiscountCategory)                         AS CommitmentCategory,
    MAX(cf.BillingCurrency)                                    AS BillingCurrency,

    SUM(CASE WHEN cf.CommitmentDiscountStatus = ''Unused'' THEN 0 ELSE ISNULL(cf.EffectiveCost, 0) END) AS UsedCost,
    SUM(CASE WHEN cf.CommitmentDiscountStatus = ''Unused'' THEN ISNULL(cf.EffectiveCost, 0) ELSE 0 END) AS UnusedCost,
    SUM(ISNULL(cf.EffectiveCost, 0))                           AS TotalCost,
    SUM(CASE WHEN cf.CommitmentDiscountStatus = ''Unused'' THEN 0 ELSE ISNULL(cf.ListCost, 0) - ISNULL(cf.EffectiveCost, 0) END) AS SavingsVsList,

    COUNT(DISTINCT CASE WHEN cf.CommitmentDiscountStatus = ''Unused'' THEN NULL ELSE cf.ResourceId END) AS ResourcesCovered,
    MIN(cf.ChargePeriodStart)                                  AS FirstSeen,
    MAX(cf.ChargePeriodStart)                                  AS LastSeen
FROM cost.CostFact cf
WHERE cf.CommitmentDiscountId IS NOT NULL
  AND (cf.ChargeCategory IS NULL OR cf.ChargeCategory <> ''Purchase'')
GROUP BY cf.CommitmentDiscountId, cf.BillingPeriod;
');
