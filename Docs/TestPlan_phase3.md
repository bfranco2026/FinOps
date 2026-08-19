# 🧪 Plano de Testes — Fase 3 (Módulo 5 AHB: validação de KPIs e diagnóstico de economia zero)

> Status: ✅ Validado para a regra atual (baseline sem AHB >= custo atual)

## 0. Objetivo

Validar, com SQL, se os números do dashboard AHB batem com a base e identificar por que a previsão de economia pode aparecer zerada.

Este plano está organizado em blocos de execução sequencial. Rode na ordem.

---

## 0.1 Escopo da rodada concluída (2026-08-19)

- Coleta de inventário AHB atualizada com correlação SQL VM -> VM via `VmResourceId`.
- Cálculo backend ajustado para impedir baseline invertido:
    - `EstimatedCostWithoutAhb = max(EstimatedCostWithoutAhbRaw, CurrentCost)`.
- Publicação realizada em ambiente de teste IIS e validação SQL + UI executada.

Resultado consolidado da rodada:
- Consistência entre SQL e API/UI: confirmada.
- Baseline invertido (`Estimated < Current`): eliminado.
- Economia anualizada: permaneceu `0`, agora por comportamento da regra atual (não por erro de cálculo).

---

## 1. Parâmetros do teste

Use os mesmos filtros da tela (especialmente `billingPeriod`, `subscription`, `resourceFamily`, `ahbState`).

```sql
DECLARE @BillingPeriod VARCHAR(6) = '202608';
DECLARE @SubscriptionName NVARCHAR(200) = NULL;   -- NULL = All
DECLARE @ResourceFamily NVARCHAR(100) = NULL;     -- NULL = All
DECLARE @AhbState NVARCHAR(20) = 'enabled';       -- NULL/all | enabled | disabled | eligible
```

---

## 2. Bloco base (espelha a lógica atual do backend)

Rode este bloco uma vez no início. Ele cria a base filtrada em `#Filtered`, reutilizada em todos os testes seguintes.

```sql
IF OBJECT_ID('tempdb..#Filtered') IS NOT NULL
    DROP TABLE #Filtered;

;WITH
CostByResource AS (
    SELECT
        UPPER(LTRIM(RTRIM(cf.ResourceId))) AS ResourceKey,
        MAX(cf.ResourceName) AS ResourceName,
        MAX(cf.ResourceType) AS CostResourceType,
        MAX(cf.SubscriptionName) AS CostSubscriptionName,
        MAX(cf.ResourceGroup) AS CostResourceGroup,
        MAX(cf.RegionName) AS CostRegionName,
        SUM(COALESCE(cf.EffectiveCost, cf.BilledCost, 0)) AS CurrentCostRaw,
        SUM(COALESCE(cf.ListCost, cf.EffectiveCost, cf.BilledCost, 0)) AS EstimatedNoAhbRaw
    FROM cost.CostFact cf
    WHERE cf.BillingPeriod = @BillingPeriod
      AND cf.ResourceId IS NOT NULL
      AND (@SubscriptionName IS NULL OR cf.SubscriptionName = @SubscriptionName)
    GROUP BY UPPER(LTRIM(RTRIM(cf.ResourceId)))
),
LatestInventory AS (
    SELECT *
    FROM (
        SELECT
            UPPER(LTRIM(RTRIM(ai.ResourceId))) AS ResourceKey,
            ai.SubscriptionName,
            ai.ResourceGroup,
            ai.ResourceName,
            ai.ResourceType,
            ai.Location,
            ai.Sku,
            ai.VCpuCount,
            ai.MemoryGB,
            ai.LicenseType,
            ai.HybridBenefitEnabled,
            ai.OperatingSystem,
            ai.SqlEdition,
            ai.SqlServiceTier,
            ai.LastInventoryDateUtc,
            ROW_NUMBER() OVER (
                PARTITION BY UPPER(LTRIM(RTRIM(ai.ResourceId)))
                ORDER BY ai.LastInventoryDateUtc DESC
            ) AS rn
        FROM cost.AzureInventory ai
        WHERE ai.ResourceId IS NOT NULL
    ) x
    WHERE x.rn = 1
),
ResourceRows AS (
    SELECT
        c.ResourceKey AS ResourceId,
        c.ResourceName,
        COALESCE(i.ResourceType, c.CostResourceType) AS ResourceType,
        COALESCE(i.SubscriptionName, c.CostSubscriptionName) AS SubscriptionName,
        COALESCE(i.ResourceGroup, c.CostResourceGroup) AS ResourceGroup,
        COALESCE(i.Location, c.CostRegionName) AS Location,
        i.Sku,
        i.VCpuCount,
        i.MemoryGB,
        i.LicenseType,
        i.HybridBenefitEnabled AS InventoryHybridBenefitEnabled,
        i.OperatingSystem,
        i.SqlEdition,
        i.SqlServiceTier,
        ROUND(c.CurrentCostRaw, 2) AS CurrentCost,
        ROUND(c.EstimatedNoAhbRaw, 2) AS EstimatedCostWithoutAhbRaw,
        CASE
            WHEN COALESCE(i.ResourceType, c.CostResourceType) = 'Microsoft.Compute/virtualMachines'
                 AND (
                     (i.OperatingSystem IS NOT NULL AND LOWER(i.OperatingSystem) LIKE '%windows%')
                     OR i.LicenseType = 'Windows_Server'
                 )
                THEN 'Windows VM'
            WHEN COALESCE(i.ResourceType, c.CostResourceType) = 'Microsoft.SqlVirtualMachine/sqlVirtualMachines'
                THEN 'SQL VM'
            WHEN COALESCE(i.ResourceType, c.CostResourceType) = 'Microsoft.Sql/servers/databases'
                THEN 'Azure SQL Database'
            WHEN COALESCE(i.ResourceType, c.CostResourceType) = 'Microsoft.Sql/managedInstances'
                THEN 'SQL Managed Instance'
            WHEN ISNULL(i.HybridBenefitEnabled, 0) = 1
                THEN 'Windows VM'
            WHEN i.LicenseType = 'AHUB'
                THEN 'SQL VM'
            ELSE 'Other'
        END AS ResourceFamily
    FROM CostByResource c
    LEFT JOIN LatestInventory i
        ON i.ResourceKey = c.ResourceKey
),
EligibleOnly AS (
    SELECT
        r.*,
        CASE
            WHEN ISNULL(r.InventoryHybridBenefitEnabled, 0) = 1 THEN 1
            WHEN r.ResourceFamily = 'Windows VM' AND r.LicenseType = 'Windows_Server' THEN 1
            WHEN r.ResourceFamily = 'SQL VM' AND r.LicenseType = 'AHUB' THEN 1
            WHEN r.ResourceFamily IN ('Azure SQL Database', 'SQL Managed Instance') AND r.LicenseType = 'BasePrice' THEN 1
            ELSE 0
        END AS HybridBenefitEnabledFlag
    FROM ResourceRows r
    WHERE r.ResourceFamily IN ('Windows VM', 'SQL VM', 'Azure SQL Database', 'SQL Managed Instance')
),
Filtered AS (
    SELECT
        e.*,
                CAST(
                        ROUND(
                                CASE WHEN e.EstimatedCostWithoutAhbRaw < e.CurrentCost
                                         THEN e.CurrentCost
                                         ELSE e.EstimatedCostWithoutAhbRaw
                                END,
                                2
                        )
                        AS DECIMAL(18,2)
                ) AS EstimatedCostWithoutAhb,
                ROUND(CASE WHEN (
                                                (CASE WHEN e.EstimatedCostWithoutAhbRaw < e.CurrentCost
                                                            THEN e.CurrentCost
                                                            ELSE e.EstimatedCostWithoutAhbRaw
                                                 END) - e.CurrentCost
                                             ) > 0
                                     THEN (
                                                (CASE WHEN e.EstimatedCostWithoutAhbRaw < e.CurrentCost
                                                            THEN e.CurrentCost
                                                            ELSE e.EstimatedCostWithoutAhbRaw
                                                 END) - e.CurrentCost
                                             )
                   ELSE 0 END, 2) AS Savings,
                ROUND(CASE WHEN (
                                                (CASE WHEN e.EstimatedCostWithoutAhbRaw < e.CurrentCost
                                                            THEN e.CurrentCost
                                                            ELSE e.EstimatedCostWithoutAhbRaw
                                                 END) - e.CurrentCost
                                             ) > 0
                                     THEN (
                                                (CASE WHEN e.EstimatedCostWithoutAhbRaw < e.CurrentCost
                                                            THEN e.CurrentCost
                                                            ELSE e.EstimatedCostWithoutAhbRaw
                                                 END) - e.CurrentCost
                                             ) * 12
                   ELSE 0 END, 2) AS AnnualSavings
    FROM EligibleOnly e
    WHERE (@ResourceFamily IS NULL OR e.ResourceFamily = @ResourceFamily)
      AND (
            @AhbState IS NULL
            OR LOWER(@AhbState) = 'all'
            OR (LOWER(@AhbState) = 'enabled'  AND e.HybridBenefitEnabledFlag = 1)
            OR (LOWER(@AhbState) = 'disabled' AND e.HybridBenefitEnabledFlag = 0)
            OR (LOWER(@AhbState) = 'eligible')
          )
)
SELECT *
INTO #Filtered
FROM Filtered;

SELECT COUNT(*) AS LoadedRows FROM #Filtered;
```

Critério de aceite:
- `LoadedRows > 0` para o período selecionado.
- Retorna apenas famílias elegíveis (sem `Other`).

Status da rodada (2026-08-19): ✅ Aprovado

---

## 3. Teste T1 — Reconstrução dos KPIs do card (comparação com a API/UI)

Objetivo: validar os números do topo da tela.

```sql
SELECT
    @BillingPeriod AS BillingPeriod,
    COUNT(*) AS TotalResources,
    COUNT(*) AS EligibleResources,
    SUM(CASE WHEN HybridBenefitEnabledFlag = 1 THEN 1 ELSE 0 END) AS HybridBenefitEnabledResources,
    CAST(CASE WHEN COUNT(*) = 0 THEN 0
              ELSE ROUND(100.0 * SUM(CASE WHEN HybridBenefitEnabledFlag = 1 THEN 1 ELSE 0 END) / COUNT(*), 1)
         END AS DECIMAL(10,1)) AS CoveragePercent,
    CAST(ROUND(SUM(CurrentCost), 2) AS DECIMAL(18,2)) AS CurrentCost,
    CAST(ROUND(SUM(EstimatedCostWithoutAhb), 2) AS DECIMAL(18,2)) AS EstimatedCostWithoutAhb,
    CAST(ROUND(SUM(Savings), 2) AS DECIMAL(18,2)) AS Savings,
    CAST(ROUND(SUM(AnnualSavings), 2) AS DECIMAL(18,2)) AS AnnualSavings
FROM #Filtered;
```

Critério de aceite:
- Os valores devem bater com os cards do dashboard para os mesmos filtros.

Status da rodada (2026-08-19): ✅ Aprovado

Resultados observados por estado:

| AhbState | LoadedRows | HybridBenefitEnabledResources | CoveragePercent | CurrentCost | EstimatedCostWithoutAhb | Savings | AnnualSavings |
|---|---:|---:|---:|---:|---:|---:|---:|
| `enabled` | 16 | 16 | 100.0% | 447.68 | 447.68 | 0.00 | 0.00 |
| `disabled` | 49 | 0 | 0.0% | 1882.84 | 1882.84 | 0.00 | 0.00 |
| `eligible` | 65 | 16 | 24.6% | 2330.52 | 2330.52 | 0.00 | 0.00 |
| `all` | 65 | 16 | 24.6% | 2330.52 | 2330.52 | 0.00 | 0.00 |

---

## 4. Teste T2 — Quebra por família (gráfico)

Objetivo: validar barras de custo atual, custo sem AHB e economia por família.

```sql
-- Execute após o Bloco 2 (#Filtered disponível)
SELECT
    ResourceFamily,
    COUNT(*) AS ResourceCount,
    SUM(CASE WHEN HybridBenefitEnabledFlag = 1 THEN 1 ELSE 0 END) AS HybridBenefitEnabledResources,
    CAST(ROUND(SUM(CurrentCost), 2) AS DECIMAL(18,2)) AS CurrentCost,
    CAST(ROUND(SUM(EstimatedCostWithoutAhb), 2) AS DECIMAL(18,2)) AS EstimatedCostWithoutAhb,
    CAST(ROUND(SUM(Savings), 2) AS DECIMAL(18,2)) AS Savings
FROM #Filtered
GROUP BY ResourceFamily
ORDER BY SUM(Savings) DESC, ResourceFamily ASC;
```

Critério de aceite:
- Famílias e totais iguais aos exibidos no gráfico.

Status da rodada (2026-08-19): ✅ Aprovado

---

## 5. Teste T3 — Diagnóstico de economia zerada

Objetivo: identificar por que `EstimatedCostWithoutAhb = CurrentCost` (ou muito próximo), causando `Savings = 0`.

### T3.1 Cobertura de ListCost (principal hipótese)

```sql
-- Execute após o Bloco 2 (#Filtered disponível)
SELECT
    COUNT(*) AS TotalResources,
    SUM(CASE WHEN EstimatedCostWithoutAhb = CurrentCost THEN 1 ELSE 0 END) AS SameCostResources,
    SUM(CASE WHEN EstimatedCostWithoutAhb > CurrentCost THEN 1 ELSE 0 END) AS PositiveDeltaResources,
    SUM(CASE WHEN EstimatedCostWithoutAhb < CurrentCost THEN 1 ELSE 0 END) AS NegativeDeltaResources,
    CAST(ROUND(100.0 * SUM(CASE WHEN EstimatedCostWithoutAhb = CurrentCost THEN 1 ELSE 0 END) / NULLIF(COUNT(*),0), 2) AS DECIMAL(10,2)) AS SameCostPct
FROM #Filtered;
```

Leitura esperada:
- Se `SameCostPct` estiver muito alto, a economia tende a zero.

Status da rodada (2026-08-19): ✅ Aprovado

Resultado observado (estado `enabled`):
- `TotalResources = 16`
- `SameCostResources = 16`
- `PositiveDeltaResources = 0`
- `NegativeDeltaResources = 0`
- `SameCostPct = 100.00`

Interpretação:
- Após o ajuste do baseline, o comportamento passou de `NegativeDelta` para `SameCost`, removendo inconsistência matemática.

### T3.2 Qualidade do ListCost na fato (fonte do delta)

```sql
SELECT
    COUNT(*) AS CostFactRows,
    SUM(CASE WHEN cf.ListCost IS NULL THEN 1 ELSE 0 END) AS NullListCostRows,
    CAST(ROUND(100.0 * SUM(CASE WHEN cf.ListCost IS NULL THEN 1 ELSE 0 END) / NULLIF(COUNT(*),0), 2) AS DECIMAL(10,2)) AS NullListCostPct,
    SUM(CASE WHEN cf.ListCost IS NOT NULL AND cf.EffectiveCost IS NOT NULL AND cf.ListCost > cf.EffectiveCost THEN 1 ELSE 0 END) AS PositiveListMinusEffectiveRows
FROM cost.CostFact cf
WHERE cf.BillingPeriod = @BillingPeriod
  AND cf.ResourceId IS NOT NULL
  AND (@SubscriptionName IS NULL OR cf.SubscriptionName = @SubscriptionName);
```

Leitura esperada:
- Se `NullListCostPct` for alto, o backend cai para `EffectiveCost/BilledCost`, reduzindo economia prevista.

Status da rodada (2026-08-19): ✅ Aprovado

Resultado observado:
- `CostFactRows = 20337`
- `NullListCostRows = 0`
- `NullListCostPct = 0.00`
- `PositiveListMinusEffectiveRows = 165`

### T3.3 Top recursos com potencial real (se existir)

```sql
-- Execute após o Bloco 2 (#Filtered disponível)
SELECT TOP (20)
    ResourceId,
    ResourceName,
    ResourceFamily,
    LicenseType,
    CurrentCost,
    EstimatedCostWithoutAhb,
    Savings,
    AnnualSavings
FROM #Filtered
WHERE Savings > 0
ORDER BY Savings DESC, CurrentCost DESC;
```

Leitura esperada:
- Se não retornar linhas, não há evidência de delta positivo no dataset filtrado.

Status da rodada (2026-08-19): ✅ Aprovado

Resultado observado:
- Nenhuma linha retornada (`Savings > 0` não encontrado nesta rodada).

---

## 6. Teste T4 — Efeito do filtro AHB State

Objetivo: validar se o resultado em `Enabled` naturalmente puxa economia para zero.

```sql
-- Repita o Bloco 2 + T1 para cada estado:
-- @AhbState = 'enabled'
-- @AhbState = 'disabled'
-- @AhbState = 'eligible'
-- @AhbState = 'all'
```

Critério de análise:
- Se `enabled` zera economia e `disabled` mostra potencial, comportamento é consistente com benefícios já aplicados.

Status da rodada (2026-08-19): ✅ Executado

Resultado observado:
- `enabled`: 16 recursos, cobertura 100%, economia 0.
- `disabled`: 49 recursos, cobertura 0%, economia 0.
- `eligible/all`: 65 recursos, cobertura 24.6%, economia 0.

Interpretação:
- A economia zerada ocorre em todos os estados com a regra atual de baseline mínimo, indicando necessidade de evolução de modelo para previsão de "sem AHB".

---

## 7. Teste T5 — Integridade de inventário para classificação

Objetivo: garantir que classificação de família e elegibilidade não está perdendo sinal de SO/licença.

```sql
SELECT TOP (100)
    ai.ResourceId,
    ai.ResourceType,
    ai.OperatingSystem,
    ai.LicenseType,
    ai.HybridBenefitEnabled,
    ai.LastInventoryDateUtc
FROM cost.AzureInventory ai
WHERE ai.ResourceType IN (
    'Microsoft.Compute/virtualMachines',
    'Microsoft.SqlVirtualMachine/sqlVirtualMachines',
    'Microsoft.Sql/servers/databases',
    'Microsoft.Sql/managedInstances'
)
ORDER BY ai.LastInventoryDateUtc DESC;
```

Critério de aceite:
- Recursos Windows VM devem ter sinal de `OperatingSystem` e/ou `LicenseType` coerente.
- Recursos SQL devem ter `LicenseType` coerente com AHB (`AHUB` ou `BasePrice` conforme família).

Status da rodada (2026-08-19): ✅ Executado para amostra dos recursos exibidos no dashboard e coerente com classificação observada.

---

## 8. Decisão rápida (interpretação)

- Cenário A: `ListCost` majoritariamente nulo e `SameCostPct` alto.
  - Conclusão: economia zero é efeito da qualidade/disponibilidade de dado de preço de lista.
- Cenário B: `Enabled` com 100% cobertura e `disabled` com economia positiva.
  - Conclusão: ambiente já está otimizado para AHB, e o potencial remanescente é baixo.
- Cenário C: sinais de inventário inconsistentes (SO/licença ausentes ou errados).
  - Conclusão: revisão da coleta do Resource Graph e mapeamento de licença é necessária.

Decisão desta rodada (2026-08-19):
- Nem `ListCost` nulo nem inconsistência de inventário foram o bloqueador principal.
- A causa de economia zerada no estado atual é a combinação de:
    - regra de baseline mínimo (sem AHB nunca menor que custo atual), e
    - ausência de uma regra de uplift/preço de referência para simular cenário realista "sem AHB".

---

## 9. Evidências para anexar ao fechamento

1. Resultado do T1 (KPIs) com screenshot do dashboard.
2. Resultado do T3.1 e T3.2 (prova da causa raiz de economia zero).
3. Resultado do T4 comparando `enabled` vs `disabled`.
4. Resultado do T5 para amostra dos recursos principais.

Com essas evidências, será possível fechar se o problema é de regra, filtro ou qualidade de dado.

---

## 10. Próximos passos de implementação

1. Introduzir modelo de estimativa "sem AHB" por família com fator configurável (uplift).
2. Persistir fatores em configuração versionada (por exemplo, `appsettings` com chave por família) e auditar origem do fator.
3. Expor no payload da API os campos auxiliares de auditoria:
    - `EstimatedCostWithoutAhbRaw`
    - `EstimatedCostWithoutAhbMethod` (`ListCost`, `Clamped`, `UpliftFactor`)
4. Documentar no dashboard a regra ativa de estimativa para evitar ambiguidade de leitura.

---

## 11. Próximos testes (fase 3.1)

1. Repetir `T1`, `T2`, `T3.1`, `T3.3` e `T4` após aplicar uplift.
2. Critérios de aceite esperados para a fase 3.1:
    - `EstimatedCostWithoutAhb >= CurrentCost` em 100% dos recursos.
    - `PositiveDeltaResources > 0` em pelo menos um dos estados (`all`, `disabled` ou `eligible`).
    - `AnnualSavings > 0` para parte do inventário quando houver potencial AHB.
3. Teste de sensibilidade de fatores:
    - validar com duas configurações de uplift (conservadora e agressiva) e comparar impacto nos KPIs.
4. Teste de regressão funcional:
    - verificar se filtros (`subscription`, `resourceFamily`, `ahbState`, `billingPeriod`) continuam estáveis.
