# Modulo 0 - Procedimentos de Banco de Dados em Producao

Este guia cobre somente publicacao e operacao de banco SQL Server para o projeto Azure FinOps.

> **Passo a passo de instalacao e atualizacao (com backup antes da migration):** [deploy/DEPLOY.md](../../deploy/DEPLOY.md) secao 1 e [deploy/UPDATE.md](../../deploy/UPDATE.md) secao 2.

## 1. Objetivo

Garantir deploy seguro e reproduzivel do schema `cost` (tabelas, funcao, procedure, views) em producao.

Esta rodada inclui a view `cost.vw_ResourceCategoryCost`, usada pelo backend para
classificacao de categorias, subcategorias e natureza de custo do Módulo 4.

## 2. Estrategia oficial de deploy

Use uma unica estrategia por ambiente:

1. Estrategia A: EF Core (`dotnet ef database update`), ou
2. Estrategia B: script idempotente (`schema.sql`).

Nao misturar as duas no mesmo ciclo de deploy.

## 3. Gerar artefato schema.sql (release)

No modulo 0:

```powershell
cd D:\GitRepo\FinOps\Data\AzureFinOps.Data-Modulo0
dotnet build
dotnet ef migrations script --idempotent --output ./schema.sql --project . --startup-project .
```

## 4. Banco novo (producao inicial)

1. Criar banco vazio no SQL Server.
2. Executar `schema.sql` via SSMS/Azure Data Studio.
3. Validar historico de migrations:

```sql
SELECT MigrationId
FROM cost.__EFMigrationsHistory
ORDER BY MigrationId;
```

## 5. Banco existente (atualizacao)

Opcao recomendada por change window controlada:

1. Gerar `schema.sql` idempotente.
2. Revisar diff de objetos criticos:
   - `cost.usp_MergeStagingToFact`
   - views `cost.vw_*`
   - classificacao da view `cost.vw_ResourceCategoryCost`
3. Executar em janela de manutencao.

Alternativa CI/CD EF:

```powershell
cd D:\GitRepo\FinOps\Data\AzureFinOps.Data-Modulo0
dotnet ef database update
```

## 6. Validacoes obrigatorias pos-deploy

### 6.1 Objetos esperados

```sql
SELECT s.name AS SchemaName, o.name AS ObjectName, o.type_desc
FROM sys.objects o
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = 'cost'
ORDER BY o.type_desc, o.name;
```

### 6.2 Procedure de merge atualizada (dedupe RowHash)

```sql
SELECT OBJECT_DEFINITION(OBJECT_ID('cost.usp_MergeStagingToFact')) AS ProcedureDefinition;
```

Conferir presenca de:
1. `src_raw`
2. `ROW_NUMBER() OVER (PARTITION BY r.RowHash ... )`
3. `@CurrentManifestRunId`
4. `INTO #src`

### 6.3 View de classificacao para dashboard por categoria

```sql
SELECT TOP 50
   CategoryCode,
   CategoryLabel,
   SubcategoryCode,
   SubcategoryLabel,
   CostNatureCode,
   CostNatureLabel,
   ResourceType,
   ServiceCategory,
   ServiceName,
   ChargeDescription,
   BilledCost
FROM cost.vw_ResourceCategoryCost
ORDER BY CostFactId DESC;
```

Validar especialmente:
1. `microsoft.web/sites/slots` classificado como `Application`.
2. `microsoft.network/bastionhosts` classificado como `Network` / `Bastion`.
3. `microsoft.network/frontdoors` classificado como `Network` / `FrontDoor`.
4. `microsoft.network/privateendpoints` classificado como `Network` / `PrivateEndpoint`.
5. `microsoft.network/publicipaddresses` classificado como `Network` / `PublicIpAddress`.
6. `microsoft.network/privatednszones` classificado como `Network` / `PrivateDnsZone`.
7. itens de backup e storage com `CostNatureCode` coerente.

### 6.4 Regra MonthToDate overwrite ativa

Para export FOCUS com `OverwritePreviousReport`, a procedure deve sobrescrever
somente o mesmo escopo logico (`SubscriptionId + BillingPeriod`) e manter
parts do mesmo `ManifestRunId`.

Validacao sugerida (ambiente de homologacao):
1. reprocessar um run mais novo do mesmo mes;
2. confirmar que nao ha dupla contagem por snapshots antigos na `cost.CostFact`.

### 6.5 Integridade basica de constraints/index

```sql
SELECT name, is_unique, type_desc
FROM sys.indexes
WHERE object_id = OBJECT_ID('cost.CostFact')
ORDER BY name;
```

Esperado incluir `UX_CostFact_RowHash` como unico.

## 10. Migrations relevantes da rodada atual

1. `20260812103000_OverwriteMonthToDateSnapshots`
2. `20260812111500_FixOverwriteMergeScope`
3. `20260813160000_AddResourceCategoryCostView`

Ambas reaplicam `cost.usp_MergeStagingToFact` com a logica de sobrescrita por
snapshot mensal e correcoes de escopo para SQL Server.

A migration `20260813160000_AddResourceCategoryCostView` adiciona a camada de
classificacao reutilizavel para consultas category-first no backend.

## 7. Checklist operacional de seguranca

1. Connection string fora do codigo-fonte.
2. Conta de aplicacao com menor privilegio necessario.
3. Sem uso de conta `sa` pela aplicacao.
4. Backup recente antes de alteracoes estruturais.
5. Auditoria de execucao de script (quem, quando, versao).

## 8. Rollback (procedimento minimo)

1. Em falha de deploy, interromper ingestoes.
2. Restaurar backup do banco (se necessario).
3. Reaplicar ultima versao valida do `schema.sql`.
4. Validar `cost.__EFMigrationsHistory` e objetos `cost.*`.

## 9. Comandos de suporte

```powershell
# Build rapido do modulo de dados
cd D:\GitRepo\FinOps\Data\AzureFinOps.Data-Modulo0
dotnet build

# Script idempotente para auditoria/publicacao
dotnet ef migrations script --idempotent --output ./schema.sql --project . --startup-project .
```
