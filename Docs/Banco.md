# Banco de dados

Banco `FinOps` no SQL Server, schema `cost`. O modelo é EF Core (.NET 8) em `Data/AzureFinOps.Data-Modulo0`; views e
procedures ficam em arquivos `.sql` embarcados e entram no banco pelas migrations. Instalação e atualização em
produção: [deploy/UPDATE.md](../deploy/UPDATE.md), seção 3.

## Objetos

| Objeto | Escrito por | Conteúdo |
|---|---|---|
| `Focus_Staging` | Coletor | Carga bruta de um blob do export, tudo como texto |
| `CostFact` | `usp_MergeStagingToFact` | Fato tipada (`decimal(38,10)`): uma linha por cobrança, com `BilledCost`, `EffectiveCost`, tags extraídas (`Tag_Application`, `Tag_CostCenter`...), colunas de reserva e o blob de origem (`SourceBlobPath`) |
| `IngestionLog` | Coletor | Um registro por blob: `STARTED`, `DONE` ou `ERROR`. Um blob `DONE` não é carregado de novo |
| `AzureInventory` | Coletor | Inventário de VMs e SQL (Resource Graph), usado pelo Advisor |
| `AzureRetailPrice` | Coletor | Preços de varejo de VM (AHB) |
| `AzureCommitment` | Coletor | Reservas e Savings Plans: termo, expiração, utilização 1/7/30 dias |
| `VmInventorySnapshot`, `VmResourceRelation`, `VmBackupItem` | Coletor | Snapshot diário de VMs, discos, IPs e itens de backup. **Só existem no banco**: não há como recarregar |
| `VmCostPeriodSummary`, `VmCostPeriodVm`, `VmCostAllocation`, `VmCostUnallocated` | Coletor | Resultado mensal do Custo por VM |
| `usp_MergeStagingToFact` | — | Staging → fato (ver abaixo) |
| `fn_ExtractResourceGroup` | — | Resource Group a partir do `ResourceId` |
| `vw_ResourceCategoryCost` | — | Cada linha da fato com categoria, subcategoria e natureza de custo (dashboard Category) |
| `vw_DailyBySubscription`, `vw_CostByApplication`, `vw_ChargebackByCostCenter` | — | Agregações para a API |
| `vw_CommitmentCoverage`, `vw_CommitmentUtilization`, `vw_UncoveredComputeResources` | — | Dashboard Reservations |
| `vw_VmCostPerVm` | — | Dashboard VM Cost |

Histórico das migrations: `cost.__EFMigrationsHistory`.

## Carga: regra MonthToDate

Os exports são `MonthToDate` com `OverwritePreviousReport`: cada run do mês substitui o anterior. Por isso a
`usp_MergeStagingToFact`:

1. converte o staging com `TRY_CONVERT` (tolerante a locale) e calcula o `RowHash` (SHA-256) de cada linha;
2. remove da fato as linhas de runs **anteriores** do mesmo `SubscriptionId + BillingPeriod`, preservando as do run
   atual (um run pode ter vários parts);
3. insere as linhas novas, sem repetir `RowHash` (índice único `UX_CostFact_RowHash`).

Resultado: um único snapshot por subscription e mês, sem dupla contagem.

Consequência: reprocessar o **mesmo** run não altera linhas já carregadas. Para regravar um mês (por exemplo, para
preencher colunas novas), apague antes as linhas dos blobs: ver [Coletor.md](Coletor.md), "Recarregar um mês".

## Classificação por categoria

A `vw_ResourceCategoryCost` concentra a taxonomia, para que a API e o frontend não repitam regras. Ela usa o
`ResourceType` e, nos casos ambíguos, `ServiceCategory`, `ServiceName` e `ChargeDescription`.

| Campo | Valores |
|---|---|
| `CategoryCode` | `VirtualMachine`, `SqlServer`, `Backup`, `Storage`, `Application`, `Network`, `Reservation`, `Other` |
| `SubcategoryCode` | Ex.: `ManagedDisk`, `StorageAccount`, `RecoveryServicesVault`, `Bastion`, `FrontDoor`, `PrivateEndpoint`, `PublicIpAddress`, `AppServicePlan`, `DeploymentSlot` |
| `CostNatureCode` | `Compute`, `License`, `Storage`, `Network`, `Backup`, `Other` |

Para mudar a classificação, edite só `Sql/Views/vw_ResourceCategoryCost.sql` e crie uma migration (abaixo).

## Migrations

```powershell
cd Data\AzureFinOps.Data-Modulo0
$env:AZUREFINOPS_CONNSTRING = 'Server=<sql>;Database=FinOps;Integrated Security=True;TrustServerCertificate=True;'
dotnet ef migrations list
dotnet ef migrations add <Nome>
dotnet ef database update
dotnet ef migrations script --idempotent --output C:\Deploy\FinOps\schema.sql     # banco novo
```

- **Tabela ou coluna:** altere a entidade (`Entities/`) e a configuração (`Configurations/`) e gere a migration.
- **View ou procedure:** edite o `.sql` em `Sql/` (todos usam `CREATE OR ALTER`) e crie uma migration que chame
  `migrationBuilder.Sql(SqlResource.Read("..."))`. Para o `Down()`, guarde a versão anterior em `Sql/.../History/`.
- Prefira migrations **só aditivas** (colunas anuláveis, tabelas novas): o banco pode ser atualizado antes da aplicação
  e não precisa de rollback.
- Objeto novo que o coletor escreve ou executa precisa de GRANT para a gMSA
  ([deploy/DEPLOY.md §2.2](../deploy/DEPLOY.md#22-acesso-da-gmsa)).

> **Problema conhecido:** `20260902000000_RefreshResourceCategoryReservationAndVmRules.cs` não tem o atributo
> `[Migration]` e o EF não a aplica. Ela só recriava a `vw_ResourceCategoryCost`.

## Consultas úteis

```sql
-- Última carga
SELECT TOP 20 BlobPath, Status, RowsLoaded, FinishedAtUtc, ErrorMessage FROM cost.IngestionLog ORDER BY IngestionId DESC;

-- Total por mês (compare com o Actual cost do portal)
SELECT BillingPeriod, COUNT(*) AS Linhas, SUM(BilledCost) AS Billed FROM cost.CostFact GROUP BY BillingPeriod ORDER BY 1 DESC;

-- Blobs por subscription e mês: 1 por export (2 no swmintl, que tem 2 parts). Mais que isso = dupla contagem
SELECT BillingPeriod, SubscriptionName, COUNT(DISTINCT SourceBlobPath) AS Blobs
FROM cost.CostFact GROUP BY BillingPeriod, SubscriptionName ORDER BY BillingPeriod DESC, SubscriptionName;

-- Custo por categoria no mês
SELECT CategoryCode, SUM(BilledCost) AS Billed FROM cost.vw_ResourceCategoryCost
WHERE BillingPeriod = '202611' GROUP BY CategoryCode ORDER BY Billed DESC;
```
