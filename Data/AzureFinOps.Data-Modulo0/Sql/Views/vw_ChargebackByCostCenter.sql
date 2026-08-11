-- View: cost.vw_ChargebackByCostCenter
-- Showback / Chargeback por centro de custo (tag CostCenter) e periodo.
-- NOTA: CREATE/ALTER VIEW deve ser a primeira instrucao de um batch T-SQL.
-- Executado via SQL dinamico (EXEC) para sobreviver ao bloco IF/BEGIN...END
-- que o EF Core adiciona ao gerar o script idempotente (dotnet ef migrations
-- script --idempotent).
EXEC(N'
CREATE OR ALTER VIEW cost.vw_ChargebackByCostCenter AS
SELECT
    BillingPeriod,
    Tag_CostCenter             AS CostCenter,
    BillingCurrency,
    SUM(BilledCost)            AS BilledCost
FROM cost.CostFact
WHERE Tag_CostCenter IS NOT NULL
GROUP BY BillingPeriod, Tag_CostCenter, BillingCurrency;
');
