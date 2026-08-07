-- View: cost.vw_ChargebackByCostCenter
-- Showback / Chargeback por centro de custo (tag CostCenter) e periodo.
CREATE OR ALTER VIEW cost.vw_ChargebackByCostCenter AS
SELECT
    BillingPeriod,
    Tag_CostCenter             AS CostCenter,
    BillingCurrency,
    SUM(BilledCost)            AS BilledCost
FROM cost.CostFact
WHERE Tag_CostCenter IS NOT NULL
GROUP BY BillingPeriod, Tag_CostCenter, BillingCurrency;
