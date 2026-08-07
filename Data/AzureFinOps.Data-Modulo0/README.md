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
│     └─ vw_ChargebackByCostCenter.sql
└─ Migrations/
   ├─ SqlResource.cs              # lê os .sql embarcados
   └─ 20260807000000_InitialCreate.cs
```

## Princípios aplicados

- **Portabilidade**: apenas recursos padrão do SQL Server (roda on-prem, VM ou RDS).
- **Views/procedures versionadas** via `migrationBuilder.Sql` lendo os `.sql`
  embarcados — assim entram nas migrations **e** no script exportado (sem drift).
- **`CREATE OR ALTER`** nos objetos de programmability: reexecução segura e
  atualização em migrations futuras apenas editando o `.sql`.
- **Idempotência** garantida por `RowHash` (índice único filtrado) e por
  `IngestionLog` (blob já processado).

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
- O `MigrationsHistoryTable` está no schema `cost` (`__EFMigrationsHistory`),
  mantendo tudo isolado.
- A migration incluída (`InitialCreate`) tem a parte de tabelas **escrita à mão**
  apenas para leitura/validação; o comportamento é idêntico ao que o EF geraria.
