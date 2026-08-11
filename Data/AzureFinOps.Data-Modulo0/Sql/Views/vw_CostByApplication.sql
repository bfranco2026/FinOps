-- View: cost.vw_CostByApplication
-- Custo consolidado por APLICACAO (VM + OS + disco + rede via tag Application).
-- NOTA: CREATE/ALTER VIEW deve ser a primeira instrucao de um batch T-SQL.
-- Executado via SQL dinamico (EXEC) para sobreviver ao bloco IF/BEGIN...END
-- que o EF Core adiciona ao gerar o script idempotente (dotnet ef migrations
-- script --idempotent).
EXEC(N'
CREATE OR ALTER VIEW cost.vw_CostByApplication AS
SELECT
    Tag_Application            AS Application,
    ServiceCategory,
    ServiceName,
    BillingCurrency,
    SUM(BilledCost)            AS BilledCost,
    SUM(EffectiveCost)        AS EffectiveCost
FROM cost.CostFact
WHERE Tag_Application IS NOT NULL
GROUP BY Tag_Application, ServiceCategory, ServiceName, BillingCurrency;
');
