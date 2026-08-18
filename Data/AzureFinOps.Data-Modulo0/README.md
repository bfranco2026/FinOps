# AzureFinOps.Data — Módulo 0 (Fundação de Dados)

Camada de dados EF Core do projeto **AzureFinOps**. Modela o schema `cost`
(alinhado ao FOCUS), com versionamento híbrido:

- **EF Core migrations** → ambientes **já em uso**.
- **Script SQL exportado** → **novos ambientes**.

## Estrutura

```
AzureFinOps.Data/
├─ AzureFinOps.Data.csproj        # net8.0, EF Core SqlServer, .sql embarcados
├─ AzureFinOpsDbContext.cs        # DbContext (aplica configurations do assembly)
├─ DesignTimeDbContextFactory.cs  # permite rodar `dotnet ef` sem subir a app
├─ Entities/
│  ├─ CostFact.cs                 # tabela fato (tipada)
│  ├─ FocusStaging.cs             # staging (texto, tolerante a locale)
│  └─ IngestionLog.cs             # controle de idempotência
├─ Configurations/                # Fluent API (tipos, índices, nomes de coluna)
│  ├─ CostFactConfiguration.cs
│  ├─ FocusStagingConfiguration.cs
│  └─ IngestionLogConfiguration.cs
├─ Sql/                           # objetos "não-tabela" (versionados)
│  ├─ Programmability/
│  │  ├─ fn_ExtractResourceGroup.sql
│  │  └─ usp_MergeStagingToFact.sql
│  └─ Views/
│     ├─ vw_DailyBySubscription.sql
│     ├─ vw_CostByApplication.sql
│     ├─ vw_ChargebackByCostCenter.sql
│     └─ vw_ResourceCategoryCost.sql
└─ Migrations/
  ├─ SqlResource.cs              # lê os .sql embarcados
  ├─ 20260807194617_InitialCreate.cs
  ├─ 20260812103000_OverwriteMonthToDateSnapshots.cs
  ├─ 20260812111500_FixOverwriteMergeScope.cs
  └─ 20260813160000_AddResourceCategoryCostView.cs
```

## Princípios aplicados

- **Portabilidade**: apenas recursos padrão do SQL Server (roda on-prem, VM ou RDS).
- **Views/procedures versionadas** via `migrationBuilder.Sql` lendo os `.sql`
  embarcados — assim entram nas migrations **e** no script exportado (sem drift).
- **`CREATE OR ALTER`** nos objetos de programmability: reexecução segura e
  atualização em migrations futuras apenas editando o `.sql`.
- **Idempotência** garantida por `RowHash` (índice único filtrado) e por
  `IngestionLog` (blob já processado).
- **Reconciliação MonthToDate correta**: para exports com
  `OverwritePreviousReport`, cada novo run substitui snapshots anteriores do
  mesmo `SubscriptionId + BillingPeriod` (sem quebrar manifest particionado).
- **Classificação reutilizável para dashboards**: a view
  `cost.vw_ResourceCategoryCost` centraliza a taxonomia de categoria,
  subcategoria e natureza de custo para consumo consistente do backend.

## Classificação para o Módulo 4

A view `cost.vw_ResourceCategoryCost` foi criada para evitar duplicação de
regras de negócio entre SQL, API e frontend.

Ela enriquece cada linha da `cost.CostFact` com:

- `CategoryCode` / `CategoryLabel`
- `SubcategoryCode` / `SubcategoryLabel`
- `CostNatureCode` / `CostNatureLabel`

### Categorias principais atualmente mapeadas

- `VirtualMachine`
- `SqlServer`
- `Backup`
- `Storage`
- `Application`
- `Network`
- `Other`

### Exemplos de subcategorias cobertas

- `DeploymentSlot`
- `AppServicePlan`
- `Bastion`
- `FrontDoor`
- `FrontDoorWafPolicy`
- `NetworkWatcher`
- `PrivateEndpoint`
- `PublicIpAddress`
- `PrivateDnsZone`
- `StorageAccount`
- `ManagedDisk`
- `RecoveryServicesVault`

### Natureza de custo atualmente mapeada

- `Compute`
- `License`
- `Storage`
- `Network`
- `Backup`
- `Other`

As regras usam `ResourceType` como critério principal e `ServiceCategory`,
`ServiceName` e `ChargeDescription` como fallback controlado para lidar com
casos ambíguos do Azure Cost Management.

### Resultado de validação (Phase 2)

Distribuição validada para `billingPeriod=202608` (amostra consolidada):

| CategoryCode | PercentOfTotal |
|---|---:|
| Storage | 31.51% |
| Other | 20.33% |
| Backup | 18.82% |
| VirtualMachine | 15.49% |
| Network | 11.20% |
| SqlServer | 1.77% |
| Application | 0.88% |

Referência completa de validação: `Docs/TestPlan_phase2.md`.

## Como usar (ambiente já em uso — EF migrations)

```bash
# 1. Restaurar/compilar
dotnet build

# 2. (Opcional) definir a connection string
export AZUREFINOPS_CONNSTRING="Server=SEU_SQL;Database=FinOps;Trusted_Connection=True;TrustServerCertificate=True;"

# 3. Aplicar as migrations no banco existente
dotnet ef database update
```

> Se preferir gerar a migration do zero (em vez de usar a incluída):
> ```bash
> dotnet ef migrations add InitialCreate
> ```
> O EF gera a parte de tabelas automaticamente. **Depois**, acrescente ao final
> do `Up()` os cinco `migrationBuilder.Sql(SqlResource.Read(...))` (programmability)
> e os `DROP` correspondentes no `Down()`.

## Como usar (novo ambiente — script SQL exportado)

Gere o script idempotente a partir das migrations e use-o para subir bancos novos:

```bash
# Script completo e idempotente (cria tudo do zero, seguro para reexecutar)
dotnet ef migrations script --idempotent --output ./focus_schema_sqlserver.sql
```

> Regra: **o script SQL é sempre gerado das migrations**, nunca editado à mão.
> Isso evita divergência (drift) entre ambientes novos e antigos.

## Observações de manutenção

- Para **alterar uma view/procedure**: edite o `.sql` correspondente e crie uma
  **nova migration** que apenas chame `migrationBuilder.Sql(SqlResource.Read(...))`
  novamente (o `CREATE OR ALTER` cuida da atualização).
- Para **ajustar classificação do Módulo 4**: altere apenas
  `Sql/Views/vw_ResourceCategoryCost.sql` e gere uma nova migration dedicada.
  Evite espalhar essa lógica em múltiplas procedures ou queries C#.
- O `MigrationsHistoryTable` está no schema `cost` (`__EFMigrationsHistory`),
  mantendo tudo isolado.
- A migration incluída (`InitialCreate`) tem a parte de tabelas **escrita à mão**
  apenas para leitura/validação; o comportamento é idêntico ao que o EF geraria.

## Nota importante sobre o merge (MonthToDate)

Os exports FOCUS usados neste projeto são `MonthToDate` e publicam snapshots
substitutivos (`dataOverwriteBehavior=OverwritePreviousReport`).

Por isso, o `cost.usp_MergeStagingToFact` aplica a regra:
1. identificar o escopo `SubscriptionId + BillingPeriod` presente no lote;
2. remover linhas de runs anteriores desse mesmo escopo;
3. preservar linhas do `ManifestRunId` atual (importante para exports com mais de um part);
4. inserir o snapshot corrente (dedupe interno por `RowHash`).

Essa regra evita dupla contagem em reconciliação com o Azure Portal.
