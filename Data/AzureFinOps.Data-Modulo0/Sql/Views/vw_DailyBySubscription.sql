-- View: cost.vw_DailyBySubscription
-- Custo diario por assinatura (billed + effective).
-- NOTA: CREATE/ALTER VIEW deve ser a primeira instrucao de um batch T-SQL.
-- Executado via SQL dinamico (EXEC) para sobreviver ao bloco IF/BEGIN...END
-- que o EF Core adiciona ao gerar o script idempotente (dotnet ef migrations
-- script --idempotent).
EXEC(N'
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
');
