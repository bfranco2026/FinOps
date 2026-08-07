-- View: cost.vw_DailyBySubscription
-- Custo diario por assinatura (billed + effective).
CREATE OR ALTER VIEW cost.vw_DailyBySubscription AS
SELECT
    ChargePeriodStart          AS UsageDate,
    SubscriptionId,
    SubscriptionName,
    BillingCurrency,
    SUM(BilledCost)            AS BilledCost,
    SUM(EffectiveCost)        AS EffectiveCost
FROM cost.CostFact
GROUP BY ChargePeriodStart, SubscriptionId, SubscriptionName, BillingCurrency;
