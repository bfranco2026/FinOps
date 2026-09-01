IF OBJECT_ID(N'[cost].[__EFMigrationsHistory]') IS NULL
BEGIN
    IF SCHEMA_ID(N'cost') IS NULL EXEC(N'CREATE SCHEMA [cost];');
    CREATE TABLE [cost].[__EFMigrationsHistory] (
        [MigrationId] nvarchar(150) NOT NULL,
        [ProductVersion] nvarchar(32) NOT NULL,
        CONSTRAINT [PK___EFMigrationsHistory] PRIMARY KEY ([MigrationId])
    );
END;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260807194617_InitialCreate'
)
BEGIN
    IF SCHEMA_ID(N'cost') IS NULL EXEC(N'CREATE SCHEMA [cost];');
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260807194617_InitialCreate'
)
BEGIN
    CREATE TABLE [cost].[CostFact] (
        [CostFactId] bigint NOT NULL IDENTITY,
        [ChargePeriodStart] date NOT NULL,
        [ChargePeriodEnd] date NULL,
        [BillingPeriod] char(6) NULL,
        [ProviderName] nvarchar(128) NULL,
        [SubscriptionId] nvarchar(256) NULL,
        [SubscriptionName] nvarchar(256) NULL,
        [ResourceGroup] nvarchar(256) NULL,
        [ResourceId] nvarchar(1024) NULL,
        [ResourceName] nvarchar(512) NULL,
        [ResourceType] nvarchar(256) NULL,
        [ServiceCategory] nvarchar(128) NULL,
        [ServiceName] nvarchar(256) NULL,
        [ChargeCategory] nvarchar(64) NULL,
        [ChargeDescription] nvarchar(1024) NULL,
        [RegionId] nvarchar(128) NULL,
        [RegionName] nvarchar(128) NULL,
        [BilledCost] decimal(38,10) NULL,
        [EffectiveCost] decimal(38,10) NULL,
        [ListCost] decimal(38,10) NULL,
        [ContractedCost] decimal(38,10) NULL,
        [BillingCurrency] nvarchar(16) NULL,
        [PricingQuantity] decimal(38,10) NULL,
        [PricingUnit] nvarchar(128) NULL,
        [CommitmentDiscountId] nvarchar(512) NULL,
        [CommitmentDiscountType] nvarchar(128) NULL,
        [CommitmentDiscountCategory] nvarchar(128) NULL,
        [Tag_Environment] nvarchar(128) NULL,
        [Tag_Application] nvarchar(128) NULL,
        [Tag_CostCenter] nvarchar(128) NULL,
        [Tag_Owner] nvarchar(128) NULL,
        [TagsJson] nvarchar(max) NULL,
        [SourceBlobPath] nvarchar(1024) NULL,
        [RowHash] varbinary(32) NULL,
        [LoadedAtUtc] datetime2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_CostFact] PRIMARY KEY NONCLUSTERED ([CostFactId])
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260807194617_InitialCreate'
)
BEGIN
    CREATE TABLE [cost].[Focus_Staging] (
        [StagingId] bigint NOT NULL IDENTITY,
        [BilledCost] nvarchar(64) NULL,
        [EffectiveCost] nvarchar(64) NULL,
        [ListCost] nvarchar(64) NULL,
        [ContractedCost] nvarchar(64) NULL,
        [BillingAccountId] nvarchar(256) NULL,
        [BillingAccountName] nvarchar(256) NULL,
        [BillingCurrency] nvarchar(16) NULL,
        [BillingPeriodStart] nvarchar(64) NULL,
        [BillingPeriodEnd] nvarchar(64) NULL,
        [ChargePeriodStart] nvarchar(64) NULL,
        [ChargePeriodEnd] nvarchar(64) NULL,
        [ChargeCategory] nvarchar(64) NULL,
        [ChargeClass] nvarchar(64) NULL,
        [ChargeDescription] nvarchar(1024) NULL,
        [ChargeFrequency] nvarchar(64) NULL,
        [SubAccountId] nvarchar(256) NULL,
        [SubAccountName] nvarchar(256) NULL,
        [ServiceCategory] nvarchar(128) NULL,
        [ServiceName] nvarchar(256) NULL,
        [ResourceId] nvarchar(1024) NULL,
        [ResourceName] nvarchar(512) NULL,
        [ResourceType] nvarchar(256) NULL,
        [RegionId] nvarchar(128) NULL,
        [RegionName] nvarchar(128) NULL,
        [AvailabilityZone] nvarchar(128) NULL,
        [ConsumedQuantity] nvarchar(64) NULL,
        [ConsumedUnit] nvarchar(128) NULL,
        [PricingQuantity] nvarchar(64) NULL,
        [PricingUnit] nvarchar(128) NULL,
        [ListUnitPrice] nvarchar(64) NULL,
        [ContractedUnitPrice] nvarchar(64) NULL,
        [CommitmentDiscountId] nvarchar(512) NULL,
        [CommitmentDiscountName] nvarchar(256) NULL,
        [CommitmentDiscountType] nvarchar(128) NULL,
        [CommitmentDiscountCategory] nvarchar(128) NULL,
        [ProviderName] nvarchar(128) NULL,
        [PublisherName] nvarchar(256) NULL,
        [InvoiceIssuerName] nvarchar(256) NULL,
        [Tags] nvarchar(max) NULL,
        [SourceBlobPath] nvarchar(1024) NULL,
        [LoadedAtUtc] datetime2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_Focus_Staging] PRIMARY KEY ([StagingId])
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260807194617_InitialCreate'
)
BEGIN
    CREATE TABLE [cost].[IngestionLog] (
        [IngestionId] bigint NOT NULL IDENTITY,
        [BlobPath] nvarchar(1024) NOT NULL,
        [ManifestRunId] nvarchar(200) NULL,
        [BillingPeriod] char(6) NULL,
        [RowsLoaded] bigint NULL,
        [FileHash] varbinary(32) NULL,
        [Status] varchar(20) NOT NULL DEFAULT 'STARTED',
        [ErrorMessage] nvarchar(max) NULL,
        [StartedAtUtc] datetime2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
        [FinishedAtUtc] datetime2(3) NULL,
        CONSTRAINT [PK_IngestionLog] PRIMARY KEY ([IngestionId])
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260807194617_InitialCreate'
)
BEGIN
    CREATE CLUSTERED INDEX [CIX_CostFact_Period] ON [cost].[CostFact] ([ChargePeriodStart]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260807194617_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_CostFact_ResourceGroup] ON [cost].[CostFact] ([ResourceGroup], [ChargePeriodStart]) INCLUDE ([BilledCost], [EffectiveCost]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260807194617_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_CostFact_Service] ON [cost].[CostFact] ([ServiceCategory], [ServiceName], [ChargePeriodStart]) INCLUDE ([BilledCost]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260807194617_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_CostFact_Subscription] ON [cost].[CostFact] ([SubscriptionId], [ChargePeriodStart]) INCLUDE ([BilledCost], [EffectiveCost]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260807194617_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_CostFact_TagApp] ON [cost].[CostFact] ([Tag_Application], [ChargePeriodStart]) INCLUDE ([BilledCost], [EffectiveCost]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260807194617_InitialCreate'
)
BEGIN
    EXEC(N'CREATE UNIQUE INDEX [UX_CostFact_RowHash] ON [cost].[CostFact] ([RowHash]) WHERE [RowHash] IS NOT NULL');
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260807194617_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Focus_Staging_Blob] ON [cost].[Focus_Staging] ([SourceBlobPath]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260807194617_InitialCreate'
)
BEGIN
    CREATE UNIQUE INDEX [UX_IngestionLog_Blob] ON [cost].[IngestionLog] ([BlobPath]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260807194617_InitialCreate'
)
BEGIN
    -- Funcao: cost.fn_ExtractResourceGroup
    -- Extrai o Resource Group de um ResourceId (ARM path):
    --   /subscriptions/{sub}/resourceGroups/{RG}/providers/...
    -- NOTA: CREATE/ALTER FUNCTION deve ser a primeira instrucao de um batch T-SQL.
    -- Como este script e embarcado via migrationBuilder.Sql() e o EF Core envolve
    -- cada operacao num bloco IF/BEGIN...END ao gerar o script idempotente
    -- (dotnet ef migrations script --idempotent), a instrucao CREATE OR ALTER e
    -- executada dentro de SQL dinamico (EXEC) para nao violar essa regra.
    EXEC(N'
    CREATE OR ALTER FUNCTION cost.fn_ExtractResourceGroup(@ResourceId NVARCHAR(1024))
    RETURNS NVARCHAR(256)
    AS
    BEGIN
        DECLARE @rg NVARCHAR(256) = NULL;
        DECLARE @marker NVARCHAR(20) = N''/resourceGroups/'';
        DECLARE @pos INT = CHARINDEX(@marker, @ResourceId COLLATE Latin1_General_CI_AS);
        IF @pos > 0
        BEGIN
            DECLARE @rest NVARCHAR(1024) = SUBSTRING(@ResourceId, @pos + LEN(@marker), 1024);
            DECLARE @slash INT = CHARINDEX(''/'', @rest);
            SET @rg = CASE WHEN @slash > 0 THEN LEFT(@rest, @slash - 1) ELSE @rest END;
        END
        RETURN @rg;
    END
    ');

END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260807194617_InitialCreate'
)
BEGIN
    -- Procedure: cost.usp_MergeStagingToFact
    -- MERGE idempotente do staging (texto) para a fato (tipada).
    -- - Converte tipos com TRY_CONVERT (tolerante a locale/decimal).
    -- - Extrai ResourceGroup e tags.
    -- - Dedupe via RowHash (SHA-256), garantindo idempotencia.
    -- NOTA: CREATE/ALTER PROCEDURE deve ser a primeira instrucao de um batch T-SQL.
    -- Como este script e embarcado via migrationBuilder.Sql() e o EF Core envolve
    -- cada operacao num bloco IF/BEGIN...END ao gerar o script idempotente
    -- (dotnet ef migrations script --idempotent), a instrucao CREATE OR ALTER e
    -- executada dentro de SQL dinamico (EXEC) para nao violar essa regra.
    EXEC(N'
    CREATE OR ALTER PROCEDURE cost.usp_MergeStagingToFact
        @SourceBlobPath NVARCHAR(1024) = NULL
    AS
    BEGIN
        SET NOCOUNT ON;

        DECLARE @CurrentManifestRunId NVARCHAR(200);

        IF @SourceBlobPath IS NOT NULL
        BEGIN
            SELECT @CurrentManifestRunId = il.ManifestRunId
            FROM cost.IngestionLog il
            WHERE il.BlobPath = @SourceBlobPath;
        END;

        ;WITH src_raw AS
        (
            SELECT
                TRY_CONVERT(DATE, LEFT(s.ChargePeriodStart, 10))          AS ChargePeriodStart,
                TRY_CONVERT(DATE, LEFT(s.ChargePeriodEnd, 10))            AS ChargePeriodEnd,
                CONVERT(CHAR(6), TRY_CONVERT(DATE, LEFT(s.BillingPeriodStart,10)), 112) AS BillingPeriod,

                s.ProviderName                                            AS ProviderName,
                s.SubAccountId                                            AS SubscriptionId,
                s.SubAccountName                                          AS SubscriptionName,
                cost.fn_ExtractResourceGroup(s.ResourceId)               AS ResourceGroup,
                s.ResourceId, s.ResourceName, s.ResourceType,

                s.ServiceCategory, s.ServiceName,
                s.ChargeCategory, s.ChargeDescription,
                s.RegionId, s.RegionName,

                TRY_CONVERT(DECIMAL(38,10), s.BilledCost)                AS BilledCost,
                TRY_CONVERT(DECIMAL(38,10), s.EffectiveCost)             AS EffectiveCost,
                TRY_CONVERT(DECIMAL(38,10), s.ListCost)                  AS ListCost,
                TRY_CONVERT(DECIMAL(38,10), s.ContractedCost)            AS ContractedCost,
                s.BillingCurrency,

                TRY_CONVERT(DECIMAL(38,10), s.PricingQuantity)           AS PricingQuantity,
                s.PricingUnit,

                s.CommitmentDiscountId, s.CommitmentDiscountName,
                s.CommitmentDiscountType, s.CommitmentDiscountCategory,
                s.CommitmentDiscountStatus,
                TRY_CONVERT(DECIMAL(38,10), s.CommitmentDiscountQuantity)  AS CommitmentDiscountQuantity,
                s.CommitmentDiscountUnit,

                s.SkuId, s.SkuPriceId, s.PricingCategory,

                JSON_VALUE(s.Tags, ''$.Environment'')                     AS Tag_Environment,
                JSON_VALUE(s.Tags, ''$.Application'')                     AS Tag_Application,
                JSON_VALUE(s.Tags, ''$.CostCenter'')                      AS Tag_CostCenter,
                JSON_VALUE(s.Tags, ''$.Owner'')                           AS Tag_Owner,
                s.Tags                                                   AS TagsJson,

                s.SourceBlobPath,
                HASHBYTES(''SHA2_256'',
                    CONCAT(
                        ISNULL(s.ChargePeriodStart,''''), ''|'',
                        ISNULL(s.ResourceId,''''), ''|'',
                        ISNULL(s.ChargeDescription,''''), ''|'',
                        ISNULL(s.ServiceName,''''), ''|'',
                        ISNULL(s.BilledCost,''''), ''|'',
                        ISNULL(s.EffectiveCost,''''), ''|'',
                        ISNULL(s.PricingQuantity,'''')
                    )
                )                                                        AS RowHash
            FROM cost.Focus_Staging s
            WHERE (@SourceBlobPath IS NULL OR s.SourceBlobPath = @SourceBlobPath)
        ),
        src_dedup AS
        (
            -- Evita duplicidade dentro do mesmo lote de staging: mesmo RowHash pode
            -- aparecer mais de uma vez no export e causar violacao de UX_CostFact_RowHash.
            SELECT *
            FROM
            (
                SELECT
                    r.*,
                    ROW_NUMBER() OVER (PARTITION BY r.RowHash ORDER BY (SELECT 1)) AS rn
                FROM src_raw r
            ) d
            WHERE d.rn = 1
        )
        SELECT
            ChargePeriodStart,
            ChargePeriodEnd,
            BillingPeriod,
            ProviderName,
            SubscriptionId,
            SubscriptionName,
            ResourceGroup,
            ResourceId,
            ResourceName,
            ResourceType,
            ServiceCategory,
            ServiceName,
            ChargeCategory,
            ChargeDescription,
            RegionId,
            RegionName,
            BilledCost,
            EffectiveCost,
            ListCost,
            ContractedCost,
            BillingCurrency,
            PricingQuantity,
            PricingUnit,
            CommitmentDiscountId,
            CommitmentDiscountName,
            CommitmentDiscountType,
            CommitmentDiscountCategory,
            CommitmentDiscountStatus,
            CommitmentDiscountQuantity,
            CommitmentDiscountUnit,
            SkuId,
            SkuPriceId,
            PricingCategory,
            Tag_Environment,
            Tag_Application,
            Tag_CostCenter,
            Tag_Owner,
            TagsJson,
            SourceBlobPath,
            RowHash
        INTO #src
        FROM src_dedup;

        -- Azure FOCUS MonthToDate exports with OverwritePreviousReport replace the
        -- previous snapshot for the same subscription and billing period. Keep rows
        -- from the current manifest run (multi-part manifests share ManifestRunId)
        -- and remove only older runs for the same logical period.
        DELETE tgt
        FROM cost.CostFact tgt
        INNER JOIN (
            SELECT DISTINCT
                s.SubscriptionId,
                s.BillingPeriod
            FROM #src s
            WHERE s.SubscriptionId IS NOT NULL
              AND s.BillingPeriod IS NOT NULL
        ) scope
            ON scope.SubscriptionId = tgt.SubscriptionId
           AND scope.BillingPeriod = tgt.BillingPeriod
        LEFT JOIN cost.IngestionLog existing_run
            ON existing_run.BlobPath = tgt.SourceBlobPath
        WHERE @SourceBlobPath IS NOT NULL
          AND (
                @CurrentManifestRunId IS NULL
                OR ISNULL(existing_run.ManifestRunId, '''') <> @CurrentManifestRunId
          );

        MERGE cost.CostFact AS tgt
        USING #src AS src ON tgt.RowHash = src.RowHash
        WHEN NOT MATCHED BY TARGET THEN
            INSERT (ChargePeriodStart, ChargePeriodEnd, BillingPeriod,
                    ProviderName,
                    SubscriptionId, SubscriptionName, ResourceGroup,
                    ResourceId, ResourceName, ResourceType,
                    ServiceCategory, ServiceName, ChargeCategory, ChargeDescription,
                    RegionId, RegionName,
                    BilledCost, EffectiveCost, ListCost, ContractedCost, BillingCurrency,
                    PricingQuantity, PricingUnit,
                    CommitmentDiscountId, CommitmentDiscountName,
                    CommitmentDiscountType, CommitmentDiscountCategory,
                    CommitmentDiscountStatus, CommitmentDiscountQuantity, CommitmentDiscountUnit,
                    SkuId, SkuPriceId, PricingCategory,
                    Tag_Environment, Tag_Application, Tag_CostCenter, Tag_Owner, TagsJson,
                    SourceBlobPath, RowHash)
            VALUES (src.ChargePeriodStart, src.ChargePeriodEnd, src.BillingPeriod,
                    src.ProviderName,
                    src.SubscriptionId, src.SubscriptionName, src.ResourceGroup,
                    src.ResourceId, src.ResourceName, src.ResourceType,
                    src.ServiceCategory, src.ServiceName, src.ChargeCategory, src.ChargeDescription,
                    src.RegionId, src.RegionName,
                    src.BilledCost, src.EffectiveCost, src.ListCost, src.ContractedCost, src.BillingCurrency,
                    src.PricingQuantity, src.PricingUnit,
                    src.CommitmentDiscountId, src.CommitmentDiscountName,
                    src.CommitmentDiscountType, src.CommitmentDiscountCategory,
                    src.CommitmentDiscountStatus, src.CommitmentDiscountQuantity, src.CommitmentDiscountUnit,
                    src.SkuId, src.SkuPriceId, src.PricingCategory,
                    src.Tag_Environment, src.Tag_Application, src.Tag_CostCenter, src.Tag_Owner, src.TagsJson,
                    src.SourceBlobPath, src.RowHash);

        IF @SourceBlobPath IS NOT NULL
            DELETE FROM cost.Focus_Staging WHERE SourceBlobPath = @SourceBlobPath;

        DROP TABLE #src;
    END
    ');

END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260807194617_InitialCreate'
)
BEGIN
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

END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260807194617_InitialCreate'
)
BEGIN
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

END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260807194617_InitialCreate'
)
BEGIN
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

END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260807194617_InitialCreate'
)
BEGIN
    INSERT INTO [cost].[__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20260807194617_InitialCreate', N'8.0.30');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260812103000_OverwriteMonthToDateSnapshots'
)
BEGIN
    -- Procedure: cost.usp_MergeStagingToFact
    -- MERGE idempotente do staging (texto) para a fato (tipada).
    -- - Converte tipos com TRY_CONVERT (tolerante a locale/decimal).
    -- - Extrai ResourceGroup e tags.
    -- - Dedupe via RowHash (SHA-256), garantindo idempotencia.
    -- NOTA: CREATE/ALTER PROCEDURE deve ser a primeira instrucao de um batch T-SQL.
    -- Como este script e embarcado via migrationBuilder.Sql() e o EF Core envolve
    -- cada operacao num bloco IF/BEGIN...END ao gerar o script idempotente
    -- (dotnet ef migrations script --idempotent), a instrucao CREATE OR ALTER e
    -- executada dentro de SQL dinamico (EXEC) para nao violar essa regra.
    EXEC(N'
    CREATE OR ALTER PROCEDURE cost.usp_MergeStagingToFact
        @SourceBlobPath NVARCHAR(1024) = NULL
    AS
    BEGIN
        SET NOCOUNT ON;

        DECLARE @CurrentManifestRunId NVARCHAR(200);

        IF @SourceBlobPath IS NOT NULL
        BEGIN
            SELECT @CurrentManifestRunId = il.ManifestRunId
            FROM cost.IngestionLog il
            WHERE il.BlobPath = @SourceBlobPath;
        END;

        ;WITH src_raw AS
        (
            SELECT
                TRY_CONVERT(DATE, LEFT(s.ChargePeriodStart, 10))          AS ChargePeriodStart,
                TRY_CONVERT(DATE, LEFT(s.ChargePeriodEnd, 10))            AS ChargePeriodEnd,
                CONVERT(CHAR(6), TRY_CONVERT(DATE, LEFT(s.BillingPeriodStart,10)), 112) AS BillingPeriod,

                s.ProviderName                                            AS ProviderName,
                s.SubAccountId                                            AS SubscriptionId,
                s.SubAccountName                                          AS SubscriptionName,
                cost.fn_ExtractResourceGroup(s.ResourceId)               AS ResourceGroup,
                s.ResourceId, s.ResourceName, s.ResourceType,

                s.ServiceCategory, s.ServiceName,
                s.ChargeCategory, s.ChargeDescription,
                s.RegionId, s.RegionName,

                TRY_CONVERT(DECIMAL(38,10), s.BilledCost)                AS BilledCost,
                TRY_CONVERT(DECIMAL(38,10), s.EffectiveCost)             AS EffectiveCost,
                TRY_CONVERT(DECIMAL(38,10), s.ListCost)                  AS ListCost,
                TRY_CONVERT(DECIMAL(38,10), s.ContractedCost)            AS ContractedCost,
                s.BillingCurrency,

                TRY_CONVERT(DECIMAL(38,10), s.PricingQuantity)           AS PricingQuantity,
                s.PricingUnit,

                s.CommitmentDiscountId, s.CommitmentDiscountName,
                s.CommitmentDiscountType, s.CommitmentDiscountCategory,
                s.CommitmentDiscountStatus,
                TRY_CONVERT(DECIMAL(38,10), s.CommitmentDiscountQuantity)  AS CommitmentDiscountQuantity,
                s.CommitmentDiscountUnit,

                s.SkuId, s.SkuPriceId, s.PricingCategory,

                JSON_VALUE(s.Tags, ''$.Environment'')                     AS Tag_Environment,
                JSON_VALUE(s.Tags, ''$.Application'')                     AS Tag_Application,
                JSON_VALUE(s.Tags, ''$.CostCenter'')                      AS Tag_CostCenter,
                JSON_VALUE(s.Tags, ''$.Owner'')                           AS Tag_Owner,
                s.Tags                                                   AS TagsJson,

                s.SourceBlobPath,
                HASHBYTES(''SHA2_256'',
                    CONCAT(
                        ISNULL(s.ChargePeriodStart,''''), ''|'',
                        ISNULL(s.ResourceId,''''), ''|'',
                        ISNULL(s.ChargeDescription,''''), ''|'',
                        ISNULL(s.ServiceName,''''), ''|'',
                        ISNULL(s.BilledCost,''''), ''|'',
                        ISNULL(s.EffectiveCost,''''), ''|'',
                        ISNULL(s.PricingQuantity,'''')
                    )
                )                                                        AS RowHash
            FROM cost.Focus_Staging s
            WHERE (@SourceBlobPath IS NULL OR s.SourceBlobPath = @SourceBlobPath)
        ),
        src_dedup AS
        (
            -- Evita duplicidade dentro do mesmo lote de staging: mesmo RowHash pode
            -- aparecer mais de uma vez no export e causar violacao de UX_CostFact_RowHash.
            SELECT *
            FROM
            (
                SELECT
                    r.*,
                    ROW_NUMBER() OVER (PARTITION BY r.RowHash ORDER BY (SELECT 1)) AS rn
                FROM src_raw r
            ) d
            WHERE d.rn = 1
        )
        SELECT
            ChargePeriodStart,
            ChargePeriodEnd,
            BillingPeriod,
            ProviderName,
            SubscriptionId,
            SubscriptionName,
            ResourceGroup,
            ResourceId,
            ResourceName,
            ResourceType,
            ServiceCategory,
            ServiceName,
            ChargeCategory,
            ChargeDescription,
            RegionId,
            RegionName,
            BilledCost,
            EffectiveCost,
            ListCost,
            ContractedCost,
            BillingCurrency,
            PricingQuantity,
            PricingUnit,
            CommitmentDiscountId,
            CommitmentDiscountName,
            CommitmentDiscountType,
            CommitmentDiscountCategory,
            CommitmentDiscountStatus,
            CommitmentDiscountQuantity,
            CommitmentDiscountUnit,
            SkuId,
            SkuPriceId,
            PricingCategory,
            Tag_Environment,
            Tag_Application,
            Tag_CostCenter,
            Tag_Owner,
            TagsJson,
            SourceBlobPath,
            RowHash
        INTO #src
        FROM src_dedup;

        -- Azure FOCUS MonthToDate exports with OverwritePreviousReport replace the
        -- previous snapshot for the same subscription and billing period. Keep rows
        -- from the current manifest run (multi-part manifests share ManifestRunId)
        -- and remove only older runs for the same logical period.
        DELETE tgt
        FROM cost.CostFact tgt
        INNER JOIN (
            SELECT DISTINCT
                s.SubscriptionId,
                s.BillingPeriod
            FROM #src s
            WHERE s.SubscriptionId IS NOT NULL
              AND s.BillingPeriod IS NOT NULL
        ) scope
            ON scope.SubscriptionId = tgt.SubscriptionId
           AND scope.BillingPeriod = tgt.BillingPeriod
        LEFT JOIN cost.IngestionLog existing_run
            ON existing_run.BlobPath = tgt.SourceBlobPath
        WHERE @SourceBlobPath IS NOT NULL
          AND (
                @CurrentManifestRunId IS NULL
                OR ISNULL(existing_run.ManifestRunId, '''') <> @CurrentManifestRunId
          );

        MERGE cost.CostFact AS tgt
        USING #src AS src ON tgt.RowHash = src.RowHash
        WHEN NOT MATCHED BY TARGET THEN
            INSERT (ChargePeriodStart, ChargePeriodEnd, BillingPeriod,
                    ProviderName,
                    SubscriptionId, SubscriptionName, ResourceGroup,
                    ResourceId, ResourceName, ResourceType,
                    ServiceCategory, ServiceName, ChargeCategory, ChargeDescription,
                    RegionId, RegionName,
                    BilledCost, EffectiveCost, ListCost, ContractedCost, BillingCurrency,
                    PricingQuantity, PricingUnit,
                    CommitmentDiscountId, CommitmentDiscountName,
                    CommitmentDiscountType, CommitmentDiscountCategory,
                    CommitmentDiscountStatus, CommitmentDiscountQuantity, CommitmentDiscountUnit,
                    SkuId, SkuPriceId, PricingCategory,
                    Tag_Environment, Tag_Application, Tag_CostCenter, Tag_Owner, TagsJson,
                    SourceBlobPath, RowHash)
            VALUES (src.ChargePeriodStart, src.ChargePeriodEnd, src.BillingPeriod,
                    src.ProviderName,
                    src.SubscriptionId, src.SubscriptionName, src.ResourceGroup,
                    src.ResourceId, src.ResourceName, src.ResourceType,
                    src.ServiceCategory, src.ServiceName, src.ChargeCategory, src.ChargeDescription,
                    src.RegionId, src.RegionName,
                    src.BilledCost, src.EffectiveCost, src.ListCost, src.ContractedCost, src.BillingCurrency,
                    src.PricingQuantity, src.PricingUnit,
                    src.CommitmentDiscountId, src.CommitmentDiscountName,
                    src.CommitmentDiscountType, src.CommitmentDiscountCategory,
                    src.CommitmentDiscountStatus, src.CommitmentDiscountQuantity, src.CommitmentDiscountUnit,
                    src.SkuId, src.SkuPriceId, src.PricingCategory,
                    src.Tag_Environment, src.Tag_Application, src.Tag_CostCenter, src.Tag_Owner, src.TagsJson,
                    src.SourceBlobPath, src.RowHash);

        IF @SourceBlobPath IS NOT NULL
            DELETE FROM cost.Focus_Staging WHERE SourceBlobPath = @SourceBlobPath;

        DROP TABLE #src;
    END
    ');

END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260812103000_OverwriteMonthToDateSnapshots'
)
BEGIN
    INSERT INTO [cost].[__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20260812103000_OverwriteMonthToDateSnapshots', N'8.0.30');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260812111500_FixOverwriteMergeScope'
)
BEGIN
    -- Procedure: cost.usp_MergeStagingToFact
    -- MERGE idempotente do staging (texto) para a fato (tipada).
    -- - Converte tipos com TRY_CONVERT (tolerante a locale/decimal).
    -- - Extrai ResourceGroup e tags.
    -- - Dedupe via RowHash (SHA-256), garantindo idempotencia.
    -- NOTA: CREATE/ALTER PROCEDURE deve ser a primeira instrucao de um batch T-SQL.
    -- Como este script e embarcado via migrationBuilder.Sql() e o EF Core envolve
    -- cada operacao num bloco IF/BEGIN...END ao gerar o script idempotente
    -- (dotnet ef migrations script --idempotent), a instrucao CREATE OR ALTER e
    -- executada dentro de SQL dinamico (EXEC) para nao violar essa regra.
    EXEC(N'
    CREATE OR ALTER PROCEDURE cost.usp_MergeStagingToFact
        @SourceBlobPath NVARCHAR(1024) = NULL
    AS
    BEGIN
        SET NOCOUNT ON;

        DECLARE @CurrentManifestRunId NVARCHAR(200);

        IF @SourceBlobPath IS NOT NULL
        BEGIN
            SELECT @CurrentManifestRunId = il.ManifestRunId
            FROM cost.IngestionLog il
            WHERE il.BlobPath = @SourceBlobPath;
        END;

        ;WITH src_raw AS
        (
            SELECT
                TRY_CONVERT(DATE, LEFT(s.ChargePeriodStart, 10))          AS ChargePeriodStart,
                TRY_CONVERT(DATE, LEFT(s.ChargePeriodEnd, 10))            AS ChargePeriodEnd,
                CONVERT(CHAR(6), TRY_CONVERT(DATE, LEFT(s.BillingPeriodStart,10)), 112) AS BillingPeriod,

                s.ProviderName                                            AS ProviderName,
                s.SubAccountId                                            AS SubscriptionId,
                s.SubAccountName                                          AS SubscriptionName,
                cost.fn_ExtractResourceGroup(s.ResourceId)               AS ResourceGroup,
                s.ResourceId, s.ResourceName, s.ResourceType,

                s.ServiceCategory, s.ServiceName,
                s.ChargeCategory, s.ChargeDescription,
                s.RegionId, s.RegionName,

                TRY_CONVERT(DECIMAL(38,10), s.BilledCost)                AS BilledCost,
                TRY_CONVERT(DECIMAL(38,10), s.EffectiveCost)             AS EffectiveCost,
                TRY_CONVERT(DECIMAL(38,10), s.ListCost)                  AS ListCost,
                TRY_CONVERT(DECIMAL(38,10), s.ContractedCost)            AS ContractedCost,
                s.BillingCurrency,

                TRY_CONVERT(DECIMAL(38,10), s.PricingQuantity)           AS PricingQuantity,
                s.PricingUnit,

                s.CommitmentDiscountId, s.CommitmentDiscountName,
                s.CommitmentDiscountType, s.CommitmentDiscountCategory,
                s.CommitmentDiscountStatus,
                TRY_CONVERT(DECIMAL(38,10), s.CommitmentDiscountQuantity)  AS CommitmentDiscountQuantity,
                s.CommitmentDiscountUnit,

                s.SkuId, s.SkuPriceId, s.PricingCategory,

                JSON_VALUE(s.Tags, ''$.Environment'')                     AS Tag_Environment,
                JSON_VALUE(s.Tags, ''$.Application'')                     AS Tag_Application,
                JSON_VALUE(s.Tags, ''$.CostCenter'')                      AS Tag_CostCenter,
                JSON_VALUE(s.Tags, ''$.Owner'')                           AS Tag_Owner,
                s.Tags                                                   AS TagsJson,

                s.SourceBlobPath,
                HASHBYTES(''SHA2_256'',
                    CONCAT(
                        ISNULL(s.ChargePeriodStart,''''), ''|'',
                        ISNULL(s.ResourceId,''''), ''|'',
                        ISNULL(s.ChargeDescription,''''), ''|'',
                        ISNULL(s.ServiceName,''''), ''|'',
                        ISNULL(s.BilledCost,''''), ''|'',
                        ISNULL(s.EffectiveCost,''''), ''|'',
                        ISNULL(s.PricingQuantity,'''')
                    )
                )                                                        AS RowHash
            FROM cost.Focus_Staging s
            WHERE (@SourceBlobPath IS NULL OR s.SourceBlobPath = @SourceBlobPath)
        ),
        src_dedup AS
        (
            -- Evita duplicidade dentro do mesmo lote de staging: mesmo RowHash pode
            -- aparecer mais de uma vez no export e causar violacao de UX_CostFact_RowHash.
            SELECT *
            FROM
            (
                SELECT
                    r.*,
                    ROW_NUMBER() OVER (PARTITION BY r.RowHash ORDER BY (SELECT 1)) AS rn
                FROM src_raw r
            ) d
            WHERE d.rn = 1
        )
        SELECT
            ChargePeriodStart,
            ChargePeriodEnd,
            BillingPeriod,
            ProviderName,
            SubscriptionId,
            SubscriptionName,
            ResourceGroup,
            ResourceId,
            ResourceName,
            ResourceType,
            ServiceCategory,
            ServiceName,
            ChargeCategory,
            ChargeDescription,
            RegionId,
            RegionName,
            BilledCost,
            EffectiveCost,
            ListCost,
            ContractedCost,
            BillingCurrency,
            PricingQuantity,
            PricingUnit,
            CommitmentDiscountId,
            CommitmentDiscountName,
            CommitmentDiscountType,
            CommitmentDiscountCategory,
            CommitmentDiscountStatus,
            CommitmentDiscountQuantity,
            CommitmentDiscountUnit,
            SkuId,
            SkuPriceId,
            PricingCategory,
            Tag_Environment,
            Tag_Application,
            Tag_CostCenter,
            Tag_Owner,
            TagsJson,
            SourceBlobPath,
            RowHash
        INTO #src
        FROM src_dedup;

        -- Azure FOCUS MonthToDate exports with OverwritePreviousReport replace the
        -- previous snapshot for the same subscription and billing period. Keep rows
        -- from the current manifest run (multi-part manifests share ManifestRunId)
        -- and remove only older runs for the same logical period.
        DELETE tgt
        FROM cost.CostFact tgt
        INNER JOIN (
            SELECT DISTINCT
                s.SubscriptionId,
                s.BillingPeriod
            FROM #src s
            WHERE s.SubscriptionId IS NOT NULL
              AND s.BillingPeriod IS NOT NULL
        ) scope
            ON scope.SubscriptionId = tgt.SubscriptionId
           AND scope.BillingPeriod = tgt.BillingPeriod
        LEFT JOIN cost.IngestionLog existing_run
            ON existing_run.BlobPath = tgt.SourceBlobPath
        WHERE @SourceBlobPath IS NOT NULL
          AND (
                @CurrentManifestRunId IS NULL
                OR ISNULL(existing_run.ManifestRunId, '''') <> @CurrentManifestRunId
          );

        MERGE cost.CostFact AS tgt
        USING #src AS src ON tgt.RowHash = src.RowHash
        WHEN NOT MATCHED BY TARGET THEN
            INSERT (ChargePeriodStart, ChargePeriodEnd, BillingPeriod,
                    ProviderName,
                    SubscriptionId, SubscriptionName, ResourceGroup,
                    ResourceId, ResourceName, ResourceType,
                    ServiceCategory, ServiceName, ChargeCategory, ChargeDescription,
                    RegionId, RegionName,
                    BilledCost, EffectiveCost, ListCost, ContractedCost, BillingCurrency,
                    PricingQuantity, PricingUnit,
                    CommitmentDiscountId, CommitmentDiscountName,
                    CommitmentDiscountType, CommitmentDiscountCategory,
                    CommitmentDiscountStatus, CommitmentDiscountQuantity, CommitmentDiscountUnit,
                    SkuId, SkuPriceId, PricingCategory,
                    Tag_Environment, Tag_Application, Tag_CostCenter, Tag_Owner, TagsJson,
                    SourceBlobPath, RowHash)
            VALUES (src.ChargePeriodStart, src.ChargePeriodEnd, src.BillingPeriod,
                    src.ProviderName,
                    src.SubscriptionId, src.SubscriptionName, src.ResourceGroup,
                    src.ResourceId, src.ResourceName, src.ResourceType,
                    src.ServiceCategory, src.ServiceName, src.ChargeCategory, src.ChargeDescription,
                    src.RegionId, src.RegionName,
                    src.BilledCost, src.EffectiveCost, src.ListCost, src.ContractedCost, src.BillingCurrency,
                    src.PricingQuantity, src.PricingUnit,
                    src.CommitmentDiscountId, src.CommitmentDiscountName,
                    src.CommitmentDiscountType, src.CommitmentDiscountCategory,
                    src.CommitmentDiscountStatus, src.CommitmentDiscountQuantity, src.CommitmentDiscountUnit,
                    src.SkuId, src.SkuPriceId, src.PricingCategory,
                    src.Tag_Environment, src.Tag_Application, src.Tag_CostCenter, src.Tag_Owner, src.TagsJson,
                    src.SourceBlobPath, src.RowHash);

        IF @SourceBlobPath IS NOT NULL
            DELETE FROM cost.Focus_Staging WHERE SourceBlobPath = @SourceBlobPath;

        DROP TABLE #src;
    END
    ');

END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260812111500_FixOverwriteMergeScope'
)
BEGIN
    INSERT INTO [cost].[__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20260812111500_FixOverwriteMergeScope', N'8.0.30');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260813160000_AddResourceCategoryCostView'
)
BEGIN
    -- View: cost.vw_ResourceCategoryCost
    -- Centralized classification for Module 4 resource dashboards.
    -- Maps raw FOCUS cost rows into business-friendly resource categories,
    -- network/app subcategories, and cost nature buckets.
    --
    -- Classification priority order:
    --   1. Azure portal display names (how ResourceType is stored in FOCUS CSV exports)
    --   2. ARM resource type paths (forward-compatibility for future FOCUS versions)
    --   3. ServiceCategory / ServiceName fallbacks
    --
    -- Executed via dynamic SQL so CREATE OR ALTER survives EF idempotent scripts.
    EXEC(N'
    CREATE OR ALTER VIEW cost.vw_ResourceCategoryCost AS
    SELECT
        cf.CostFactId,
        cf.ChargePeriodStart,
        cf.ChargePeriodEnd,
        cf.BillingPeriod,
        cf.SubscriptionId,
        cf.SubscriptionName,
        cf.BillingCurrency,
        cf.ResourceGroup,
        cf.ResourceId,
        cf.ResourceName,
        cf.ResourceType,
        cf.ServiceCategory,
        cf.ServiceName,
        cf.ChargeDescription,
        cf.BilledCost,
        cf.EffectiveCost,
        cf.Tag_Application,
        cf.Tag_CostCenter,
        cf.Tag_Environment,
        cf.Tag_Owner,
        CASE
            -- Display names (primary: Azure FOCUS CSV exports store portal display name in ResourceType)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''web app'', ''function app'', ''app service web app'') THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'') THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized IN (''recovery services vault'', ''backup vault'') THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized IN (''storage account'', ''snapshot'') THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''reservation%'' OR norm.ResourceTypeNormalized LIKE ''capacity reservation%'' THEN ''Reservation''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image'', ''vm image version'', ''virtual machine image'', ''shared image gallery image'', ''shared image gallery version'') THEN ''Other''
            WHEN norm.ResourceTypeNormalized IN (''bastion'', ''private endpoint'', ''public ip address'', ''private dns zone'', ''public ip prefix'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''network watcher'', ''virtual network'', ''load balancer'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''application gateway'', ''network interface'', ''network security group'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''nat gateway'', ''vpn gateway'', ''expressroute circuit'', ''traffic manager profile'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''firewall'', ''firewall policy'', ''dns zone'', ''route table'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''virtual network gateway'', ''connection'', ''relay'', ''api management service'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''machine - azure arc'', ''azure arc enabled server'') THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door%'' THEN ''Network''
            -- ARM paths (fallback for future FOCUS spec versions)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/capacityreservationgroups%'' THEN ''Reservation''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/galleries/%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/images%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/%'' THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''virtual machines licenses'') THEN ''VirtualMachine''
            WHEN norm.ServiceNameNormalized LIKE ''%virtual machines%'' THEN ''VirtualMachine''
            WHEN norm.ServiceCategoryNormalized = ''sql database'' THEN ''SqlServer''
            WHEN norm.ServiceNameNormalized LIKE ''%sql database%'' THEN ''SqlServer''
            WHEN norm.ServiceCategoryNormalized = ''azure app service'' THEN ''Application''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''Application''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network''
            WHEN norm.ServiceCategoryNormalized LIKE ''%reservation%'' THEN ''Reservation''
            WHEN norm.ServiceNameNormalized LIKE ''%reservation%'' THEN ''Reservation''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            ELSE ''Other''
        END AS CategoryCode,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''web app'', ''function app'', ''app service web app'') THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'') THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized IN (''recovery services vault'', ''backup vault'') THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized IN (''storage account'', ''snapshot'') THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''reservation%'' OR norm.ResourceTypeNormalized LIKE ''capacity reservation%'' THEN ''Reservations''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image'', ''vm image version'', ''virtual machine image'', ''shared image gallery image'', ''shared image gallery version'') THEN ''Other''
            WHEN norm.ResourceTypeNormalized IN (''bastion'', ''private endpoint'', ''public ip address'', ''private dns zone'', ''public ip prefix'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''network watcher'', ''virtual network'', ''load balancer'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''application gateway'', ''network interface'', ''network security group'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''nat gateway'', ''vpn gateway'', ''expressroute circuit'', ''traffic manager profile'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''firewall'', ''firewall policy'', ''dns zone'', ''route table'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''virtual network gateway'', ''connection'', ''relay'', ''api management service'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''machine - azure arc'', ''azure arc enabled server'') THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door%'' THEN ''Network''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/capacityreservationgroups%'' THEN ''Reservations''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/galleries/%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/images%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/%'' THEN ''Network''
            -- ServiceCategory / ServiceName fallbacks
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''virtual machines licenses'') THEN ''Virtual machines''
            WHEN norm.ServiceNameNormalized LIKE ''%virtual machines%'' THEN ''Virtual machines''
            WHEN norm.ServiceCategoryNormalized = ''sql database'' THEN ''SQL servers''
            WHEN norm.ServiceNameNormalized LIKE ''%sql database%'' THEN ''SQL servers''
            WHEN norm.ServiceCategoryNormalized = ''azure app service'' THEN ''Application''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''Application''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network''
            WHEN norm.ServiceCategoryNormalized LIKE ''%reservation%'' THEN ''Reservations''
            WHEN norm.ServiceNameNormalized LIKE ''%reservation%'' THEN ''Reservations''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            ELSE ''Other''
        END AS CategoryLabel,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''DeploymentSlot''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''AppServicePlan''
            WHEN norm.ResourceTypeNormalized = ''web app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''function app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''app service web app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''sql database'' THEN ''SqlDatabase''
            WHEN norm.ResourceTypeNormalized = ''sql managed instance'' THEN ''ManagedInstance''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized = ''recovery services vault'' THEN ''RecoveryServicesVault''
            WHEN norm.ResourceTypeNormalized = ''backup vault'' THEN ''BackupVault''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''RestorePointCollection''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''ManagedDisk''
            WHEN norm.ResourceTypeNormalized = ''storage account'' THEN ''StorageAccount''
            WHEN norm.ResourceTypeNormalized = ''snapshot'' THEN ''Snapshot''
            WHEN norm.ResourceTypeNormalized = ''capacity reservation'' THEN ''CapacityReservation''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image version'') THEN ''VirtualMachineImage''
            WHEN norm.ResourceTypeNormalized = ''bastion'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized = ''private endpoint'' THEN ''PrivateEndpoint''
            WHEN norm.ResourceTypeNormalized = ''public ip address'' THEN ''PublicIpAddress''
            WHEN norm.ResourceTypeNormalized = ''private dns zone'' THEN ''PrivateDnsZone''
            WHEN norm.ResourceTypeNormalized = ''public ip prefix'' THEN ''PublicIpPrefix''
            WHEN norm.ResourceTypeNormalized = ''network watcher'' THEN ''NetworkWatcher''
            WHEN norm.ResourceTypeNormalized = ''virtual network'' THEN ''VirtualNetwork''
            WHEN norm.ResourceTypeNormalized = ''load balancer'' THEN ''LoadBalancer''
            WHEN norm.ResourceTypeNormalized = ''application gateway'' THEN ''ApplicationGateway''
            WHEN norm.ResourceTypeNormalized = ''network interface'' THEN ''NetworkInterface''
            WHEN norm.ResourceTypeNormalized = ''network security group'' THEN ''NetworkSecurityGroup''
            WHEN norm.ResourceTypeNormalized = ''nat gateway'' THEN ''NatGateway''
            WHEN norm.ResourceTypeNormalized = ''vpn gateway'' THEN ''VpnGateway''
            WHEN norm.ResourceTypeNormalized = ''expressroute circuit'' THEN ''ExpressRouteCircuit''
            WHEN norm.ResourceTypeNormalized = ''traffic manager profile'' THEN ''TrafficManagerProfile''
            WHEN norm.ResourceTypeNormalized = ''firewall'' THEN ''Firewall''
            WHEN norm.ResourceTypeNormalized = ''firewall policy'' THEN ''FirewallPolicy''
            WHEN norm.ResourceTypeNormalized = ''dns zone'' THEN ''DnsZone''
            WHEN norm.ResourceTypeNormalized = ''route table'' THEN ''RouteTable''
            WHEN norm.ResourceTypeNormalized = ''front door waf policy'' THEN ''FrontDoorWafPolicy''
            WHEN norm.ResourceTypeNormalized = ''virtual network gateway'' THEN ''VirtualNetworkGateway''
            WHEN norm.ResourceTypeNormalized = ''connection'' THEN ''Connection''
            WHEN norm.ResourceTypeNormalized = ''relay'' THEN ''Relay''
            WHEN norm.ResourceTypeNormalized = ''api management service'' THEN ''ApiManagementService''
            WHEN norm.ResourceTypeNormalized = ''machine - azure arc'' THEN ''HybridVirtualMachine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''LogAnalyticsWorkspace''
            WHEN norm.ResourceTypeNormalized LIKE ''front door%'' THEN ''FrontDoor''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door and cdn%'' THEN ''FrontDoor''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''DeploymentSlot''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''AppServicePlan''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/bastionhosts%'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoorwebapplicationfirewallpolicies%'' THEN ''FrontDoorWafPolicy''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoors%'' THEN ''FrontDoor''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkwatchers%'' THEN ''NetworkWatcher''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privateendpoints%'' THEN ''PrivateEndpoint''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/publicipaddresses%'' THEN ''PublicIpAddress''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privatednszones%'' THEN ''PrivateDnsZone''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/applicationgateways%'' THEN ''ApplicationGateway''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/loadbalancers%'' THEN ''LoadBalancer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkinterfaces%'' THEN ''NetworkInterface''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/virtualnetworks%'' THEN ''VirtualNetwork''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''VirtualMachineScaleSet''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''HybridVirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SqlVirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SqlDatabase''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''ManagedInstance''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''RecoveryServicesVault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''BackupVault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''RestorePointCollection''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''StorageAccount''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''ManagedDisk''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''VirtualMachine''
            WHEN norm.ServiceNameNormalized LIKE ''%front door%'' THEN ''FrontDoor''
            WHEN norm.ServiceNameNormalized LIKE ''%bastion%'' THEN ''Bastion''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''AppService''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''NetworkService''
            ELSE ''Other''
        END AS SubcategoryCode,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''Virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''App Service deployment slot''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''App Service plan''
            WHEN norm.ResourceTypeNormalized = ''web app'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized = ''function app'' THEN ''Function app''
            WHEN norm.ResourceTypeNormalized = ''app service web app'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized = ''sql database'' THEN ''SQL database''
            WHEN norm.ResourceTypeNormalized = ''sql managed instance'' THEN ''Managed instance''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SQL server''
            WHEN norm.ResourceTypeNormalized = ''recovery services vault'' THEN ''Recovery Services vault''
            WHEN norm.ResourceTypeNormalized = ''backup vault'' THEN ''Backup vault''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Restore point collection''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Managed disk''
            WHEN norm.ResourceTypeNormalized = ''storage account'' THEN ''Storage account''
            WHEN norm.ResourceTypeNormalized = ''snapshot'' THEN ''Snapshot''
            WHEN norm.ResourceTypeNormalized = ''capacity reservation'' THEN ''Capacity reservation''
            WHEN norm.ResourceTypeNormalized = ''image'' THEN ''VM image''
            WHEN norm.ResourceTypeNormalized = ''vm image version'' THEN ''VM image version''
            WHEN norm.ResourceTypeNormalized = ''bastion'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized = ''private endpoint'' THEN ''Private endpoint''
            WHEN norm.ResourceTypeNormalized = ''public ip address'' THEN ''Public IP address''
            WHEN norm.ResourceTypeNormalized = ''private dns zone'' THEN ''Private DNS zone''
            WHEN norm.ResourceTypeNormalized = ''public ip prefix'' THEN ''Public IP prefix''
            WHEN norm.ResourceTypeNormalized = ''network watcher'' THEN ''Network watcher''
            WHEN norm.ResourceTypeNormalized = ''virtual network'' THEN ''Virtual network''
            WHEN norm.ResourceTypeNormalized = ''load balancer'' THEN ''Load balancer''
            WHEN norm.ResourceTypeNormalized = ''application gateway'' THEN ''Application gateway''
            WHEN norm.ResourceTypeNormalized = ''network interface'' THEN ''Network interface''
            WHEN norm.ResourceTypeNormalized = ''network security group'' THEN ''Network security group''
            WHEN norm.ResourceTypeNormalized = ''nat gateway'' THEN ''NAT gateway''
            WHEN norm.ResourceTypeNormalized = ''vpn gateway'' THEN ''VPN gateway''
            WHEN norm.ResourceTypeNormalized = ''expressroute circuit'' THEN ''ExpressRoute circuit''
            WHEN norm.ResourceTypeNormalized = ''traffic manager profile'' THEN ''Traffic Manager profile''
            WHEN norm.ResourceTypeNormalized = ''firewall'' THEN ''Firewall''
            WHEN norm.ResourceTypeNormalized = ''firewall policy'' THEN ''Firewall policy''
            WHEN norm.ResourceTypeNormalized = ''dns zone'' THEN ''DNS zone''
            WHEN norm.ResourceTypeNormalized = ''route table'' THEN ''Route table''
            WHEN norm.ResourceTypeNormalized = ''front door waf policy'' THEN ''Front Door WAF policy''
            WHEN norm.ResourceTypeNormalized = ''virtual network gateway'' THEN ''Virtual network gateway''
            WHEN norm.ResourceTypeNormalized = ''connection'' THEN ''Connection''
            WHEN norm.ResourceTypeNormalized = ''relay'' THEN ''Relay''
            WHEN norm.ResourceTypeNormalized = ''api management service'' THEN ''API Management service''
            WHEN norm.ResourceTypeNormalized = ''machine - azure arc'' THEN ''Azure Arc machine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Log Analytics workspace''
            WHEN norm.ResourceTypeNormalized LIKE ''front door%'' THEN ''Front Door''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door and cdn%'' THEN ''Front Door''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''App Service deployment slot''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''App Service plan''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/bastionhosts%'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoorwebapplicationfirewallpolicies%'' THEN ''Front Door WAF policy''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoors%'' THEN ''Front Door''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkwatchers%'' THEN ''Network watcher''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privateendpoints%'' THEN ''Private endpoint''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/publicipaddresses%'' THEN ''Public IP address''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privatednszones%'' THEN ''Private DNS zone''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/applicationgateways%'' THEN ''Application gateway''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/loadbalancers%'' THEN ''Load balancer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkinterfaces%'' THEN ''Network interface''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/virtualnetworks%'' THEN ''Virtual network''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''Virtual machine scale set''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''Hybrid virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SQL virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SQL database''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''Managed instance''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SQL server''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Recovery Services vault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup vault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Restore point collection''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage account''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Managed disk''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''Virtual machine''
            WHEN norm.ServiceNameNormalized LIKE ''%front door%'' THEN ''Front Door''
            WHEN norm.ServiceNameNormalized LIKE ''%bastion%'' THEN ''Bastion''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''App Service''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup service''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage service''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network service''
            ELSE ''Other''
        END AS SubcategoryLabel,
        CASE
            WHEN norm.ServiceCategoryNormalized = ''backup''
                OR norm.ServiceNameNormalized LIKE ''%backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%protected instance%''
                OR norm.ChargeDescriptionNormalized LIKE ''%pitr backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%archive%''
                THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'')
                OR norm.ChargeDescriptionNormalized LIKE ''%data transfer%''
                OR norm.ChargeDescriptionNormalized LIKE ''%ingress%''
                OR norm.ChargeDescriptionNormalized LIKE ''%egress%''
                THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''storage''
                OR norm.ChargeDescriptionNormalized LIKE ''%data stored%''
                OR norm.ChargeDescriptionNormalized LIKE ''%disk%''
                OR norm.ChargeDescriptionNormalized LIKE ''%snapshot%''
                OR norm.ChargeDescriptionNormalized LIKE ''%operations%''
                OR norm.ChargeDescriptionNormalized LIKE ''%io%''
                THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines licenses'', ''microsoft defender for cloud'')
                OR norm.ServiceNameNormalized LIKE ''%licenses%''
                OR norm.ServiceNameNormalized LIKE ''%license%''
                OR norm.ServiceNameNormalized LIKE ''%defender%''
                OR norm.ServiceNameNormalized LIKE ''%windows server%''
                THEN ''License''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''sql database'', ''azure app service'')
                OR norm.ResourceTypeNormalized = ''virtual machine''
                OR norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'')
                OR norm.ResourceTypeNormalized LIKE ''sql server%''
                OR norm.ResourceTypeNormalized IN (''app service plan'', ''web app'', ''function app'')
                OR norm.ResourceTypeNormalized LIKE ''app service deployment slot%''
                OR norm.ServiceNameNormalized LIKE ''%virtual machines%''
                OR norm.ServiceNameNormalized LIKE ''%sql database%''
                OR norm.ServiceNameNormalized LIKE ''%app service%''
                THEN ''Compute''
            ELSE ''Other''
        END AS CostNatureCode,
        CASE
            WHEN norm.ServiceCategoryNormalized = ''backup''
                OR norm.ServiceNameNormalized LIKE ''%backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%protected instance%''
                OR norm.ChargeDescriptionNormalized LIKE ''%pitr backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%archive%''
                THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'')
                OR norm.ChargeDescriptionNormalized LIKE ''%data transfer%''
                OR norm.ChargeDescriptionNormalized LIKE ''%ingress%''
                OR norm.ChargeDescriptionNormalized LIKE ''%egress%''
                THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''storage''
                OR norm.ChargeDescriptionNormalized LIKE ''%data stored%''
                OR norm.ChargeDescriptionNormalized LIKE ''%disk%''
                OR norm.ChargeDescriptionNormalized LIKE ''%snapshot%''
                OR norm.ChargeDescriptionNormalized LIKE ''%operations%''
                OR norm.ChargeDescriptionNormalized LIKE ''%io%''
                THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines licenses'', ''microsoft defender for cloud'')
                OR norm.ServiceNameNormalized LIKE ''%licenses%''
                OR norm.ServiceNameNormalized LIKE ''%license%''
                OR norm.ServiceNameNormalized LIKE ''%defender%''
                OR norm.ServiceNameNormalized LIKE ''%windows server%''
                THEN ''License''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''sql database'', ''azure app service'')
                OR norm.ResourceTypeNormalized = ''virtual machine''
                OR norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'')
                OR norm.ResourceTypeNormalized LIKE ''sql server%''
                OR norm.ResourceTypeNormalized IN (''app service plan'', ''web app'', ''function app'')
                OR norm.ResourceTypeNormalized LIKE ''app service deployment slot%''
                OR norm.ServiceNameNormalized LIKE ''%virtual machines%''
                OR norm.ServiceNameNormalized LIKE ''%sql database%''
                OR norm.ServiceNameNormalized LIKE ''%app service%''
                THEN ''Compute''
            ELSE ''Other''
        END AS CostNatureLabel
    FROM cost.CostFact AS cf
    CROSS APPLY (
        SELECT
            LOWER(ISNULL(cf.ResourceType, N'''')) AS ResourceTypeNormalized,
            LOWER(ISNULL(cf.ServiceCategory, N'''')) AS ServiceCategoryNormalized,
            LOWER(ISNULL(cf.ServiceName, N'''')) AS ServiceNameNormalized,
            LOWER(ISNULL(cf.ChargeDescription, N'''')) AS ChargeDescriptionNormalized
    ) AS norm;
    ');
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260813160000_AddResourceCategoryCostView'
)
BEGIN
    INSERT INTO [cost].[__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20260813160000_AddResourceCategoryCostView', N'8.0.30');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260814120000_FixResourceCategoryDisplayNames'
)
BEGIN
    -- View: cost.vw_ResourceCategoryCost
    -- Centralized classification for Module 4 resource dashboards.
    -- Maps raw FOCUS cost rows into business-friendly resource categories,
    -- network/app subcategories, and cost nature buckets.
    --
    -- Classification priority order:
    --   1. Azure portal display names (how ResourceType is stored in FOCUS CSV exports)
    --   2. ARM resource type paths (forward-compatibility for future FOCUS versions)
    --   3. ServiceCategory / ServiceName fallbacks
    --
    -- Executed via dynamic SQL so CREATE OR ALTER survives EF idempotent scripts.
    EXEC(N'
    CREATE OR ALTER VIEW cost.vw_ResourceCategoryCost AS
    SELECT
        cf.CostFactId,
        cf.ChargePeriodStart,
        cf.ChargePeriodEnd,
        cf.BillingPeriod,
        cf.SubscriptionId,
        cf.SubscriptionName,
        cf.BillingCurrency,
        cf.ResourceGroup,
        cf.ResourceId,
        cf.ResourceName,
        cf.ResourceType,
        cf.ServiceCategory,
        cf.ServiceName,
        cf.ChargeDescription,
        cf.BilledCost,
        cf.EffectiveCost,
        cf.Tag_Application,
        cf.Tag_CostCenter,
        cf.Tag_Environment,
        cf.Tag_Owner,
        CASE
            -- Display names (primary: Azure FOCUS CSV exports store portal display name in ResourceType)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''web app'', ''function app'', ''app service web app'') THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'') THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized IN (''recovery services vault'', ''backup vault'') THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized IN (''storage account'', ''snapshot'') THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''reservation%'' OR norm.ResourceTypeNormalized LIKE ''capacity reservation%'' THEN ''Reservation''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image'', ''vm image version'', ''virtual machine image'', ''shared image gallery image'', ''shared image gallery version'') THEN ''Other''
            WHEN norm.ResourceTypeNormalized IN (''bastion'', ''private endpoint'', ''public ip address'', ''private dns zone'', ''public ip prefix'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''network watcher'', ''virtual network'', ''load balancer'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''application gateway'', ''network interface'', ''network security group'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''nat gateway'', ''vpn gateway'', ''expressroute circuit'', ''traffic manager profile'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''firewall'', ''firewall policy'', ''dns zone'', ''route table'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''virtual network gateway'', ''connection'', ''relay'', ''api management service'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''machine - azure arc'', ''azure arc enabled server'') THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door%'' THEN ''Network''
            -- ARM paths (fallback for future FOCUS spec versions)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/capacityreservationgroups%'' THEN ''Reservation''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/galleries/%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/images%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/%'' THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''virtual machines licenses'') THEN ''VirtualMachine''
            WHEN norm.ServiceNameNormalized LIKE ''%virtual machines%'' THEN ''VirtualMachine''
            WHEN norm.ServiceCategoryNormalized = ''sql database'' THEN ''SqlServer''
            WHEN norm.ServiceNameNormalized LIKE ''%sql database%'' THEN ''SqlServer''
            WHEN norm.ServiceCategoryNormalized = ''azure app service'' THEN ''Application''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''Application''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network''
            WHEN norm.ServiceCategoryNormalized LIKE ''%reservation%'' THEN ''Reservation''
            WHEN norm.ServiceNameNormalized LIKE ''%reservation%'' THEN ''Reservation''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            ELSE ''Other''
        END AS CategoryCode,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''web app'', ''function app'', ''app service web app'') THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'') THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized IN (''recovery services vault'', ''backup vault'') THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized IN (''storage account'', ''snapshot'') THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''reservation%'' OR norm.ResourceTypeNormalized LIKE ''capacity reservation%'' THEN ''Reservations''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image'', ''vm image version'', ''virtual machine image'', ''shared image gallery image'', ''shared image gallery version'') THEN ''Other''
            WHEN norm.ResourceTypeNormalized IN (''bastion'', ''private endpoint'', ''public ip address'', ''private dns zone'', ''public ip prefix'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''network watcher'', ''virtual network'', ''load balancer'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''application gateway'', ''network interface'', ''network security group'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''nat gateway'', ''vpn gateway'', ''expressroute circuit'', ''traffic manager profile'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''firewall'', ''firewall policy'', ''dns zone'', ''route table'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''virtual network gateway'', ''connection'', ''relay'', ''api management service'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''machine - azure arc'', ''azure arc enabled server'') THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door%'' THEN ''Network''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/capacityreservationgroups%'' THEN ''Reservations''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/galleries/%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/images%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/%'' THEN ''Network''
            -- ServiceCategory / ServiceName fallbacks
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''virtual machines licenses'') THEN ''Virtual machines''
            WHEN norm.ServiceNameNormalized LIKE ''%virtual machines%'' THEN ''Virtual machines''
            WHEN norm.ServiceCategoryNormalized = ''sql database'' THEN ''SQL servers''
            WHEN norm.ServiceNameNormalized LIKE ''%sql database%'' THEN ''SQL servers''
            WHEN norm.ServiceCategoryNormalized = ''azure app service'' THEN ''Application''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''Application''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network''
            WHEN norm.ServiceCategoryNormalized LIKE ''%reservation%'' THEN ''Reservations''
            WHEN norm.ServiceNameNormalized LIKE ''%reservation%'' THEN ''Reservations''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            ELSE ''Other''
        END AS CategoryLabel,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''DeploymentSlot''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''AppServicePlan''
            WHEN norm.ResourceTypeNormalized = ''web app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''function app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''app service web app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''sql database'' THEN ''SqlDatabase''
            WHEN norm.ResourceTypeNormalized = ''sql managed instance'' THEN ''ManagedInstance''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized = ''recovery services vault'' THEN ''RecoveryServicesVault''
            WHEN norm.ResourceTypeNormalized = ''backup vault'' THEN ''BackupVault''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''RestorePointCollection''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''ManagedDisk''
            WHEN norm.ResourceTypeNormalized = ''storage account'' THEN ''StorageAccount''
            WHEN norm.ResourceTypeNormalized = ''snapshot'' THEN ''Snapshot''
            WHEN norm.ResourceTypeNormalized = ''capacity reservation'' THEN ''CapacityReservation''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image version'') THEN ''VirtualMachineImage''
            WHEN norm.ResourceTypeNormalized = ''bastion'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized = ''private endpoint'' THEN ''PrivateEndpoint''
            WHEN norm.ResourceTypeNormalized = ''public ip address'' THEN ''PublicIpAddress''
            WHEN norm.ResourceTypeNormalized = ''private dns zone'' THEN ''PrivateDnsZone''
            WHEN norm.ResourceTypeNormalized = ''public ip prefix'' THEN ''PublicIpPrefix''
            WHEN norm.ResourceTypeNormalized = ''network watcher'' THEN ''NetworkWatcher''
            WHEN norm.ResourceTypeNormalized = ''virtual network'' THEN ''VirtualNetwork''
            WHEN norm.ResourceTypeNormalized = ''load balancer'' THEN ''LoadBalancer''
            WHEN norm.ResourceTypeNormalized = ''application gateway'' THEN ''ApplicationGateway''
            WHEN norm.ResourceTypeNormalized = ''network interface'' THEN ''NetworkInterface''
            WHEN norm.ResourceTypeNormalized = ''network security group'' THEN ''NetworkSecurityGroup''
            WHEN norm.ResourceTypeNormalized = ''nat gateway'' THEN ''NatGateway''
            WHEN norm.ResourceTypeNormalized = ''vpn gateway'' THEN ''VpnGateway''
            WHEN norm.ResourceTypeNormalized = ''expressroute circuit'' THEN ''ExpressRouteCircuit''
            WHEN norm.ResourceTypeNormalized = ''traffic manager profile'' THEN ''TrafficManagerProfile''
            WHEN norm.ResourceTypeNormalized = ''firewall'' THEN ''Firewall''
            WHEN norm.ResourceTypeNormalized = ''firewall policy'' THEN ''FirewallPolicy''
            WHEN norm.ResourceTypeNormalized = ''dns zone'' THEN ''DnsZone''
            WHEN norm.ResourceTypeNormalized = ''route table'' THEN ''RouteTable''
            WHEN norm.ResourceTypeNormalized = ''front door waf policy'' THEN ''FrontDoorWafPolicy''
            WHEN norm.ResourceTypeNormalized = ''virtual network gateway'' THEN ''VirtualNetworkGateway''
            WHEN norm.ResourceTypeNormalized = ''connection'' THEN ''Connection''
            WHEN norm.ResourceTypeNormalized = ''relay'' THEN ''Relay''
            WHEN norm.ResourceTypeNormalized = ''api management service'' THEN ''ApiManagementService''
            WHEN norm.ResourceTypeNormalized = ''machine - azure arc'' THEN ''HybridVirtualMachine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''LogAnalyticsWorkspace''
            WHEN norm.ResourceTypeNormalized LIKE ''front door%'' THEN ''FrontDoor''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door and cdn%'' THEN ''FrontDoor''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''DeploymentSlot''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''AppServicePlan''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/bastionhosts%'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoorwebapplicationfirewallpolicies%'' THEN ''FrontDoorWafPolicy''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoors%'' THEN ''FrontDoor''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkwatchers%'' THEN ''NetworkWatcher''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privateendpoints%'' THEN ''PrivateEndpoint''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/publicipaddresses%'' THEN ''PublicIpAddress''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privatednszones%'' THEN ''PrivateDnsZone''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/applicationgateways%'' THEN ''ApplicationGateway''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/loadbalancers%'' THEN ''LoadBalancer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkinterfaces%'' THEN ''NetworkInterface''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/virtualnetworks%'' THEN ''VirtualNetwork''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''VirtualMachineScaleSet''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''HybridVirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SqlVirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SqlDatabase''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''ManagedInstance''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''RecoveryServicesVault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''BackupVault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''RestorePointCollection''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''StorageAccount''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''ManagedDisk''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''VirtualMachine''
            WHEN norm.ServiceNameNormalized LIKE ''%front door%'' THEN ''FrontDoor''
            WHEN norm.ServiceNameNormalized LIKE ''%bastion%'' THEN ''Bastion''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''AppService''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''NetworkService''
            ELSE ''Other''
        END AS SubcategoryCode,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''Virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''App Service deployment slot''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''App Service plan''
            WHEN norm.ResourceTypeNormalized = ''web app'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized = ''function app'' THEN ''Function app''
            WHEN norm.ResourceTypeNormalized = ''app service web app'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized = ''sql database'' THEN ''SQL database''
            WHEN norm.ResourceTypeNormalized = ''sql managed instance'' THEN ''Managed instance''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SQL server''
            WHEN norm.ResourceTypeNormalized = ''recovery services vault'' THEN ''Recovery Services vault''
            WHEN norm.ResourceTypeNormalized = ''backup vault'' THEN ''Backup vault''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Restore point collection''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Managed disk''
            WHEN norm.ResourceTypeNormalized = ''storage account'' THEN ''Storage account''
            WHEN norm.ResourceTypeNormalized = ''snapshot'' THEN ''Snapshot''
            WHEN norm.ResourceTypeNormalized = ''capacity reservation'' THEN ''Capacity reservation''
            WHEN norm.ResourceTypeNormalized = ''image'' THEN ''VM image''
            WHEN norm.ResourceTypeNormalized = ''vm image version'' THEN ''VM image version''
            WHEN norm.ResourceTypeNormalized = ''bastion'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized = ''private endpoint'' THEN ''Private endpoint''
            WHEN norm.ResourceTypeNormalized = ''public ip address'' THEN ''Public IP address''
            WHEN norm.ResourceTypeNormalized = ''private dns zone'' THEN ''Private DNS zone''
            WHEN norm.ResourceTypeNormalized = ''public ip prefix'' THEN ''Public IP prefix''
            WHEN norm.ResourceTypeNormalized = ''network watcher'' THEN ''Network watcher''
            WHEN norm.ResourceTypeNormalized = ''virtual network'' THEN ''Virtual network''
            WHEN norm.ResourceTypeNormalized = ''load balancer'' THEN ''Load balancer''
            WHEN norm.ResourceTypeNormalized = ''application gateway'' THEN ''Application gateway''
            WHEN norm.ResourceTypeNormalized = ''network interface'' THEN ''Network interface''
            WHEN norm.ResourceTypeNormalized = ''network security group'' THEN ''Network security group''
            WHEN norm.ResourceTypeNormalized = ''nat gateway'' THEN ''NAT gateway''
            WHEN norm.ResourceTypeNormalized = ''vpn gateway'' THEN ''VPN gateway''
            WHEN norm.ResourceTypeNormalized = ''expressroute circuit'' THEN ''ExpressRoute circuit''
            WHEN norm.ResourceTypeNormalized = ''traffic manager profile'' THEN ''Traffic Manager profile''
            WHEN norm.ResourceTypeNormalized = ''firewall'' THEN ''Firewall''
            WHEN norm.ResourceTypeNormalized = ''firewall policy'' THEN ''Firewall policy''
            WHEN norm.ResourceTypeNormalized = ''dns zone'' THEN ''DNS zone''
            WHEN norm.ResourceTypeNormalized = ''route table'' THEN ''Route table''
            WHEN norm.ResourceTypeNormalized = ''front door waf policy'' THEN ''Front Door WAF policy''
            WHEN norm.ResourceTypeNormalized = ''virtual network gateway'' THEN ''Virtual network gateway''
            WHEN norm.ResourceTypeNormalized = ''connection'' THEN ''Connection''
            WHEN norm.ResourceTypeNormalized = ''relay'' THEN ''Relay''
            WHEN norm.ResourceTypeNormalized = ''api management service'' THEN ''API Management service''
            WHEN norm.ResourceTypeNormalized = ''machine - azure arc'' THEN ''Azure Arc machine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Log Analytics workspace''
            WHEN norm.ResourceTypeNormalized LIKE ''front door%'' THEN ''Front Door''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door and cdn%'' THEN ''Front Door''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''App Service deployment slot''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''App Service plan''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/bastionhosts%'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoorwebapplicationfirewallpolicies%'' THEN ''Front Door WAF policy''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoors%'' THEN ''Front Door''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkwatchers%'' THEN ''Network watcher''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privateendpoints%'' THEN ''Private endpoint''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/publicipaddresses%'' THEN ''Public IP address''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privatednszones%'' THEN ''Private DNS zone''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/applicationgateways%'' THEN ''Application gateway''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/loadbalancers%'' THEN ''Load balancer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkinterfaces%'' THEN ''Network interface''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/virtualnetworks%'' THEN ''Virtual network''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''Virtual machine scale set''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''Hybrid virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SQL virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SQL database''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''Managed instance''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SQL server''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Recovery Services vault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup vault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Restore point collection''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage account''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Managed disk''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''Virtual machine''
            WHEN norm.ServiceNameNormalized LIKE ''%front door%'' THEN ''Front Door''
            WHEN norm.ServiceNameNormalized LIKE ''%bastion%'' THEN ''Bastion''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''App Service''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup service''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage service''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network service''
            ELSE ''Other''
        END AS SubcategoryLabel,
        CASE
            WHEN norm.ServiceCategoryNormalized = ''backup''
                OR norm.ServiceNameNormalized LIKE ''%backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%protected instance%''
                OR norm.ChargeDescriptionNormalized LIKE ''%pitr backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%archive%''
                THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'')
                OR norm.ChargeDescriptionNormalized LIKE ''%data transfer%''
                OR norm.ChargeDescriptionNormalized LIKE ''%ingress%''
                OR norm.ChargeDescriptionNormalized LIKE ''%egress%''
                THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''storage''
                OR norm.ChargeDescriptionNormalized LIKE ''%data stored%''
                OR norm.ChargeDescriptionNormalized LIKE ''%disk%''
                OR norm.ChargeDescriptionNormalized LIKE ''%snapshot%''
                OR norm.ChargeDescriptionNormalized LIKE ''%operations%''
                OR norm.ChargeDescriptionNormalized LIKE ''%io%''
                THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines licenses'', ''microsoft defender for cloud'')
                OR norm.ServiceNameNormalized LIKE ''%licenses%''
                OR norm.ServiceNameNormalized LIKE ''%license%''
                OR norm.ServiceNameNormalized LIKE ''%defender%''
                OR norm.ServiceNameNormalized LIKE ''%windows server%''
                THEN ''License''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''sql database'', ''azure app service'')
                OR norm.ResourceTypeNormalized = ''virtual machine''
                OR norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'')
                OR norm.ResourceTypeNormalized LIKE ''sql server%''
                OR norm.ResourceTypeNormalized IN (''app service plan'', ''web app'', ''function app'')
                OR norm.ResourceTypeNormalized LIKE ''app service deployment slot%''
                OR norm.ServiceNameNormalized LIKE ''%virtual machines%''
                OR norm.ServiceNameNormalized LIKE ''%sql database%''
                OR norm.ServiceNameNormalized LIKE ''%app service%''
                THEN ''Compute''
            ELSE ''Other''
        END AS CostNatureCode,
        CASE
            WHEN norm.ServiceCategoryNormalized = ''backup''
                OR norm.ServiceNameNormalized LIKE ''%backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%protected instance%''
                OR norm.ChargeDescriptionNormalized LIKE ''%pitr backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%archive%''
                THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'')
                OR norm.ChargeDescriptionNormalized LIKE ''%data transfer%''
                OR norm.ChargeDescriptionNormalized LIKE ''%ingress%''
                OR norm.ChargeDescriptionNormalized LIKE ''%egress%''
                THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''storage''
                OR norm.ChargeDescriptionNormalized LIKE ''%data stored%''
                OR norm.ChargeDescriptionNormalized LIKE ''%disk%''
                OR norm.ChargeDescriptionNormalized LIKE ''%snapshot%''
                OR norm.ChargeDescriptionNormalized LIKE ''%operations%''
                OR norm.ChargeDescriptionNormalized LIKE ''%io%''
                THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines licenses'', ''microsoft defender for cloud'')
                OR norm.ServiceNameNormalized LIKE ''%licenses%''
                OR norm.ServiceNameNormalized LIKE ''%license%''
                OR norm.ServiceNameNormalized LIKE ''%defender%''
                OR norm.ServiceNameNormalized LIKE ''%windows server%''
                THEN ''License''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''sql database'', ''azure app service'')
                OR norm.ResourceTypeNormalized = ''virtual machine''
                OR norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'')
                OR norm.ResourceTypeNormalized LIKE ''sql server%''
                OR norm.ResourceTypeNormalized IN (''app service plan'', ''web app'', ''function app'')
                OR norm.ResourceTypeNormalized LIKE ''app service deployment slot%''
                OR norm.ServiceNameNormalized LIKE ''%virtual machines%''
                OR norm.ServiceNameNormalized LIKE ''%sql database%''
                OR norm.ServiceNameNormalized LIKE ''%app service%''
                THEN ''Compute''
            ELSE ''Other''
        END AS CostNatureLabel
    FROM cost.CostFact AS cf
    CROSS APPLY (
        SELECT
            LOWER(ISNULL(cf.ResourceType, N'''')) AS ResourceTypeNormalized,
            LOWER(ISNULL(cf.ServiceCategory, N'''')) AS ServiceCategoryNormalized,
            LOWER(ISNULL(cf.ServiceName, N'''')) AS ServiceNameNormalized,
            LOWER(ISNULL(cf.ChargeDescription, N'''')) AS ChargeDescriptionNormalized
    ) AS norm;
    ');
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260814120000_FixResourceCategoryDisplayNames'
)
BEGIN
    INSERT INTO [cost].[__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20260814120000_FixResourceCategoryDisplayNames', N'8.0.30');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260814140000_FixResourceCategoryMissingDisplayNames'
)
BEGIN
    -- View: cost.vw_ResourceCategoryCost
    -- Centralized classification for Module 4 resource dashboards.
    -- Maps raw FOCUS cost rows into business-friendly resource categories,
    -- network/app subcategories, and cost nature buckets.
    --
    -- Classification priority order:
    --   1. Azure portal display names (how ResourceType is stored in FOCUS CSV exports)
    --   2. ARM resource type paths (forward-compatibility for future FOCUS versions)
    --   3. ServiceCategory / ServiceName fallbacks
    --
    -- Executed via dynamic SQL so CREATE OR ALTER survives EF idempotent scripts.
    EXEC(N'
    CREATE OR ALTER VIEW cost.vw_ResourceCategoryCost AS
    SELECT
        cf.CostFactId,
        cf.ChargePeriodStart,
        cf.ChargePeriodEnd,
        cf.BillingPeriod,
        cf.SubscriptionId,
        cf.SubscriptionName,
        cf.BillingCurrency,
        cf.ResourceGroup,
        cf.ResourceId,
        cf.ResourceName,
        cf.ResourceType,
        cf.ServiceCategory,
        cf.ServiceName,
        cf.ChargeDescription,
        cf.BilledCost,
        cf.EffectiveCost,
        cf.Tag_Application,
        cf.Tag_CostCenter,
        cf.Tag_Environment,
        cf.Tag_Owner,
        CASE
            -- Display names (primary: Azure FOCUS CSV exports store portal display name in ResourceType)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''web app'', ''function app'', ''app service web app'') THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'') THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized IN (''recovery services vault'', ''backup vault'') THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized IN (''storage account'', ''snapshot'') THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''reservation%'' OR norm.ResourceTypeNormalized LIKE ''capacity reservation%'' THEN ''Reservation''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image'', ''vm image version'', ''virtual machine image'', ''shared image gallery image'', ''shared image gallery version'') THEN ''Other''
            WHEN norm.ResourceTypeNormalized IN (''bastion'', ''private endpoint'', ''public ip address'', ''private dns zone'', ''public ip prefix'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''network watcher'', ''virtual network'', ''load balancer'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''application gateway'', ''network interface'', ''network security group'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''nat gateway'', ''vpn gateway'', ''expressroute circuit'', ''traffic manager profile'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''firewall'', ''firewall policy'', ''dns zone'', ''route table'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''virtual network gateway'', ''connection'', ''relay'', ''api management service'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''machine - azure arc'', ''azure arc enabled server'') THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door%'' THEN ''Network''
            -- ARM paths (fallback for future FOCUS spec versions)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/capacityreservationgroups%'' THEN ''Reservation''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/galleries/%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/images%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/%'' THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''virtual machines licenses'') THEN ''VirtualMachine''
            WHEN norm.ServiceNameNormalized LIKE ''%virtual machines%'' THEN ''VirtualMachine''
            WHEN norm.ServiceCategoryNormalized = ''sql database'' THEN ''SqlServer''
            WHEN norm.ServiceNameNormalized LIKE ''%sql database%'' THEN ''SqlServer''
            WHEN norm.ServiceCategoryNormalized = ''azure app service'' THEN ''Application''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''Application''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network''
            WHEN norm.ServiceCategoryNormalized LIKE ''%reservation%'' THEN ''Reservation''
            WHEN norm.ServiceNameNormalized LIKE ''%reservation%'' THEN ''Reservation''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            ELSE ''Other''
        END AS CategoryCode,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''web app'', ''function app'', ''app service web app'') THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'') THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized IN (''recovery services vault'', ''backup vault'') THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized IN (''storage account'', ''snapshot'') THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''reservation%'' OR norm.ResourceTypeNormalized LIKE ''capacity reservation%'' THEN ''Reservations''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image'', ''vm image version'', ''virtual machine image'', ''shared image gallery image'', ''shared image gallery version'') THEN ''Other''
            WHEN norm.ResourceTypeNormalized IN (''bastion'', ''private endpoint'', ''public ip address'', ''private dns zone'', ''public ip prefix'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''network watcher'', ''virtual network'', ''load balancer'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''application gateway'', ''network interface'', ''network security group'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''nat gateway'', ''vpn gateway'', ''expressroute circuit'', ''traffic manager profile'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''firewall'', ''firewall policy'', ''dns zone'', ''route table'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''virtual network gateway'', ''connection'', ''relay'', ''api management service'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''machine - azure arc'', ''azure arc enabled server'') THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door%'' THEN ''Network''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/capacityreservationgroups%'' THEN ''Reservations''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/galleries/%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/images%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/%'' THEN ''Network''
            -- ServiceCategory / ServiceName fallbacks
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''virtual machines licenses'') THEN ''Virtual machines''
            WHEN norm.ServiceNameNormalized LIKE ''%virtual machines%'' THEN ''Virtual machines''
            WHEN norm.ServiceCategoryNormalized = ''sql database'' THEN ''SQL servers''
            WHEN norm.ServiceNameNormalized LIKE ''%sql database%'' THEN ''SQL servers''
            WHEN norm.ServiceCategoryNormalized = ''azure app service'' THEN ''Application''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''Application''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network''
            WHEN norm.ServiceCategoryNormalized LIKE ''%reservation%'' THEN ''Reservations''
            WHEN norm.ServiceNameNormalized LIKE ''%reservation%'' THEN ''Reservations''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            ELSE ''Other''
        END AS CategoryLabel,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''DeploymentSlot''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''AppServicePlan''
            WHEN norm.ResourceTypeNormalized = ''web app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''function app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''app service web app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''sql database'' THEN ''SqlDatabase''
            WHEN norm.ResourceTypeNormalized = ''sql managed instance'' THEN ''ManagedInstance''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized = ''recovery services vault'' THEN ''RecoveryServicesVault''
            WHEN norm.ResourceTypeNormalized = ''backup vault'' THEN ''BackupVault''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''RestorePointCollection''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''ManagedDisk''
            WHEN norm.ResourceTypeNormalized = ''storage account'' THEN ''StorageAccount''
            WHEN norm.ResourceTypeNormalized = ''snapshot'' THEN ''Snapshot''
            WHEN norm.ResourceTypeNormalized = ''capacity reservation'' THEN ''CapacityReservation''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image version'') THEN ''VirtualMachineImage''
            WHEN norm.ResourceTypeNormalized = ''bastion'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized = ''private endpoint'' THEN ''PrivateEndpoint''
            WHEN norm.ResourceTypeNormalized = ''public ip address'' THEN ''PublicIpAddress''
            WHEN norm.ResourceTypeNormalized = ''private dns zone'' THEN ''PrivateDnsZone''
            WHEN norm.ResourceTypeNormalized = ''public ip prefix'' THEN ''PublicIpPrefix''
            WHEN norm.ResourceTypeNormalized = ''network watcher'' THEN ''NetworkWatcher''
            WHEN norm.ResourceTypeNormalized = ''virtual network'' THEN ''VirtualNetwork''
            WHEN norm.ResourceTypeNormalized = ''load balancer'' THEN ''LoadBalancer''
            WHEN norm.ResourceTypeNormalized = ''application gateway'' THEN ''ApplicationGateway''
            WHEN norm.ResourceTypeNormalized = ''network interface'' THEN ''NetworkInterface''
            WHEN norm.ResourceTypeNormalized = ''network security group'' THEN ''NetworkSecurityGroup''
            WHEN norm.ResourceTypeNormalized = ''nat gateway'' THEN ''NatGateway''
            WHEN norm.ResourceTypeNormalized = ''vpn gateway'' THEN ''VpnGateway''
            WHEN norm.ResourceTypeNormalized = ''expressroute circuit'' THEN ''ExpressRouteCircuit''
            WHEN norm.ResourceTypeNormalized = ''traffic manager profile'' THEN ''TrafficManagerProfile''
            WHEN norm.ResourceTypeNormalized = ''firewall'' THEN ''Firewall''
            WHEN norm.ResourceTypeNormalized = ''firewall policy'' THEN ''FirewallPolicy''
            WHEN norm.ResourceTypeNormalized = ''dns zone'' THEN ''DnsZone''
            WHEN norm.ResourceTypeNormalized = ''route table'' THEN ''RouteTable''
            WHEN norm.ResourceTypeNormalized = ''front door waf policy'' THEN ''FrontDoorWafPolicy''
            WHEN norm.ResourceTypeNormalized = ''virtual network gateway'' THEN ''VirtualNetworkGateway''
            WHEN norm.ResourceTypeNormalized = ''connection'' THEN ''Connection''
            WHEN norm.ResourceTypeNormalized = ''relay'' THEN ''Relay''
            WHEN norm.ResourceTypeNormalized = ''api management service'' THEN ''ApiManagementService''
            WHEN norm.ResourceTypeNormalized = ''machine - azure arc'' THEN ''HybridVirtualMachine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''LogAnalyticsWorkspace''
            WHEN norm.ResourceTypeNormalized LIKE ''front door%'' THEN ''FrontDoor''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door and cdn%'' THEN ''FrontDoor''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''DeploymentSlot''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''AppServicePlan''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/bastionhosts%'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoorwebapplicationfirewallpolicies%'' THEN ''FrontDoorWafPolicy''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoors%'' THEN ''FrontDoor''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkwatchers%'' THEN ''NetworkWatcher''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privateendpoints%'' THEN ''PrivateEndpoint''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/publicipaddresses%'' THEN ''PublicIpAddress''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privatednszones%'' THEN ''PrivateDnsZone''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/applicationgateways%'' THEN ''ApplicationGateway''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/loadbalancers%'' THEN ''LoadBalancer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkinterfaces%'' THEN ''NetworkInterface''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/virtualnetworks%'' THEN ''VirtualNetwork''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''VirtualMachineScaleSet''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''HybridVirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SqlVirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SqlDatabase''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''ManagedInstance''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''RecoveryServicesVault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''BackupVault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''RestorePointCollection''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''StorageAccount''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''ManagedDisk''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''VirtualMachine''
            WHEN norm.ServiceNameNormalized LIKE ''%front door%'' THEN ''FrontDoor''
            WHEN norm.ServiceNameNormalized LIKE ''%bastion%'' THEN ''Bastion''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''AppService''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''NetworkService''
            ELSE ''Other''
        END AS SubcategoryCode,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''Virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''App Service deployment slot''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''App Service plan''
            WHEN norm.ResourceTypeNormalized = ''web app'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized = ''function app'' THEN ''Function app''
            WHEN norm.ResourceTypeNormalized = ''app service web app'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized = ''sql database'' THEN ''SQL database''
            WHEN norm.ResourceTypeNormalized = ''sql managed instance'' THEN ''Managed instance''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SQL server''
            WHEN norm.ResourceTypeNormalized = ''recovery services vault'' THEN ''Recovery Services vault''
            WHEN norm.ResourceTypeNormalized = ''backup vault'' THEN ''Backup vault''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Restore point collection''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Managed disk''
            WHEN norm.ResourceTypeNormalized = ''storage account'' THEN ''Storage account''
            WHEN norm.ResourceTypeNormalized = ''snapshot'' THEN ''Snapshot''
            WHEN norm.ResourceTypeNormalized = ''capacity reservation'' THEN ''Capacity reservation''
            WHEN norm.ResourceTypeNormalized = ''image'' THEN ''VM image''
            WHEN norm.ResourceTypeNormalized = ''vm image version'' THEN ''VM image version''
            WHEN norm.ResourceTypeNormalized = ''bastion'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized = ''private endpoint'' THEN ''Private endpoint''
            WHEN norm.ResourceTypeNormalized = ''public ip address'' THEN ''Public IP address''
            WHEN norm.ResourceTypeNormalized = ''private dns zone'' THEN ''Private DNS zone''
            WHEN norm.ResourceTypeNormalized = ''public ip prefix'' THEN ''Public IP prefix''
            WHEN norm.ResourceTypeNormalized = ''network watcher'' THEN ''Network watcher''
            WHEN norm.ResourceTypeNormalized = ''virtual network'' THEN ''Virtual network''
            WHEN norm.ResourceTypeNormalized = ''load balancer'' THEN ''Load balancer''
            WHEN norm.ResourceTypeNormalized = ''application gateway'' THEN ''Application gateway''
            WHEN norm.ResourceTypeNormalized = ''network interface'' THEN ''Network interface''
            WHEN norm.ResourceTypeNormalized = ''network security group'' THEN ''Network security group''
            WHEN norm.ResourceTypeNormalized = ''nat gateway'' THEN ''NAT gateway''
            WHEN norm.ResourceTypeNormalized = ''vpn gateway'' THEN ''VPN gateway''
            WHEN norm.ResourceTypeNormalized = ''expressroute circuit'' THEN ''ExpressRoute circuit''
            WHEN norm.ResourceTypeNormalized = ''traffic manager profile'' THEN ''Traffic Manager profile''
            WHEN norm.ResourceTypeNormalized = ''firewall'' THEN ''Firewall''
            WHEN norm.ResourceTypeNormalized = ''firewall policy'' THEN ''Firewall policy''
            WHEN norm.ResourceTypeNormalized = ''dns zone'' THEN ''DNS zone''
            WHEN norm.ResourceTypeNormalized = ''route table'' THEN ''Route table''
            WHEN norm.ResourceTypeNormalized = ''front door waf policy'' THEN ''Front Door WAF policy''
            WHEN norm.ResourceTypeNormalized = ''virtual network gateway'' THEN ''Virtual network gateway''
            WHEN norm.ResourceTypeNormalized = ''connection'' THEN ''Connection''
            WHEN norm.ResourceTypeNormalized = ''relay'' THEN ''Relay''
            WHEN norm.ResourceTypeNormalized = ''api management service'' THEN ''API Management service''
            WHEN norm.ResourceTypeNormalized = ''machine - azure arc'' THEN ''Azure Arc machine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Log Analytics workspace''
            WHEN norm.ResourceTypeNormalized LIKE ''front door%'' THEN ''Front Door''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door and cdn%'' THEN ''Front Door''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''App Service deployment slot''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''App Service plan''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/bastionhosts%'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoorwebapplicationfirewallpolicies%'' THEN ''Front Door WAF policy''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoors%'' THEN ''Front Door''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkwatchers%'' THEN ''Network watcher''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privateendpoints%'' THEN ''Private endpoint''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/publicipaddresses%'' THEN ''Public IP address''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privatednszones%'' THEN ''Private DNS zone''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/applicationgateways%'' THEN ''Application gateway''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/loadbalancers%'' THEN ''Load balancer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkinterfaces%'' THEN ''Network interface''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/virtualnetworks%'' THEN ''Virtual network''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''Virtual machine scale set''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''Hybrid virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SQL virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SQL database''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''Managed instance''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SQL server''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Recovery Services vault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup vault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Restore point collection''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage account''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Managed disk''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''Virtual machine''
            WHEN norm.ServiceNameNormalized LIKE ''%front door%'' THEN ''Front Door''
            WHEN norm.ServiceNameNormalized LIKE ''%bastion%'' THEN ''Bastion''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''App Service''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup service''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage service''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network service''
            ELSE ''Other''
        END AS SubcategoryLabel,
        CASE
            WHEN norm.ServiceCategoryNormalized = ''backup''
                OR norm.ServiceNameNormalized LIKE ''%backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%protected instance%''
                OR norm.ChargeDescriptionNormalized LIKE ''%pitr backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%archive%''
                THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'')
                OR norm.ChargeDescriptionNormalized LIKE ''%data transfer%''
                OR norm.ChargeDescriptionNormalized LIKE ''%ingress%''
                OR norm.ChargeDescriptionNormalized LIKE ''%egress%''
                THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''storage''
                OR norm.ChargeDescriptionNormalized LIKE ''%data stored%''
                OR norm.ChargeDescriptionNormalized LIKE ''%disk%''
                OR norm.ChargeDescriptionNormalized LIKE ''%snapshot%''
                OR norm.ChargeDescriptionNormalized LIKE ''%operations%''
                OR norm.ChargeDescriptionNormalized LIKE ''%io%''
                THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines licenses'', ''microsoft defender for cloud'')
                OR norm.ServiceNameNormalized LIKE ''%licenses%''
                OR norm.ServiceNameNormalized LIKE ''%license%''
                OR norm.ServiceNameNormalized LIKE ''%defender%''
                OR norm.ServiceNameNormalized LIKE ''%windows server%''
                THEN ''License''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''sql database'', ''azure app service'')
                OR norm.ResourceTypeNormalized = ''virtual machine''
                OR norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'')
                OR norm.ResourceTypeNormalized LIKE ''sql server%''
                OR norm.ResourceTypeNormalized IN (''app service plan'', ''web app'', ''function app'')
                OR norm.ResourceTypeNormalized LIKE ''app service deployment slot%''
                OR norm.ServiceNameNormalized LIKE ''%virtual machines%''
                OR norm.ServiceNameNormalized LIKE ''%sql database%''
                OR norm.ServiceNameNormalized LIKE ''%app service%''
                THEN ''Compute''
            ELSE ''Other''
        END AS CostNatureCode,
        CASE
            WHEN norm.ServiceCategoryNormalized = ''backup''
                OR norm.ServiceNameNormalized LIKE ''%backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%protected instance%''
                OR norm.ChargeDescriptionNormalized LIKE ''%pitr backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%archive%''
                THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'')
                OR norm.ChargeDescriptionNormalized LIKE ''%data transfer%''
                OR norm.ChargeDescriptionNormalized LIKE ''%ingress%''
                OR norm.ChargeDescriptionNormalized LIKE ''%egress%''
                THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''storage''
                OR norm.ChargeDescriptionNormalized LIKE ''%data stored%''
                OR norm.ChargeDescriptionNormalized LIKE ''%disk%''
                OR norm.ChargeDescriptionNormalized LIKE ''%snapshot%''
                OR norm.ChargeDescriptionNormalized LIKE ''%operations%''
                OR norm.ChargeDescriptionNormalized LIKE ''%io%''
                THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines licenses'', ''microsoft defender for cloud'')
                OR norm.ServiceNameNormalized LIKE ''%licenses%''
                OR norm.ServiceNameNormalized LIKE ''%license%''
                OR norm.ServiceNameNormalized LIKE ''%defender%''
                OR norm.ServiceNameNormalized LIKE ''%windows server%''
                THEN ''License''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''sql database'', ''azure app service'')
                OR norm.ResourceTypeNormalized = ''virtual machine''
                OR norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'')
                OR norm.ResourceTypeNormalized LIKE ''sql server%''
                OR norm.ResourceTypeNormalized IN (''app service plan'', ''web app'', ''function app'')
                OR norm.ResourceTypeNormalized LIKE ''app service deployment slot%''
                OR norm.ServiceNameNormalized LIKE ''%virtual machines%''
                OR norm.ServiceNameNormalized LIKE ''%sql database%''
                OR norm.ServiceNameNormalized LIKE ''%app service%''
                THEN ''Compute''
            ELSE ''Other''
        END AS CostNatureLabel
    FROM cost.CostFact AS cf
    CROSS APPLY (
        SELECT
            LOWER(ISNULL(cf.ResourceType, N'''')) AS ResourceTypeNormalized,
            LOWER(ISNULL(cf.ServiceCategory, N'''')) AS ServiceCategoryNormalized,
            LOWER(ISNULL(cf.ServiceName, N'''')) AS ServiceNameNormalized,
            LOWER(ISNULL(cf.ChargeDescription, N'''')) AS ChargeDescriptionNormalized
    ) AS norm;
    ');
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260814140000_FixResourceCategoryMissingDisplayNames'
)
BEGIN
    INSERT INTO [cost].[__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20260814140000_FixResourceCategoryMissingDisplayNames', N'8.0.30');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260814160000_FixResourceCategoryComputeImages'
)
BEGIN
    -- View: cost.vw_ResourceCategoryCost
    -- Centralized classification for Module 4 resource dashboards.
    -- Maps raw FOCUS cost rows into business-friendly resource categories,
    -- network/app subcategories, and cost nature buckets.
    --
    -- Classification priority order:
    --   1. Azure portal display names (how ResourceType is stored in FOCUS CSV exports)
    --   2. ARM resource type paths (forward-compatibility for future FOCUS versions)
    --   3. ServiceCategory / ServiceName fallbacks
    --
    -- Executed via dynamic SQL so CREATE OR ALTER survives EF idempotent scripts.
    EXEC(N'
    CREATE OR ALTER VIEW cost.vw_ResourceCategoryCost AS
    SELECT
        cf.CostFactId,
        cf.ChargePeriodStart,
        cf.ChargePeriodEnd,
        cf.BillingPeriod,
        cf.SubscriptionId,
        cf.SubscriptionName,
        cf.BillingCurrency,
        cf.ResourceGroup,
        cf.ResourceId,
        cf.ResourceName,
        cf.ResourceType,
        cf.ServiceCategory,
        cf.ServiceName,
        cf.ChargeDescription,
        cf.BilledCost,
        cf.EffectiveCost,
        cf.Tag_Application,
        cf.Tag_CostCenter,
        cf.Tag_Environment,
        cf.Tag_Owner,
        CASE
            -- Display names (primary: Azure FOCUS CSV exports store portal display name in ResourceType)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''web app'', ''function app'', ''app service web app'') THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'') THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized IN (''recovery services vault'', ''backup vault'') THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized IN (''storage account'', ''snapshot'') THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''reservation%'' OR norm.ResourceTypeNormalized LIKE ''capacity reservation%'' THEN ''Reservation''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image'', ''vm image version'', ''virtual machine image'', ''shared image gallery image'', ''shared image gallery version'') THEN ''Other''
            WHEN norm.ResourceTypeNormalized IN (''bastion'', ''private endpoint'', ''public ip address'', ''private dns zone'', ''public ip prefix'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''network watcher'', ''virtual network'', ''load balancer'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''application gateway'', ''network interface'', ''network security group'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''nat gateway'', ''vpn gateway'', ''expressroute circuit'', ''traffic manager profile'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''firewall'', ''firewall policy'', ''dns zone'', ''route table'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''virtual network gateway'', ''connection'', ''relay'', ''api management service'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''machine - azure arc'', ''azure arc enabled server'') THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door%'' THEN ''Network''
            -- ARM paths (fallback for future FOCUS spec versions)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/capacityreservationgroups%'' THEN ''Reservation''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/galleries/%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/images%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/%'' THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''virtual machines licenses'') THEN ''VirtualMachine''
            WHEN norm.ServiceNameNormalized LIKE ''%virtual machines%'' THEN ''VirtualMachine''
            WHEN norm.ServiceCategoryNormalized = ''sql database'' THEN ''SqlServer''
            WHEN norm.ServiceNameNormalized LIKE ''%sql database%'' THEN ''SqlServer''
            WHEN norm.ServiceCategoryNormalized = ''azure app service'' THEN ''Application''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''Application''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network''
            WHEN norm.ServiceCategoryNormalized LIKE ''%reservation%'' THEN ''Reservation''
            WHEN norm.ServiceNameNormalized LIKE ''%reservation%'' THEN ''Reservation''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            ELSE ''Other''
        END AS CategoryCode,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''web app'', ''function app'', ''app service web app'') THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'') THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized IN (''recovery services vault'', ''backup vault'') THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized IN (''storage account'', ''snapshot'') THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''reservation%'' OR norm.ResourceTypeNormalized LIKE ''capacity reservation%'' THEN ''Reservations''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image'', ''vm image version'', ''virtual machine image'', ''shared image gallery image'', ''shared image gallery version'') THEN ''Other''
            WHEN norm.ResourceTypeNormalized IN (''bastion'', ''private endpoint'', ''public ip address'', ''private dns zone'', ''public ip prefix'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''network watcher'', ''virtual network'', ''load balancer'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''application gateway'', ''network interface'', ''network security group'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''nat gateway'', ''vpn gateway'', ''expressroute circuit'', ''traffic manager profile'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''firewall'', ''firewall policy'', ''dns zone'', ''route table'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''virtual network gateway'', ''connection'', ''relay'', ''api management service'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''machine - azure arc'', ''azure arc enabled server'') THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door%'' THEN ''Network''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/capacityreservationgroups%'' THEN ''Reservations''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/galleries/%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/images%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/%'' THEN ''Network''
            -- ServiceCategory / ServiceName fallbacks
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''virtual machines licenses'') THEN ''Virtual machines''
            WHEN norm.ServiceNameNormalized LIKE ''%virtual machines%'' THEN ''Virtual machines''
            WHEN norm.ServiceCategoryNormalized = ''sql database'' THEN ''SQL servers''
            WHEN norm.ServiceNameNormalized LIKE ''%sql database%'' THEN ''SQL servers''
            WHEN norm.ServiceCategoryNormalized = ''azure app service'' THEN ''Application''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''Application''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network''
            WHEN norm.ServiceCategoryNormalized LIKE ''%reservation%'' THEN ''Reservations''
            WHEN norm.ServiceNameNormalized LIKE ''%reservation%'' THEN ''Reservations''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            ELSE ''Other''
        END AS CategoryLabel,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''DeploymentSlot''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''AppServicePlan''
            WHEN norm.ResourceTypeNormalized = ''web app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''function app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''app service web app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''sql database'' THEN ''SqlDatabase''
            WHEN norm.ResourceTypeNormalized = ''sql managed instance'' THEN ''ManagedInstance''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized = ''recovery services vault'' THEN ''RecoveryServicesVault''
            WHEN norm.ResourceTypeNormalized = ''backup vault'' THEN ''BackupVault''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''RestorePointCollection''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''ManagedDisk''
            WHEN norm.ResourceTypeNormalized = ''storage account'' THEN ''StorageAccount''
            WHEN norm.ResourceTypeNormalized = ''snapshot'' THEN ''Snapshot''
            WHEN norm.ResourceTypeNormalized = ''capacity reservation'' THEN ''CapacityReservation''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image version'') THEN ''VirtualMachineImage''
            WHEN norm.ResourceTypeNormalized = ''bastion'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized = ''private endpoint'' THEN ''PrivateEndpoint''
            WHEN norm.ResourceTypeNormalized = ''public ip address'' THEN ''PublicIpAddress''
            WHEN norm.ResourceTypeNormalized = ''private dns zone'' THEN ''PrivateDnsZone''
            WHEN norm.ResourceTypeNormalized = ''public ip prefix'' THEN ''PublicIpPrefix''
            WHEN norm.ResourceTypeNormalized = ''network watcher'' THEN ''NetworkWatcher''
            WHEN norm.ResourceTypeNormalized = ''virtual network'' THEN ''VirtualNetwork''
            WHEN norm.ResourceTypeNormalized = ''load balancer'' THEN ''LoadBalancer''
            WHEN norm.ResourceTypeNormalized = ''application gateway'' THEN ''ApplicationGateway''
            WHEN norm.ResourceTypeNormalized = ''network interface'' THEN ''NetworkInterface''
            WHEN norm.ResourceTypeNormalized = ''network security group'' THEN ''NetworkSecurityGroup''
            WHEN norm.ResourceTypeNormalized = ''nat gateway'' THEN ''NatGateway''
            WHEN norm.ResourceTypeNormalized = ''vpn gateway'' THEN ''VpnGateway''
            WHEN norm.ResourceTypeNormalized = ''expressroute circuit'' THEN ''ExpressRouteCircuit''
            WHEN norm.ResourceTypeNormalized = ''traffic manager profile'' THEN ''TrafficManagerProfile''
            WHEN norm.ResourceTypeNormalized = ''firewall'' THEN ''Firewall''
            WHEN norm.ResourceTypeNormalized = ''firewall policy'' THEN ''FirewallPolicy''
            WHEN norm.ResourceTypeNormalized = ''dns zone'' THEN ''DnsZone''
            WHEN norm.ResourceTypeNormalized = ''route table'' THEN ''RouteTable''
            WHEN norm.ResourceTypeNormalized = ''front door waf policy'' THEN ''FrontDoorWafPolicy''
            WHEN norm.ResourceTypeNormalized = ''virtual network gateway'' THEN ''VirtualNetworkGateway''
            WHEN norm.ResourceTypeNormalized = ''connection'' THEN ''Connection''
            WHEN norm.ResourceTypeNormalized = ''relay'' THEN ''Relay''
            WHEN norm.ResourceTypeNormalized = ''api management service'' THEN ''ApiManagementService''
            WHEN norm.ResourceTypeNormalized = ''machine - azure arc'' THEN ''HybridVirtualMachine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''LogAnalyticsWorkspace''
            WHEN norm.ResourceTypeNormalized LIKE ''front door%'' THEN ''FrontDoor''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door and cdn%'' THEN ''FrontDoor''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''DeploymentSlot''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''AppServicePlan''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/bastionhosts%'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoorwebapplicationfirewallpolicies%'' THEN ''FrontDoorWafPolicy''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoors%'' THEN ''FrontDoor''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkwatchers%'' THEN ''NetworkWatcher''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privateendpoints%'' THEN ''PrivateEndpoint''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/publicipaddresses%'' THEN ''PublicIpAddress''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privatednszones%'' THEN ''PrivateDnsZone''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/applicationgateways%'' THEN ''ApplicationGateway''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/loadbalancers%'' THEN ''LoadBalancer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkinterfaces%'' THEN ''NetworkInterface''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/virtualnetworks%'' THEN ''VirtualNetwork''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''VirtualMachineScaleSet''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''HybridVirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SqlVirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SqlDatabase''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''ManagedInstance''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''RecoveryServicesVault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''BackupVault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''RestorePointCollection''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''StorageAccount''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''ManagedDisk''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''VirtualMachine''
            WHEN norm.ServiceNameNormalized LIKE ''%front door%'' THEN ''FrontDoor''
            WHEN norm.ServiceNameNormalized LIKE ''%bastion%'' THEN ''Bastion''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''AppService''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''NetworkService''
            ELSE ''Other''
        END AS SubcategoryCode,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''Virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''App Service deployment slot''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''App Service plan''
            WHEN norm.ResourceTypeNormalized = ''web app'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized = ''function app'' THEN ''Function app''
            WHEN norm.ResourceTypeNormalized = ''app service web app'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized = ''sql database'' THEN ''SQL database''
            WHEN norm.ResourceTypeNormalized = ''sql managed instance'' THEN ''Managed instance''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SQL server''
            WHEN norm.ResourceTypeNormalized = ''recovery services vault'' THEN ''Recovery Services vault''
            WHEN norm.ResourceTypeNormalized = ''backup vault'' THEN ''Backup vault''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Restore point collection''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Managed disk''
            WHEN norm.ResourceTypeNormalized = ''storage account'' THEN ''Storage account''
            WHEN norm.ResourceTypeNormalized = ''snapshot'' THEN ''Snapshot''
            WHEN norm.ResourceTypeNormalized = ''capacity reservation'' THEN ''Capacity reservation''
            WHEN norm.ResourceTypeNormalized = ''image'' THEN ''VM image''
            WHEN norm.ResourceTypeNormalized = ''vm image version'' THEN ''VM image version''
            WHEN norm.ResourceTypeNormalized = ''bastion'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized = ''private endpoint'' THEN ''Private endpoint''
            WHEN norm.ResourceTypeNormalized = ''public ip address'' THEN ''Public IP address''
            WHEN norm.ResourceTypeNormalized = ''private dns zone'' THEN ''Private DNS zone''
            WHEN norm.ResourceTypeNormalized = ''public ip prefix'' THEN ''Public IP prefix''
            WHEN norm.ResourceTypeNormalized = ''network watcher'' THEN ''Network watcher''
            WHEN norm.ResourceTypeNormalized = ''virtual network'' THEN ''Virtual network''
            WHEN norm.ResourceTypeNormalized = ''load balancer'' THEN ''Load balancer''
            WHEN norm.ResourceTypeNormalized = ''application gateway'' THEN ''Application gateway''
            WHEN norm.ResourceTypeNormalized = ''network interface'' THEN ''Network interface''
            WHEN norm.ResourceTypeNormalized = ''network security group'' THEN ''Network security group''
            WHEN norm.ResourceTypeNormalized = ''nat gateway'' THEN ''NAT gateway''
            WHEN norm.ResourceTypeNormalized = ''vpn gateway'' THEN ''VPN gateway''
            WHEN norm.ResourceTypeNormalized = ''expressroute circuit'' THEN ''ExpressRoute circuit''
            WHEN norm.ResourceTypeNormalized = ''traffic manager profile'' THEN ''Traffic Manager profile''
            WHEN norm.ResourceTypeNormalized = ''firewall'' THEN ''Firewall''
            WHEN norm.ResourceTypeNormalized = ''firewall policy'' THEN ''Firewall policy''
            WHEN norm.ResourceTypeNormalized = ''dns zone'' THEN ''DNS zone''
            WHEN norm.ResourceTypeNormalized = ''route table'' THEN ''Route table''
            WHEN norm.ResourceTypeNormalized = ''front door waf policy'' THEN ''Front Door WAF policy''
            WHEN norm.ResourceTypeNormalized = ''virtual network gateway'' THEN ''Virtual network gateway''
            WHEN norm.ResourceTypeNormalized = ''connection'' THEN ''Connection''
            WHEN norm.ResourceTypeNormalized = ''relay'' THEN ''Relay''
            WHEN norm.ResourceTypeNormalized = ''api management service'' THEN ''API Management service''
            WHEN norm.ResourceTypeNormalized = ''machine - azure arc'' THEN ''Azure Arc machine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Log Analytics workspace''
            WHEN norm.ResourceTypeNormalized LIKE ''front door%'' THEN ''Front Door''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door and cdn%'' THEN ''Front Door''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''App Service deployment slot''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''App Service plan''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/bastionhosts%'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoorwebapplicationfirewallpolicies%'' THEN ''Front Door WAF policy''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoors%'' THEN ''Front Door''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkwatchers%'' THEN ''Network watcher''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privateendpoints%'' THEN ''Private endpoint''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/publicipaddresses%'' THEN ''Public IP address''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privatednszones%'' THEN ''Private DNS zone''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/applicationgateways%'' THEN ''Application gateway''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/loadbalancers%'' THEN ''Load balancer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkinterfaces%'' THEN ''Network interface''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/virtualnetworks%'' THEN ''Virtual network''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''Virtual machine scale set''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''Hybrid virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SQL virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SQL database''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''Managed instance''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SQL server''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Recovery Services vault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup vault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Restore point collection''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage account''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Managed disk''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''Virtual machine''
            WHEN norm.ServiceNameNormalized LIKE ''%front door%'' THEN ''Front Door''
            WHEN norm.ServiceNameNormalized LIKE ''%bastion%'' THEN ''Bastion''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''App Service''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup service''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage service''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network service''
            ELSE ''Other''
        END AS SubcategoryLabel,
        CASE
            WHEN norm.ServiceCategoryNormalized = ''backup''
                OR norm.ServiceNameNormalized LIKE ''%backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%protected instance%''
                OR norm.ChargeDescriptionNormalized LIKE ''%pitr backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%archive%''
                THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'')
                OR norm.ChargeDescriptionNormalized LIKE ''%data transfer%''
                OR norm.ChargeDescriptionNormalized LIKE ''%ingress%''
                OR norm.ChargeDescriptionNormalized LIKE ''%egress%''
                THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''storage''
                OR norm.ChargeDescriptionNormalized LIKE ''%data stored%''
                OR norm.ChargeDescriptionNormalized LIKE ''%disk%''
                OR norm.ChargeDescriptionNormalized LIKE ''%snapshot%''
                OR norm.ChargeDescriptionNormalized LIKE ''%operations%''
                OR norm.ChargeDescriptionNormalized LIKE ''%io%''
                THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines licenses'', ''microsoft defender for cloud'')
                OR norm.ServiceNameNormalized LIKE ''%licenses%''
                OR norm.ServiceNameNormalized LIKE ''%license%''
                OR norm.ServiceNameNormalized LIKE ''%defender%''
                OR norm.ServiceNameNormalized LIKE ''%windows server%''
                THEN ''License''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''sql database'', ''azure app service'')
                OR norm.ResourceTypeNormalized = ''virtual machine''
                OR norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'')
                OR norm.ResourceTypeNormalized LIKE ''sql server%''
                OR norm.ResourceTypeNormalized IN (''app service plan'', ''web app'', ''function app'')
                OR norm.ResourceTypeNormalized LIKE ''app service deployment slot%''
                OR norm.ServiceNameNormalized LIKE ''%virtual machines%''
                OR norm.ServiceNameNormalized LIKE ''%sql database%''
                OR norm.ServiceNameNormalized LIKE ''%app service%''
                THEN ''Compute''
            ELSE ''Other''
        END AS CostNatureCode,
        CASE
            WHEN norm.ServiceCategoryNormalized = ''backup''
                OR norm.ServiceNameNormalized LIKE ''%backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%protected instance%''
                OR norm.ChargeDescriptionNormalized LIKE ''%pitr backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%archive%''
                THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'')
                OR norm.ChargeDescriptionNormalized LIKE ''%data transfer%''
                OR norm.ChargeDescriptionNormalized LIKE ''%ingress%''
                OR norm.ChargeDescriptionNormalized LIKE ''%egress%''
                THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''storage''
                OR norm.ChargeDescriptionNormalized LIKE ''%data stored%''
                OR norm.ChargeDescriptionNormalized LIKE ''%disk%''
                OR norm.ChargeDescriptionNormalized LIKE ''%snapshot%''
                OR norm.ChargeDescriptionNormalized LIKE ''%operations%''
                OR norm.ChargeDescriptionNormalized LIKE ''%io%''
                THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines licenses'', ''microsoft defender for cloud'')
                OR norm.ServiceNameNormalized LIKE ''%licenses%''
                OR norm.ServiceNameNormalized LIKE ''%license%''
                OR norm.ServiceNameNormalized LIKE ''%defender%''
                OR norm.ServiceNameNormalized LIKE ''%windows server%''
                THEN ''License''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''sql database'', ''azure app service'')
                OR norm.ResourceTypeNormalized = ''virtual machine''
                OR norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'')
                OR norm.ResourceTypeNormalized LIKE ''sql server%''
                OR norm.ResourceTypeNormalized IN (''app service plan'', ''web app'', ''function app'')
                OR norm.ResourceTypeNormalized LIKE ''app service deployment slot%''
                OR norm.ServiceNameNormalized LIKE ''%virtual machines%''
                OR norm.ServiceNameNormalized LIKE ''%sql database%''
                OR norm.ServiceNameNormalized LIKE ''%app service%''
                THEN ''Compute''
            ELSE ''Other''
        END AS CostNatureLabel
    FROM cost.CostFact AS cf
    CROSS APPLY (
        SELECT
            LOWER(ISNULL(cf.ResourceType, N'''')) AS ResourceTypeNormalized,
            LOWER(ISNULL(cf.ServiceCategory, N'''')) AS ServiceCategoryNormalized,
            LOWER(ISNULL(cf.ServiceName, N'''')) AS ServiceNameNormalized,
            LOWER(ISNULL(cf.ChargeDescription, N'''')) AS ChargeDescriptionNormalized
    ) AS norm;
    ');
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260814160000_FixResourceCategoryComputeImages'
)
BEGIN
    INSERT INTO [cost].[__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20260814160000_FixResourceCategoryComputeImages', N'8.0.30');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260814180000_FixCategoryCodeMissingRules'
)
BEGIN
    -- View: cost.vw_ResourceCategoryCost
    -- Centralized classification for Module 4 resource dashboards.
    -- Maps raw FOCUS cost rows into business-friendly resource categories,
    -- network/app subcategories, and cost nature buckets.
    --
    -- Classification priority order:
    --   1. Azure portal display names (how ResourceType is stored in FOCUS CSV exports)
    --   2. ARM resource type paths (forward-compatibility for future FOCUS versions)
    --   3. ServiceCategory / ServiceName fallbacks
    --
    -- Executed via dynamic SQL so CREATE OR ALTER survives EF idempotent scripts.
    EXEC(N'
    CREATE OR ALTER VIEW cost.vw_ResourceCategoryCost AS
    SELECT
        cf.CostFactId,
        cf.ChargePeriodStart,
        cf.ChargePeriodEnd,
        cf.BillingPeriod,
        cf.SubscriptionId,
        cf.SubscriptionName,
        cf.BillingCurrency,
        cf.ResourceGroup,
        cf.ResourceId,
        cf.ResourceName,
        cf.ResourceType,
        cf.ServiceCategory,
        cf.ServiceName,
        cf.ChargeDescription,
        cf.BilledCost,
        cf.EffectiveCost,
        cf.Tag_Application,
        cf.Tag_CostCenter,
        cf.Tag_Environment,
        cf.Tag_Owner,
        CASE
            -- Display names (primary: Azure FOCUS CSV exports store portal display name in ResourceType)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''web app'', ''function app'', ''app service web app'') THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'') THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized IN (''recovery services vault'', ''backup vault'') THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized IN (''storage account'', ''snapshot'') THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''reservation%'' OR norm.ResourceTypeNormalized LIKE ''capacity reservation%'' THEN ''Reservation''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image'', ''vm image version'', ''virtual machine image'', ''shared image gallery image'', ''shared image gallery version'') THEN ''Other''
            WHEN norm.ResourceTypeNormalized IN (''bastion'', ''private endpoint'', ''public ip address'', ''private dns zone'', ''public ip prefix'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''network watcher'', ''virtual network'', ''load balancer'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''application gateway'', ''network interface'', ''network security group'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''nat gateway'', ''vpn gateway'', ''expressroute circuit'', ''traffic manager profile'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''firewall'', ''firewall policy'', ''dns zone'', ''route table'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''virtual network gateway'', ''connection'', ''relay'', ''api management service'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''machine - azure arc'', ''azure arc enabled server'') THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door%'' THEN ''Network''
            -- ARM paths (fallback for future FOCUS spec versions)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/capacityreservationgroups%'' THEN ''Reservation''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/galleries/%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/images%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/%'' THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''virtual machines licenses'') THEN ''VirtualMachine''
            WHEN norm.ServiceNameNormalized LIKE ''%virtual machines%'' THEN ''VirtualMachine''
            WHEN norm.ServiceCategoryNormalized = ''sql database'' THEN ''SqlServer''
            WHEN norm.ServiceNameNormalized LIKE ''%sql database%'' THEN ''SqlServer''
            WHEN norm.ServiceCategoryNormalized = ''azure app service'' THEN ''Application''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''Application''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network''
            WHEN norm.ServiceCategoryNormalized LIKE ''%reservation%'' THEN ''Reservation''
            WHEN norm.ServiceNameNormalized LIKE ''%reservation%'' THEN ''Reservation''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            ELSE ''Other''
        END AS CategoryCode,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''web app'', ''function app'', ''app service web app'') THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'') THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized IN (''recovery services vault'', ''backup vault'') THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized IN (''storage account'', ''snapshot'') THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''reservation%'' OR norm.ResourceTypeNormalized LIKE ''capacity reservation%'' THEN ''Reservations''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image'', ''vm image version'', ''virtual machine image'', ''shared image gallery image'', ''shared image gallery version'') THEN ''Other''
            WHEN norm.ResourceTypeNormalized IN (''bastion'', ''private endpoint'', ''public ip address'', ''private dns zone'', ''public ip prefix'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''network watcher'', ''virtual network'', ''load balancer'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''application gateway'', ''network interface'', ''network security group'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''nat gateway'', ''vpn gateway'', ''expressroute circuit'', ''traffic manager profile'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''firewall'', ''firewall policy'', ''dns zone'', ''route table'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''virtual network gateway'', ''connection'', ''relay'', ''api management service'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''machine - azure arc'', ''azure arc enabled server'') THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door%'' THEN ''Network''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/capacityreservationgroups%'' THEN ''Reservations''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/galleries/%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/images%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/%'' THEN ''Network''
            -- ServiceCategory / ServiceName fallbacks
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''virtual machines licenses'') THEN ''Virtual machines''
            WHEN norm.ServiceNameNormalized LIKE ''%virtual machines%'' THEN ''Virtual machines''
            WHEN norm.ServiceCategoryNormalized = ''sql database'' THEN ''SQL servers''
            WHEN norm.ServiceNameNormalized LIKE ''%sql database%'' THEN ''SQL servers''
            WHEN norm.ServiceCategoryNormalized = ''azure app service'' THEN ''Application''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''Application''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network''
            WHEN norm.ServiceCategoryNormalized LIKE ''%reservation%'' THEN ''Reservations''
            WHEN norm.ServiceNameNormalized LIKE ''%reservation%'' THEN ''Reservations''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            ELSE ''Other''
        END AS CategoryLabel,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''DeploymentSlot''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''AppServicePlan''
            WHEN norm.ResourceTypeNormalized = ''web app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''function app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''app service web app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''sql database'' THEN ''SqlDatabase''
            WHEN norm.ResourceTypeNormalized = ''sql managed instance'' THEN ''ManagedInstance''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized = ''recovery services vault'' THEN ''RecoveryServicesVault''
            WHEN norm.ResourceTypeNormalized = ''backup vault'' THEN ''BackupVault''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''RestorePointCollection''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''ManagedDisk''
            WHEN norm.ResourceTypeNormalized = ''storage account'' THEN ''StorageAccount''
            WHEN norm.ResourceTypeNormalized = ''snapshot'' THEN ''Snapshot''
            WHEN norm.ResourceTypeNormalized = ''capacity reservation'' THEN ''CapacityReservation''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image version'') THEN ''VirtualMachineImage''
            WHEN norm.ResourceTypeNormalized = ''bastion'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized = ''private endpoint'' THEN ''PrivateEndpoint''
            WHEN norm.ResourceTypeNormalized = ''public ip address'' THEN ''PublicIpAddress''
            WHEN norm.ResourceTypeNormalized = ''private dns zone'' THEN ''PrivateDnsZone''
            WHEN norm.ResourceTypeNormalized = ''public ip prefix'' THEN ''PublicIpPrefix''
            WHEN norm.ResourceTypeNormalized = ''network watcher'' THEN ''NetworkWatcher''
            WHEN norm.ResourceTypeNormalized = ''virtual network'' THEN ''VirtualNetwork''
            WHEN norm.ResourceTypeNormalized = ''load balancer'' THEN ''LoadBalancer''
            WHEN norm.ResourceTypeNormalized = ''application gateway'' THEN ''ApplicationGateway''
            WHEN norm.ResourceTypeNormalized = ''network interface'' THEN ''NetworkInterface''
            WHEN norm.ResourceTypeNormalized = ''network security group'' THEN ''NetworkSecurityGroup''
            WHEN norm.ResourceTypeNormalized = ''nat gateway'' THEN ''NatGateway''
            WHEN norm.ResourceTypeNormalized = ''vpn gateway'' THEN ''VpnGateway''
            WHEN norm.ResourceTypeNormalized = ''expressroute circuit'' THEN ''ExpressRouteCircuit''
            WHEN norm.ResourceTypeNormalized = ''traffic manager profile'' THEN ''TrafficManagerProfile''
            WHEN norm.ResourceTypeNormalized = ''firewall'' THEN ''Firewall''
            WHEN norm.ResourceTypeNormalized = ''firewall policy'' THEN ''FirewallPolicy''
            WHEN norm.ResourceTypeNormalized = ''dns zone'' THEN ''DnsZone''
            WHEN norm.ResourceTypeNormalized = ''route table'' THEN ''RouteTable''
            WHEN norm.ResourceTypeNormalized = ''front door waf policy'' THEN ''FrontDoorWafPolicy''
            WHEN norm.ResourceTypeNormalized = ''virtual network gateway'' THEN ''VirtualNetworkGateway''
            WHEN norm.ResourceTypeNormalized = ''connection'' THEN ''Connection''
            WHEN norm.ResourceTypeNormalized = ''relay'' THEN ''Relay''
            WHEN norm.ResourceTypeNormalized = ''api management service'' THEN ''ApiManagementService''
            WHEN norm.ResourceTypeNormalized = ''machine - azure arc'' THEN ''HybridVirtualMachine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''LogAnalyticsWorkspace''
            WHEN norm.ResourceTypeNormalized LIKE ''front door%'' THEN ''FrontDoor''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door and cdn%'' THEN ''FrontDoor''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''DeploymentSlot''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''AppServicePlan''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/bastionhosts%'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoorwebapplicationfirewallpolicies%'' THEN ''FrontDoorWafPolicy''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoors%'' THEN ''FrontDoor''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkwatchers%'' THEN ''NetworkWatcher''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privateendpoints%'' THEN ''PrivateEndpoint''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/publicipaddresses%'' THEN ''PublicIpAddress''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privatednszones%'' THEN ''PrivateDnsZone''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/applicationgateways%'' THEN ''ApplicationGateway''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/loadbalancers%'' THEN ''LoadBalancer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkinterfaces%'' THEN ''NetworkInterface''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/virtualnetworks%'' THEN ''VirtualNetwork''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''VirtualMachineScaleSet''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''HybridVirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SqlVirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SqlDatabase''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''ManagedInstance''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''RecoveryServicesVault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''BackupVault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''RestorePointCollection''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''StorageAccount''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''ManagedDisk''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''VirtualMachine''
            WHEN norm.ServiceNameNormalized LIKE ''%front door%'' THEN ''FrontDoor''
            WHEN norm.ServiceNameNormalized LIKE ''%bastion%'' THEN ''Bastion''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''AppService''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''NetworkService''
            ELSE ''Other''
        END AS SubcategoryCode,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''Virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''App Service deployment slot''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''App Service plan''
            WHEN norm.ResourceTypeNormalized = ''web app'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized = ''function app'' THEN ''Function app''
            WHEN norm.ResourceTypeNormalized = ''app service web app'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized = ''sql database'' THEN ''SQL database''
            WHEN norm.ResourceTypeNormalized = ''sql managed instance'' THEN ''Managed instance''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SQL server''
            WHEN norm.ResourceTypeNormalized = ''recovery services vault'' THEN ''Recovery Services vault''
            WHEN norm.ResourceTypeNormalized = ''backup vault'' THEN ''Backup vault''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Restore point collection''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Managed disk''
            WHEN norm.ResourceTypeNormalized = ''storage account'' THEN ''Storage account''
            WHEN norm.ResourceTypeNormalized = ''snapshot'' THEN ''Snapshot''
            WHEN norm.ResourceTypeNormalized = ''capacity reservation'' THEN ''Capacity reservation''
            WHEN norm.ResourceTypeNormalized = ''image'' THEN ''VM image''
            WHEN norm.ResourceTypeNormalized = ''vm image version'' THEN ''VM image version''
            WHEN norm.ResourceTypeNormalized = ''bastion'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized = ''private endpoint'' THEN ''Private endpoint''
            WHEN norm.ResourceTypeNormalized = ''public ip address'' THEN ''Public IP address''
            WHEN norm.ResourceTypeNormalized = ''private dns zone'' THEN ''Private DNS zone''
            WHEN norm.ResourceTypeNormalized = ''public ip prefix'' THEN ''Public IP prefix''
            WHEN norm.ResourceTypeNormalized = ''network watcher'' THEN ''Network watcher''
            WHEN norm.ResourceTypeNormalized = ''virtual network'' THEN ''Virtual network''
            WHEN norm.ResourceTypeNormalized = ''load balancer'' THEN ''Load balancer''
            WHEN norm.ResourceTypeNormalized = ''application gateway'' THEN ''Application gateway''
            WHEN norm.ResourceTypeNormalized = ''network interface'' THEN ''Network interface''
            WHEN norm.ResourceTypeNormalized = ''network security group'' THEN ''Network security group''
            WHEN norm.ResourceTypeNormalized = ''nat gateway'' THEN ''NAT gateway''
            WHEN norm.ResourceTypeNormalized = ''vpn gateway'' THEN ''VPN gateway''
            WHEN norm.ResourceTypeNormalized = ''expressroute circuit'' THEN ''ExpressRoute circuit''
            WHEN norm.ResourceTypeNormalized = ''traffic manager profile'' THEN ''Traffic Manager profile''
            WHEN norm.ResourceTypeNormalized = ''firewall'' THEN ''Firewall''
            WHEN norm.ResourceTypeNormalized = ''firewall policy'' THEN ''Firewall policy''
            WHEN norm.ResourceTypeNormalized = ''dns zone'' THEN ''DNS zone''
            WHEN norm.ResourceTypeNormalized = ''route table'' THEN ''Route table''
            WHEN norm.ResourceTypeNormalized = ''front door waf policy'' THEN ''Front Door WAF policy''
            WHEN norm.ResourceTypeNormalized = ''virtual network gateway'' THEN ''Virtual network gateway''
            WHEN norm.ResourceTypeNormalized = ''connection'' THEN ''Connection''
            WHEN norm.ResourceTypeNormalized = ''relay'' THEN ''Relay''
            WHEN norm.ResourceTypeNormalized = ''api management service'' THEN ''API Management service''
            WHEN norm.ResourceTypeNormalized = ''machine - azure arc'' THEN ''Azure Arc machine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Log Analytics workspace''
            WHEN norm.ResourceTypeNormalized LIKE ''front door%'' THEN ''Front Door''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door and cdn%'' THEN ''Front Door''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''App Service deployment slot''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''App Service plan''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/bastionhosts%'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoorwebapplicationfirewallpolicies%'' THEN ''Front Door WAF policy''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoors%'' THEN ''Front Door''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkwatchers%'' THEN ''Network watcher''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privateendpoints%'' THEN ''Private endpoint''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/publicipaddresses%'' THEN ''Public IP address''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privatednszones%'' THEN ''Private DNS zone''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/applicationgateways%'' THEN ''Application gateway''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/loadbalancers%'' THEN ''Load balancer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkinterfaces%'' THEN ''Network interface''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/virtualnetworks%'' THEN ''Virtual network''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''Virtual machine scale set''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''Hybrid virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SQL virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SQL database''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''Managed instance''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SQL server''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Recovery Services vault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup vault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Restore point collection''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage account''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Managed disk''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''Virtual machine''
            WHEN norm.ServiceNameNormalized LIKE ''%front door%'' THEN ''Front Door''
            WHEN norm.ServiceNameNormalized LIKE ''%bastion%'' THEN ''Bastion''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''App Service''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup service''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage service''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network service''
            ELSE ''Other''
        END AS SubcategoryLabel,
        CASE
            WHEN norm.ServiceCategoryNormalized = ''backup''
                OR norm.ServiceNameNormalized LIKE ''%backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%protected instance%''
                OR norm.ChargeDescriptionNormalized LIKE ''%pitr backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%archive%''
                THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'')
                OR norm.ChargeDescriptionNormalized LIKE ''%data transfer%''
                OR norm.ChargeDescriptionNormalized LIKE ''%ingress%''
                OR norm.ChargeDescriptionNormalized LIKE ''%egress%''
                THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''storage''
                OR norm.ChargeDescriptionNormalized LIKE ''%data stored%''
                OR norm.ChargeDescriptionNormalized LIKE ''%disk%''
                OR norm.ChargeDescriptionNormalized LIKE ''%snapshot%''
                OR norm.ChargeDescriptionNormalized LIKE ''%operations%''
                OR norm.ChargeDescriptionNormalized LIKE ''%io%''
                THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines licenses'', ''microsoft defender for cloud'')
                OR norm.ServiceNameNormalized LIKE ''%licenses%''
                OR norm.ServiceNameNormalized LIKE ''%license%''
                OR norm.ServiceNameNormalized LIKE ''%defender%''
                OR norm.ServiceNameNormalized LIKE ''%windows server%''
                THEN ''License''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''sql database'', ''azure app service'')
                OR norm.ResourceTypeNormalized = ''virtual machine''
                OR norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'')
                OR norm.ResourceTypeNormalized LIKE ''sql server%''
                OR norm.ResourceTypeNormalized IN (''app service plan'', ''web app'', ''function app'')
                OR norm.ResourceTypeNormalized LIKE ''app service deployment slot%''
                OR norm.ServiceNameNormalized LIKE ''%virtual machines%''
                OR norm.ServiceNameNormalized LIKE ''%sql database%''
                OR norm.ServiceNameNormalized LIKE ''%app service%''
                THEN ''Compute''
            ELSE ''Other''
        END AS CostNatureCode,
        CASE
            WHEN norm.ServiceCategoryNormalized = ''backup''
                OR norm.ServiceNameNormalized LIKE ''%backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%protected instance%''
                OR norm.ChargeDescriptionNormalized LIKE ''%pitr backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%archive%''
                THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'')
                OR norm.ChargeDescriptionNormalized LIKE ''%data transfer%''
                OR norm.ChargeDescriptionNormalized LIKE ''%ingress%''
                OR norm.ChargeDescriptionNormalized LIKE ''%egress%''
                THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''storage''
                OR norm.ChargeDescriptionNormalized LIKE ''%data stored%''
                OR norm.ChargeDescriptionNormalized LIKE ''%disk%''
                OR norm.ChargeDescriptionNormalized LIKE ''%snapshot%''
                OR norm.ChargeDescriptionNormalized LIKE ''%operations%''
                OR norm.ChargeDescriptionNormalized LIKE ''%io%''
                THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines licenses'', ''microsoft defender for cloud'')
                OR norm.ServiceNameNormalized LIKE ''%licenses%''
                OR norm.ServiceNameNormalized LIKE ''%license%''
                OR norm.ServiceNameNormalized LIKE ''%defender%''
                OR norm.ServiceNameNormalized LIKE ''%windows server%''
                THEN ''License''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''sql database'', ''azure app service'')
                OR norm.ResourceTypeNormalized = ''virtual machine''
                OR norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'')
                OR norm.ResourceTypeNormalized LIKE ''sql server%''
                OR norm.ResourceTypeNormalized IN (''app service plan'', ''web app'', ''function app'')
                OR norm.ResourceTypeNormalized LIKE ''app service deployment slot%''
                OR norm.ServiceNameNormalized LIKE ''%virtual machines%''
                OR norm.ServiceNameNormalized LIKE ''%sql database%''
                OR norm.ServiceNameNormalized LIKE ''%app service%''
                THEN ''Compute''
            ELSE ''Other''
        END AS CostNatureLabel
    FROM cost.CostFact AS cf
    CROSS APPLY (
        SELECT
            LOWER(ISNULL(cf.ResourceType, N'''')) AS ResourceTypeNormalized,
            LOWER(ISNULL(cf.ServiceCategory, N'''')) AS ServiceCategoryNormalized,
            LOWER(ISNULL(cf.ServiceName, N'''')) AS ServiceNameNormalized,
            LOWER(ISNULL(cf.ChargeDescription, N'''')) AS ChargeDescriptionNormalized
    ) AS norm;
    ');
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260814180000_FixCategoryCodeMissingRules'
)
BEGIN
    INSERT INTO [cost].[__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20260814180000_FixCategoryCodeMissingRules', N'8.0.30');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260819172532_AddAzureInventory'
)
BEGIN
    CREATE TABLE [cost].[AzureInventory] (
        [ResourceId] nvarchar(1024) NOT NULL,
        [SubscriptionId] nvarchar(256) NULL,
        [SubscriptionName] nvarchar(256) NULL,
        [ResourceGroup] nvarchar(256) NULL,
        [ResourceName] nvarchar(512) NULL,
        [ResourceType] nvarchar(256) NULL,
        [Location] nvarchar(128) NULL,
        [Sku] nvarchar(256) NULL,
        [VCpuCount] int NULL,
        [MemoryGB] int NULL,
        [LicenseType] nvarchar(128) NULL,
        [HybridBenefitEnabled] bit NOT NULL,
        [OperatingSystem] nvarchar(128) NULL,
        [SqlEdition] nvarchar(128) NULL,
        [SqlServiceTier] nvarchar(128) NULL,
        [LastInventoryDateUtc] datetime2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_AzureInventory] PRIMARY KEY ([ResourceId])
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260819172532_AddAzureInventory'
)
BEGIN
    CREATE INDEX [IX_AzureInventory_HybridBenefitEnabled] ON [cost].[AzureInventory] ([HybridBenefitEnabled]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260819172532_AddAzureInventory'
)
BEGIN
    CREATE INDEX [IX_AzureInventory_LastInventoryDateUtc] ON [cost].[AzureInventory] ([LastInventoryDateUtc]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260819172532_AddAzureInventory'
)
BEGIN
    CREATE INDEX [IX_AzureInventory_ResourceType] ON [cost].[AzureInventory] ([ResourceType]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260819172532_AddAzureInventory'
)
BEGIN
    CREATE INDEX [IX_AzureInventory_Subscription] ON [cost].[AzureInventory] ([SubscriptionId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260819172532_AddAzureInventory'
)
BEGIN
    INSERT INTO [cost].[__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20260819172532_AddAzureInventory', N'8.0.30');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260819185430_AddVmResourceIdToAzureInventory'
)
BEGIN
    ALTER TABLE [cost].[AzureInventory] ADD [VmResourceId] nvarchar(1024) NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260819185430_AddVmResourceIdToAzureInventory'
)
BEGIN
    CREATE INDEX [IX_AzureInventory_VmResourceId] ON [cost].[AzureInventory] ([VmResourceId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260819185430_AddVmResourceIdToAzureInventory'
)
BEGIN
    INSERT INTO [cost].[__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20260819185430_AddVmResourceIdToAzureInventory', N'8.0.30');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260819200237_AddAzureRetailPriceSnapshot'
)
BEGIN
    CREATE TABLE [cost].[AzureRetailPrice] (
        [RetailPriceId] bigint NOT NULL IDENTITY,
        [SnapshotDateUtc] datetime2(3) NOT NULL,
        [EffectiveStartDate] datetime2(3) NULL,
        [CurrencyCode] nvarchar(16) NOT NULL DEFAULT N'USD',
        [ServiceFamily] nvarchar(128) NULL,
        [ServiceName] nvarchar(256) NULL,
        [Type] nvarchar(64) NULL,
        [ArmRegionName] nvarchar(128) NULL,
        [ArmSkuName] nvarchar(256) NULL,
        [ProductName] nvarchar(512) NULL,
        [MeterName] nvarchar(512) NULL,
        [UnitOfMeasure] nvarchar(128) NULL,
        [UnitPrice] decimal(18,8) NOT NULL,
        [RetailPrice] decimal(18,8) NOT NULL,
        [IsPrimaryMeterRegion] bit NOT NULL,
        CONSTRAINT [PK_AzureRetailPrice] PRIMARY KEY ([RetailPriceId])
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260819200237_AddAzureRetailPriceSnapshot'
)
BEGIN
    CREATE INDEX [IX_AzureRetailPrice_RegionSku] ON [cost].[AzureRetailPrice] ([ArmRegionName], [ArmSkuName]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260819200237_AddAzureRetailPriceSnapshot'
)
BEGIN
    CREATE INDEX [IX_AzureRetailPrice_SnapshotDateUtc] ON [cost].[AzureRetailPrice] ([SnapshotDateUtc]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260819200237_AddAzureRetailPriceSnapshot'
)
BEGIN
    CREATE INDEX [IX_AzureRetailPrice_TypeCurrency] ON [cost].[AzureRetailPrice] ([Type], [CurrencyCode]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260819200237_AddAzureRetailPriceSnapshot'
)
BEGIN
    INSERT INTO [cost].[__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20260819200237_AddAzureRetailPriceSnapshot', N'8.0.30');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    ALTER TABLE [cost].[Focus_Staging] ADD [CommitmentDiscountQuantity] nvarchar(64) NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    ALTER TABLE [cost].[Focus_Staging] ADD [CommitmentDiscountStatus] nvarchar(32) NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    ALTER TABLE [cost].[Focus_Staging] ADD [CommitmentDiscountUnit] nvarchar(64) NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    ALTER TABLE [cost].[Focus_Staging] ADD [PricingCategory] nvarchar(64) NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    ALTER TABLE [cost].[Focus_Staging] ADD [SkuId] nvarchar(256) NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    ALTER TABLE [cost].[Focus_Staging] ADD [SkuPriceId] nvarchar(256) NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    ALTER TABLE [cost].[CostFact] ADD [CommitmentDiscountName] nvarchar(256) NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    ALTER TABLE [cost].[CostFact] ADD [CommitmentDiscountQuantity] decimal(38,10) NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    ALTER TABLE [cost].[CostFact] ADD [CommitmentDiscountStatus] nvarchar(32) NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    ALTER TABLE [cost].[CostFact] ADD [CommitmentDiscountUnit] nvarchar(64) NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    ALTER TABLE [cost].[CostFact] ADD [PricingCategory] nvarchar(64) NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    ALTER TABLE [cost].[CostFact] ADD [SkuId] nvarchar(256) NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    ALTER TABLE [cost].[CostFact] ADD [SkuPriceId] nvarchar(256) NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    CREATE TABLE [cost].[AzureCommitment] (
        [CommitmentId] nvarchar(128) NOT NULL,
        [CommitmentArmId] nvarchar(512) NOT NULL,
        [BenefitKind] nvarchar(32) NOT NULL,
        [CommitmentOrderId] nvarchar(128) NULL,
        [CommitmentName] nvarchar(256) NULL,
        [SkuName] nvarchar(256) NULL,
        [ReservedResourceType] nvarchar(128) NULL,
        [RegionId] nvarchar(128) NULL,
        [RegionName] nvarchar(128) NULL,
        [Quantity] int NULL,
        [CommitmentAmount] decimal(38,10) NULL,
        [CommitmentGrain] nvarchar(32) NULL,
        [CommitmentCurrency] nvarchar(16) NULL,
        [Term] nvarchar(16) NULL,
        [BillingPlan] nvarchar(32) NULL,
        [AppliedScopeType] nvarchar(64) NULL,
        [InstanceFlexibility] nvarchar(16) NULL,
        [ProvisioningState] nvarchar(64) NULL,
        [DisplayProvisioningState] nvarchar(64) NULL,
        [Archived] bit NOT NULL,
        [PurchaseDateUtc] datetime2(3) NULL,
        [EffectiveDateUtc] datetime2(3) NULL,
        [ExpiryDateUtc] datetime2(3) NULL,
        [Renew] bit NOT NULL,
        [RenewSourceArmId] nvarchar(512) NULL,
        [RenewDestinationArmId] nvarchar(512) NULL,
        [Utilization1DPercent] decimal(9,4) NULL,
        [Utilization7DPercent] decimal(9,4) NULL,
        [Utilization30DPercent] decimal(9,4) NULL,
        [UtilizationTrend] nvarchar(32) NULL,
        [LastSyncUtc] datetime2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT [PK_AzureCommitment] PRIMARY KEY ([CommitmentId])
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    CREATE INDEX [IX_CostFact_Commitment] ON [cost].[CostFact] ([CommitmentDiscountId], [ChargePeriodStart]) INCLUDE ([ResourceId], [EffectiveCost], [ListCost], [CommitmentDiscountStatus]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    CREATE INDEX [IX_AzureCommitment_BenefitKind] ON [cost].[AzureCommitment] ([BenefitKind]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    CREATE INDEX [IX_AzureCommitment_ExpiryDateUtc] ON [cost].[AzureCommitment] ([ExpiryDateUtc]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    CREATE UNIQUE INDEX [UX_AzureCommitment_ArmId] ON [cost].[AzureCommitment] ([CommitmentArmId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    -- Procedure: cost.usp_MergeStagingToFact
    -- MERGE idempotente do staging (texto) para a fato (tipada).
    -- - Converte tipos com TRY_CONVERT (tolerante a locale/decimal).
    -- - Extrai ResourceGroup e tags.
    -- - Dedupe via RowHash (SHA-256), garantindo idempotencia.
    -- NOTA: CREATE/ALTER PROCEDURE deve ser a primeira instrucao de um batch T-SQL.
    -- Como este script e embarcado via migrationBuilder.Sql() e o EF Core envolve
    -- cada operacao num bloco IF/BEGIN...END ao gerar o script idempotente
    -- (dotnet ef migrations script --idempotent), a instrucao CREATE OR ALTER e
    -- executada dentro de SQL dinamico (EXEC) para nao violar essa regra.
    EXEC(N'
    CREATE OR ALTER PROCEDURE cost.usp_MergeStagingToFact
        @SourceBlobPath NVARCHAR(1024) = NULL
    AS
    BEGIN
        SET NOCOUNT ON;

        DECLARE @CurrentManifestRunId NVARCHAR(200);

        IF @SourceBlobPath IS NOT NULL
        BEGIN
            SELECT @CurrentManifestRunId = il.ManifestRunId
            FROM cost.IngestionLog il
            WHERE il.BlobPath = @SourceBlobPath;
        END;

        ;WITH src_raw AS
        (
            SELECT
                TRY_CONVERT(DATE, LEFT(s.ChargePeriodStart, 10))          AS ChargePeriodStart,
                TRY_CONVERT(DATE, LEFT(s.ChargePeriodEnd, 10))            AS ChargePeriodEnd,
                CONVERT(CHAR(6), TRY_CONVERT(DATE, LEFT(s.BillingPeriodStart,10)), 112) AS BillingPeriod,

                s.ProviderName                                            AS ProviderName,
                s.SubAccountId                                            AS SubscriptionId,
                s.SubAccountName                                          AS SubscriptionName,
                cost.fn_ExtractResourceGroup(s.ResourceId)               AS ResourceGroup,
                s.ResourceId, s.ResourceName, s.ResourceType,

                s.ServiceCategory, s.ServiceName,
                s.ChargeCategory, s.ChargeDescription,
                s.RegionId, s.RegionName,

                TRY_CONVERT(DECIMAL(38,10), s.BilledCost)                AS BilledCost,
                TRY_CONVERT(DECIMAL(38,10), s.EffectiveCost)             AS EffectiveCost,
                TRY_CONVERT(DECIMAL(38,10), s.ListCost)                  AS ListCost,
                TRY_CONVERT(DECIMAL(38,10), s.ContractedCost)            AS ContractedCost,
                s.BillingCurrency,

                TRY_CONVERT(DECIMAL(38,10), s.PricingQuantity)           AS PricingQuantity,
                s.PricingUnit,

                s.CommitmentDiscountId, s.CommitmentDiscountName,
                s.CommitmentDiscountType, s.CommitmentDiscountCategory,
                s.CommitmentDiscountStatus,
                TRY_CONVERT(DECIMAL(38,10), s.CommitmentDiscountQuantity)  AS CommitmentDiscountQuantity,
                s.CommitmentDiscountUnit,

                s.SkuId, s.SkuPriceId, s.PricingCategory,

                JSON_VALUE(s.Tags, ''$.Environment'')                     AS Tag_Environment,
                JSON_VALUE(s.Tags, ''$.Application'')                     AS Tag_Application,
                JSON_VALUE(s.Tags, ''$.CostCenter'')                      AS Tag_CostCenter,
                JSON_VALUE(s.Tags, ''$.Owner'')                           AS Tag_Owner,
                s.Tags                                                   AS TagsJson,

                s.SourceBlobPath,
                HASHBYTES(''SHA2_256'',
                    CONCAT(
                        ISNULL(s.ChargePeriodStart,''''), ''|'',
                        ISNULL(s.ResourceId,''''), ''|'',
                        ISNULL(s.ChargeDescription,''''), ''|'',
                        ISNULL(s.ServiceName,''''), ''|'',
                        ISNULL(s.BilledCost,''''), ''|'',
                        ISNULL(s.EffectiveCost,''''), ''|'',
                        ISNULL(s.PricingQuantity,'''')
                    )
                )                                                        AS RowHash
            FROM cost.Focus_Staging s
            WHERE (@SourceBlobPath IS NULL OR s.SourceBlobPath = @SourceBlobPath)
        ),
        src_dedup AS
        (
            -- Evita duplicidade dentro do mesmo lote de staging: mesmo RowHash pode
            -- aparecer mais de uma vez no export e causar violacao de UX_CostFact_RowHash.
            SELECT *
            FROM
            (
                SELECT
                    r.*,
                    ROW_NUMBER() OVER (PARTITION BY r.RowHash ORDER BY (SELECT 1)) AS rn
                FROM src_raw r
            ) d
            WHERE d.rn = 1
        )
        SELECT
            ChargePeriodStart,
            ChargePeriodEnd,
            BillingPeriod,
            ProviderName,
            SubscriptionId,
            SubscriptionName,
            ResourceGroup,
            ResourceId,
            ResourceName,
            ResourceType,
            ServiceCategory,
            ServiceName,
            ChargeCategory,
            ChargeDescription,
            RegionId,
            RegionName,
            BilledCost,
            EffectiveCost,
            ListCost,
            ContractedCost,
            BillingCurrency,
            PricingQuantity,
            PricingUnit,
            CommitmentDiscountId,
            CommitmentDiscountName,
            CommitmentDiscountType,
            CommitmentDiscountCategory,
            CommitmentDiscountStatus,
            CommitmentDiscountQuantity,
            CommitmentDiscountUnit,
            SkuId,
            SkuPriceId,
            PricingCategory,
            Tag_Environment,
            Tag_Application,
            Tag_CostCenter,
            Tag_Owner,
            TagsJson,
            SourceBlobPath,
            RowHash
        INTO #src
        FROM src_dedup;

        -- Azure FOCUS MonthToDate exports with OverwritePreviousReport replace the
        -- previous snapshot for the same subscription and billing period. Keep rows
        -- from the current manifest run (multi-part manifests share ManifestRunId)
        -- and remove only older runs for the same logical period.
        DELETE tgt
        FROM cost.CostFact tgt
        INNER JOIN (
            SELECT DISTINCT
                s.SubscriptionId,
                s.BillingPeriod
            FROM #src s
            WHERE s.SubscriptionId IS NOT NULL
              AND s.BillingPeriod IS NOT NULL
        ) scope
            ON scope.SubscriptionId = tgt.SubscriptionId
           AND scope.BillingPeriod = tgt.BillingPeriod
        LEFT JOIN cost.IngestionLog existing_run
            ON existing_run.BlobPath = tgt.SourceBlobPath
        WHERE @SourceBlobPath IS NOT NULL
          AND (
                @CurrentManifestRunId IS NULL
                OR ISNULL(existing_run.ManifestRunId, '''') <> @CurrentManifestRunId
          );

        MERGE cost.CostFact AS tgt
        USING #src AS src ON tgt.RowHash = src.RowHash
        WHEN NOT MATCHED BY TARGET THEN
            INSERT (ChargePeriodStart, ChargePeriodEnd, BillingPeriod,
                    ProviderName,
                    SubscriptionId, SubscriptionName, ResourceGroup,
                    ResourceId, ResourceName, ResourceType,
                    ServiceCategory, ServiceName, ChargeCategory, ChargeDescription,
                    RegionId, RegionName,
                    BilledCost, EffectiveCost, ListCost, ContractedCost, BillingCurrency,
                    PricingQuantity, PricingUnit,
                    CommitmentDiscountId, CommitmentDiscountName,
                    CommitmentDiscountType, CommitmentDiscountCategory,
                    CommitmentDiscountStatus, CommitmentDiscountQuantity, CommitmentDiscountUnit,
                    SkuId, SkuPriceId, PricingCategory,
                    Tag_Environment, Tag_Application, Tag_CostCenter, Tag_Owner, TagsJson,
                    SourceBlobPath, RowHash)
            VALUES (src.ChargePeriodStart, src.ChargePeriodEnd, src.BillingPeriod,
                    src.ProviderName,
                    src.SubscriptionId, src.SubscriptionName, src.ResourceGroup,
                    src.ResourceId, src.ResourceName, src.ResourceType,
                    src.ServiceCategory, src.ServiceName, src.ChargeCategory, src.ChargeDescription,
                    src.RegionId, src.RegionName,
                    src.BilledCost, src.EffectiveCost, src.ListCost, src.ContractedCost, src.BillingCurrency,
                    src.PricingQuantity, src.PricingUnit,
                    src.CommitmentDiscountId, src.CommitmentDiscountName,
                    src.CommitmentDiscountType, src.CommitmentDiscountCategory,
                    src.CommitmentDiscountStatus, src.CommitmentDiscountQuantity, src.CommitmentDiscountUnit,
                    src.SkuId, src.SkuPriceId, src.PricingCategory,
                    src.Tag_Environment, src.Tag_Application, src.Tag_CostCenter, src.Tag_Owner, src.TagsJson,
                    src.SourceBlobPath, src.RowHash);

        IF @SourceBlobPath IS NOT NULL
            DELETE FROM cost.Focus_Staging WHERE SourceBlobPath = @SourceBlobPath;

        DROP TABLE #src;
    END
    ');

END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    -- View: cost.vw_CommitmentCoverage
    -- Modulo 7 - relaciona cada Reservation / Savings Plan com os recursos que
    -- efetivamente consumiram o beneficio, no grao diario.
    --
    -- Origem: FOCUS ja entrega CommitmentDiscountId + ResourceId por dia; o
    -- CommitmentDiscountStatus separa a parcela utilizada da ociosa. Os metadados
    -- da reserva (SKU contratada, termo, vencimento) vem de cost.AzureCommitment.
    --
    -- CommitmentDiscountStatus pode vir nulo em exports FOCUS mais antigos; nesse
    -- caso as linhas com commitment sao tratadas como utilizadas.
    --
    -- Executed via dynamic SQL so CREATE OR ALTER survives EF idempotent scripts.
    EXEC(N'
    CREATE OR ALTER VIEW cost.vw_CommitmentCoverage AS
    SELECT
        cf.CostFactId,
        cf.ChargePeriodStart,
        cf.BillingPeriod,
        cf.CommitmentDiscountId                                   AS CommitmentArmId,
        COALESCE(ac.CommitmentName, cf.CommitmentDiscountName)    AS CommitmentName,
        ac.CommitmentId,
        COALESCE(ac.BenefitKind, cf.CommitmentDiscountType)       AS BenefitKind,
        cf.CommitmentDiscountCategory                             AS CommitmentCategory,
        ac.SkuName                                                AS ReservedSku,
        ac.RegionName                                             AS ReservedRegionName,
        ac.Term,
        ac.ExpiryDateUtc,
        ac.Renew,
        ac.InstanceFlexibility,
        ac.Utilization30DPercent,

        cf.SubscriptionId,
        cf.SubscriptionName,
        cf.ResourceGroup,
        cf.ResourceId,
        cf.ResourceName,
        cf.ResourceType,
        cf.RegionName,
        inv.Sku                                                   AS ResourceSku,
        inv.VCpuCount,
        inv.MemoryGB,

        cf.BillingCurrency,
        cf.EffectiveCost,
        cf.ListCost,
        ISNULL(cf.ListCost, 0) - ISNULL(cf.EffectiveCost, 0)      AS SavingsVsList,
        cf.CommitmentDiscountQuantity,
        cf.CommitmentDiscountUnit,
        cf.PricingQuantity,
        -- Varias VMs dividem a mesma reserva no mesmo dia, entao a unidade de
        -- consumo e hora normalizada e nao dia.
        COALESCE(cf.CommitmentDiscountQuantity, cf.PricingQuantity, 0) AS ReservedQuantityUsed,

        CASE
            WHEN ac.SkuName IS NULL OR inv.Sku IS NULL THEN ''Unknown''
            WHEN LOWER(ac.SkuName) = LOWER(inv.Sku) THEN ''Exact Match''
            ELSE ''Flexibility''
        END AS CoverageType
    FROM cost.CostFact cf
    LEFT JOIN cost.AzureCommitment ac
        ON LOWER(ac.CommitmentArmId) = LOWER(cf.CommitmentDiscountId)
    LEFT JOIN cost.AzureInventory inv
        ON LOWER(inv.ResourceId) = LOWER(cf.ResourceId)
    WHERE cf.CommitmentDiscountId IS NOT NULL
      AND (cf.CommitmentDiscountStatus IS NULL OR cf.CommitmentDiscountStatus <> ''Unused'')
      AND cf.ResourceId IS NOT NULL;
    ');

END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    -- View: cost.vw_CommitmentUtilization
    -- Modulo 7 - consolida por commitment e periodo de faturamento o custo
    -- efetivamente utilizado versus a parcela ociosa (CommitmentDiscountStatus
    -- = Unused no FOCUS), que e o indicador de desperdicio da reserva.
    --
    -- Linhas ChargeCategory = 'Purchase' ficam de fora: representam a compra da
    -- reserva (nao o consumo) e carregam apenas o id do reservationOrder, sem o
    -- segmento /reservations/{id}, entao nunca correlacionam com um recurso.
    --
    -- Executed via dynamic SQL so CREATE OR ALTER survives EF idempotent scripts.
    EXEC(N'
    CREATE OR ALTER VIEW cost.vw_CommitmentUtilization AS
    SELECT
        cf.CommitmentDiscountId                                    AS CommitmentArmId,
        cf.BillingPeriod,
        MAX(cf.CommitmentDiscountName)                             AS CommitmentName,
        MAX(cf.CommitmentDiscountType)                             AS CommitmentDiscountType,
        MAX(cf.CommitmentDiscountCategory)                         AS CommitmentCategory,
        MAX(cf.BillingCurrency)                                    AS BillingCurrency,

        SUM(CASE WHEN cf.CommitmentDiscountStatus = ''Unused'' THEN 0 ELSE ISNULL(cf.EffectiveCost, 0) END) AS UsedCost,
        SUM(CASE WHEN cf.CommitmentDiscountStatus = ''Unused'' THEN ISNULL(cf.EffectiveCost, 0) ELSE 0 END) AS UnusedCost,
        SUM(ISNULL(cf.EffectiveCost, 0))                           AS TotalCost,
        SUM(CASE WHEN cf.CommitmentDiscountStatus = ''Unused'' THEN 0 ELSE ISNULL(cf.ListCost, 0) - ISNULL(cf.EffectiveCost, 0) END) AS SavingsVsList,

        COUNT(DISTINCT CASE WHEN cf.CommitmentDiscountStatus = ''Unused'' THEN NULL ELSE cf.ResourceId END) AS ResourcesCovered,
        MIN(cf.ChargePeriodStart)                                  AS FirstSeen,
        MAX(cf.ChargePeriodStart)                                  AS LastSeen
    FROM cost.CostFact cf
    WHERE cf.CommitmentDiscountId IS NOT NULL
      AND (cf.ChargeCategory IS NULL OR cf.ChargeCategory <> ''Purchase'')
    GROUP BY cf.CommitmentDiscountId, cf.BillingPeriod;
    ');

END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    -- View: cost.vw_UncoveredComputeResources
    -- Modulo 7 - maquinas virtuais com custo on-demand que nao receberam nenhum
    -- desconto de commitment no periodo. Base do widget "VMs elegiveis sem RI".
    --
    -- Reaproveita a classificacao de categoria ja centralizada em
    -- cost.vw_ResourceCategoryCost para nao duplicar as regras de ResourceType.
    --
    -- Executed via dynamic SQL so CREATE OR ALTER survives EF idempotent scripts.
    EXEC(N'
    CREATE OR ALTER VIEW cost.vw_UncoveredComputeResources AS
    WITH vm_costs AS
    (
        SELECT
            rc.BillingPeriod,
            rc.SubscriptionId,
            rc.SubscriptionName,
            rc.ResourceGroup,
            rc.ResourceId,
            rc.ResourceName,
            rc.BillingCurrency,
            cf.CommitmentDiscountId,
            cf.EffectiveCost,
            cf.ListCost,
            cf.PricingQuantity,
            cf.ChargePeriodStart
        FROM cost.vw_ResourceCategoryCost rc
        INNER JOIN cost.CostFact cf
            ON cf.CostFactId = rc.CostFactId
        WHERE rc.CategoryCode = ''VirtualMachine''
          AND rc.ResourceId IS NOT NULL
    )
    SELECT
        v.BillingPeriod,
        v.SubscriptionId,
        v.SubscriptionName,
        v.ResourceGroup,
        v.ResourceId,
        MAX(v.ResourceName)                                        AS ResourceName,
        MAX(v.BillingCurrency)                                     AS BillingCurrency,
        MAX(inv.Sku)                                               AS Sku,
        MAX(inv.Location)                                          AS Location,
        MAX(inv.VCpuCount)                                         AS VCpuCount,
        MAX(inv.MemoryGB)                                          AS MemoryGB,
        MAX(inv.OperatingSystem)                                   AS OperatingSystem,

        SUM(ISNULL(v.EffectiveCost, 0))                            AS OnDemandCost,
        SUM(ISNULL(v.ListCost, 0))                                 AS ListCost,
        SUM(ISNULL(v.PricingQuantity, 0))                          AS BilledQuantity,
        COUNT(DISTINCT v.ChargePeriodStart)                        AS BilledDays
    FROM vm_costs v
    LEFT JOIN cost.AzureInventory inv
        ON LOWER(inv.ResourceId) = LOWER(v.ResourceId)
    GROUP BY v.BillingPeriod, v.SubscriptionId, v.SubscriptionName, v.ResourceGroup, v.ResourceId
    HAVING MAX(CASE WHEN v.CommitmentDiscountId IS NOT NULL THEN 1 ELSE 0 END) = 0
       AND SUM(ISNULL(v.EffectiveCost, 0)) > 0;
    ');

END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns'
)
BEGIN
    INSERT INTO [cost].[__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20260901125542_AddAzureCommitmentAndFocusCommitmentColumns', N'8.0.30');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901134520_ExcludePurchaseRowsFromCommitmentUtilization'
)
BEGIN
    -- View: cost.vw_CommitmentUtilization
    -- Modulo 7 - consolida por commitment e periodo de faturamento o custo
    -- efetivamente utilizado versus a parcela ociosa (CommitmentDiscountStatus
    -- = Unused no FOCUS), que e o indicador de desperdicio da reserva.
    --
    -- Linhas ChargeCategory = 'Purchase' ficam de fora: representam a compra da
    -- reserva (nao o consumo) e carregam apenas o id do reservationOrder, sem o
    -- segmento /reservations/{id}, entao nunca correlacionam com um recurso.
    --
    -- Executed via dynamic SQL so CREATE OR ALTER survives EF idempotent scripts.
    EXEC(N'
    CREATE OR ALTER VIEW cost.vw_CommitmentUtilization AS
    SELECT
        cf.CommitmentDiscountId                                    AS CommitmentArmId,
        cf.BillingPeriod,
        MAX(cf.CommitmentDiscountName)                             AS CommitmentName,
        MAX(cf.CommitmentDiscountType)                             AS CommitmentDiscountType,
        MAX(cf.CommitmentDiscountCategory)                         AS CommitmentCategory,
        MAX(cf.BillingCurrency)                                    AS BillingCurrency,

        SUM(CASE WHEN cf.CommitmentDiscountStatus = ''Unused'' THEN 0 ELSE ISNULL(cf.EffectiveCost, 0) END) AS UsedCost,
        SUM(CASE WHEN cf.CommitmentDiscountStatus = ''Unused'' THEN ISNULL(cf.EffectiveCost, 0) ELSE 0 END) AS UnusedCost,
        SUM(ISNULL(cf.EffectiveCost, 0))                           AS TotalCost,
        SUM(CASE WHEN cf.CommitmentDiscountStatus = ''Unused'' THEN 0 ELSE ISNULL(cf.ListCost, 0) - ISNULL(cf.EffectiveCost, 0) END) AS SavingsVsList,

        COUNT(DISTINCT CASE WHEN cf.CommitmentDiscountStatus = ''Unused'' THEN NULL ELSE cf.ResourceId END) AS ResourcesCovered,
        MIN(cf.ChargePeriodStart)                                  AS FirstSeen,
        MAX(cf.ChargePeriodStart)                                  AS LastSeen
    FROM cost.CostFact cf
    WHERE cf.CommitmentDiscountId IS NOT NULL
      AND (cf.ChargeCategory IS NULL OR cf.ChargeCategory <> ''Purchase'')
    GROUP BY cf.CommitmentDiscountId, cf.BillingPeriod;
    ');

END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901134520_ExcludePurchaseRowsFromCommitmentUtilization'
)
BEGIN
    INSERT INTO [cost].[__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20260901134520_ExcludePurchaseRowsFromCommitmentUtilization', N'8.0.30');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901161430_AddReservedQuantityToCommitmentCoverage'
)
BEGIN
    -- View: cost.vw_CommitmentCoverage
    -- Modulo 7 - relaciona cada Reservation / Savings Plan com os recursos que
    -- efetivamente consumiram o beneficio, no grao diario.
    --
    -- Origem: FOCUS ja entrega CommitmentDiscountId + ResourceId por dia; o
    -- CommitmentDiscountStatus separa a parcela utilizada da ociosa. Os metadados
    -- da reserva (SKU contratada, termo, vencimento) vem de cost.AzureCommitment.
    --
    -- CommitmentDiscountStatus pode vir nulo em exports FOCUS mais antigos; nesse
    -- caso as linhas com commitment sao tratadas como utilizadas.
    --
    -- Executed via dynamic SQL so CREATE OR ALTER survives EF idempotent scripts.
    EXEC(N'
    CREATE OR ALTER VIEW cost.vw_CommitmentCoverage AS
    SELECT
        cf.CostFactId,
        cf.ChargePeriodStart,
        cf.BillingPeriod,
        cf.CommitmentDiscountId                                   AS CommitmentArmId,
        COALESCE(ac.CommitmentName, cf.CommitmentDiscountName)    AS CommitmentName,
        ac.CommitmentId,
        COALESCE(ac.BenefitKind, cf.CommitmentDiscountType)       AS BenefitKind,
        cf.CommitmentDiscountCategory                             AS CommitmentCategory,
        ac.SkuName                                                AS ReservedSku,
        ac.RegionName                                             AS ReservedRegionName,
        ac.Term,
        ac.ExpiryDateUtc,
        ac.Renew,
        ac.InstanceFlexibility,
        ac.Utilization30DPercent,

        cf.SubscriptionId,
        cf.SubscriptionName,
        cf.ResourceGroup,
        cf.ResourceId,
        cf.ResourceName,
        cf.ResourceType,
        cf.RegionName,
        inv.Sku                                                   AS ResourceSku,
        inv.VCpuCount,
        inv.MemoryGB,

        cf.BillingCurrency,
        cf.EffectiveCost,
        cf.ListCost,
        ISNULL(cf.ListCost, 0) - ISNULL(cf.EffectiveCost, 0)      AS SavingsVsList,
        cf.CommitmentDiscountQuantity,
        cf.CommitmentDiscountUnit,
        cf.PricingQuantity,
        -- Varias VMs dividem a mesma reserva no mesmo dia, entao a unidade de
        -- consumo e hora normalizada e nao dia.
        COALESCE(cf.CommitmentDiscountQuantity, cf.PricingQuantity, 0) AS ReservedQuantityUsed,

        CASE
            WHEN ac.SkuName IS NULL OR inv.Sku IS NULL THEN ''Unknown''
            WHEN LOWER(ac.SkuName) = LOWER(inv.Sku) THEN ''Exact Match''
            ELSE ''Flexibility''
        END AS CoverageType
    FROM cost.CostFact cf
    LEFT JOIN cost.AzureCommitment ac
        ON LOWER(ac.CommitmentArmId) = LOWER(cf.CommitmentDiscountId)
    LEFT JOIN cost.AzureInventory inv
        ON LOWER(inv.ResourceId) = LOWER(cf.ResourceId)
    WHERE cf.CommitmentDiscountId IS NOT NULL
      AND (cf.CommitmentDiscountStatus IS NULL OR cf.CommitmentDiscountStatus <> ''Unused'')
      AND cf.ResourceId IS NOT NULL;
    ');

END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901161430_AddReservedQuantityToCommitmentCoverage'
)
BEGIN
    INSERT INTO [cost].[__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20260901161430_AddReservedQuantityToCommitmentCoverage', N'8.0.30');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901175126_FixResourceCategoryReservationsAndVmScope'
)
BEGIN
    -- View: cost.vw_ResourceCategoryCost
    -- Centralized classification for Module 4 resource dashboards.
    -- Maps raw FOCUS cost rows into business-friendly resource categories,
    -- network/app subcategories, and cost nature buckets.
    --
    -- Classification priority order:
    --   1. Azure portal display names (how ResourceType is stored in FOCUS CSV exports)
    --   2. ARM resource type paths (forward-compatibility for future FOCUS versions)
    --   3. ServiceCategory / ServiceName fallbacks
    --
    -- Executed via dynamic SQL so CREATE OR ALTER survives EF idempotent scripts.
    EXEC(N'
    CREATE OR ALTER VIEW cost.vw_ResourceCategoryCost AS
    SELECT
        cf.CostFactId,
        cf.ChargePeriodStart,
        cf.ChargePeriodEnd,
        cf.BillingPeriod,
        cf.SubscriptionId,
        cf.SubscriptionName,
        cf.BillingCurrency,
        cf.ResourceGroup,
        cf.ResourceId,
        cf.ResourceName,
        cf.ResourceType,
        cf.ServiceCategory,
        cf.ServiceName,
        cf.ChargeDescription,
        cf.BilledCost,
        cf.EffectiveCost,
        cf.Tag_Application,
        cf.Tag_CostCenter,
        cf.Tag_Environment,
        cf.Tag_Owner,
        CASE
            -- Display names (primary: Azure FOCUS CSV exports store portal display name in ResourceType)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''web app'', ''function app'', ''app service web app'') THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'') THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized IN (''recovery services vault'', ''backup vault'') THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized IN (''storage account'', ''snapshot'') THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''reservation%'' OR norm.ResourceTypeNormalized LIKE ''capacity reservation%'' THEN ''Reservation''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image'', ''vm image version'', ''virtual machine image'', ''shared image gallery image'', ''shared image gallery version'') THEN ''Other''
            WHEN norm.ResourceTypeNormalized IN (''bastion'', ''private endpoint'', ''public ip address'', ''private dns zone'', ''public ip prefix'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''network watcher'', ''virtual network'', ''load balancer'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''application gateway'', ''network interface'', ''network security group'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''nat gateway'', ''vpn gateway'', ''expressroute circuit'', ''traffic manager profile'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''firewall'', ''firewall policy'', ''dns zone'', ''route table'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''virtual network gateway'', ''connection'', ''relay'', ''api management service'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''machine - azure arc'', ''azure arc enabled server'') THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door%'' THEN ''Network''
            -- ARM paths (fallback for future FOCUS spec versions)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/capacityreservationgroups%'' THEN ''Reservation''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/galleries/%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/images%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/%'' THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''virtual machines licenses'') THEN ''VirtualMachine''
            WHEN norm.ServiceNameNormalized LIKE ''%virtual machines%'' THEN ''VirtualMachine''
            WHEN norm.ServiceCategoryNormalized = ''sql database'' THEN ''SqlServer''
            WHEN norm.ServiceNameNormalized LIKE ''%sql database%'' THEN ''SqlServer''
            WHEN norm.ServiceCategoryNormalized = ''azure app service'' THEN ''Application''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''Application''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network''
            WHEN norm.ServiceCategoryNormalized LIKE ''%reservation%'' THEN ''Reservation''
            WHEN norm.ServiceNameNormalized LIKE ''%reservation%'' THEN ''Reservation''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            ELSE ''Other''
        END AS CategoryCode,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''web app'', ''function app'', ''app service web app'') THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'') THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized IN (''recovery services vault'', ''backup vault'') THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized IN (''storage account'', ''snapshot'') THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''reservation%'' OR norm.ResourceTypeNormalized LIKE ''capacity reservation%'' THEN ''Reservations''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image'', ''vm image version'', ''virtual machine image'', ''shared image gallery image'', ''shared image gallery version'') THEN ''Other''
            WHEN norm.ResourceTypeNormalized IN (''bastion'', ''private endpoint'', ''public ip address'', ''private dns zone'', ''public ip prefix'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''network watcher'', ''virtual network'', ''load balancer'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''application gateway'', ''network interface'', ''network security group'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''nat gateway'', ''vpn gateway'', ''expressroute circuit'', ''traffic manager profile'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''firewall'', ''firewall policy'', ''dns zone'', ''route table'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''virtual network gateway'', ''connection'', ''relay'', ''api management service'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''machine - azure arc'', ''azure arc enabled server'') THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door%'' THEN ''Network''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/capacityreservationgroups%'' THEN ''Reservations''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/galleries/%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/images%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/%'' THEN ''Network''
            -- ServiceCategory / ServiceName fallbacks
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''virtual machines licenses'') THEN ''Virtual machines''
            WHEN norm.ServiceNameNormalized LIKE ''%virtual machines%'' THEN ''Virtual machines''
            WHEN norm.ServiceCategoryNormalized = ''sql database'' THEN ''SQL servers''
            WHEN norm.ServiceNameNormalized LIKE ''%sql database%'' THEN ''SQL servers''
            WHEN norm.ServiceCategoryNormalized = ''azure app service'' THEN ''Application''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''Application''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network''
            WHEN norm.ServiceCategoryNormalized LIKE ''%reservation%'' THEN ''Reservations''
            WHEN norm.ServiceNameNormalized LIKE ''%reservation%'' THEN ''Reservations''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            ELSE ''Other''
        END AS CategoryLabel,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''DeploymentSlot''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''AppServicePlan''
            WHEN norm.ResourceTypeNormalized = ''web app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''function app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''app service web app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''sql database'' THEN ''SqlDatabase''
            WHEN norm.ResourceTypeNormalized = ''sql managed instance'' THEN ''ManagedInstance''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized = ''recovery services vault'' THEN ''RecoveryServicesVault''
            WHEN norm.ResourceTypeNormalized = ''backup vault'' THEN ''BackupVault''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''RestorePointCollection''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''ManagedDisk''
            WHEN norm.ResourceTypeNormalized = ''storage account'' THEN ''StorageAccount''
            WHEN norm.ResourceTypeNormalized = ''snapshot'' THEN ''Snapshot''
            WHEN norm.ResourceTypeNormalized = ''capacity reservation'' THEN ''CapacityReservation''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image version'') THEN ''VirtualMachineImage''
            WHEN norm.ResourceTypeNormalized = ''bastion'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized = ''private endpoint'' THEN ''PrivateEndpoint''
            WHEN norm.ResourceTypeNormalized = ''public ip address'' THEN ''PublicIpAddress''
            WHEN norm.ResourceTypeNormalized = ''private dns zone'' THEN ''PrivateDnsZone''
            WHEN norm.ResourceTypeNormalized = ''public ip prefix'' THEN ''PublicIpPrefix''
            WHEN norm.ResourceTypeNormalized = ''network watcher'' THEN ''NetworkWatcher''
            WHEN norm.ResourceTypeNormalized = ''virtual network'' THEN ''VirtualNetwork''
            WHEN norm.ResourceTypeNormalized = ''load balancer'' THEN ''LoadBalancer''
            WHEN norm.ResourceTypeNormalized = ''application gateway'' THEN ''ApplicationGateway''
            WHEN norm.ResourceTypeNormalized = ''network interface'' THEN ''NetworkInterface''
            WHEN norm.ResourceTypeNormalized = ''network security group'' THEN ''NetworkSecurityGroup''
            WHEN norm.ResourceTypeNormalized = ''nat gateway'' THEN ''NatGateway''
            WHEN norm.ResourceTypeNormalized = ''vpn gateway'' THEN ''VpnGateway''
            WHEN norm.ResourceTypeNormalized = ''expressroute circuit'' THEN ''ExpressRouteCircuit''
            WHEN norm.ResourceTypeNormalized = ''traffic manager profile'' THEN ''TrafficManagerProfile''
            WHEN norm.ResourceTypeNormalized = ''firewall'' THEN ''Firewall''
            WHEN norm.ResourceTypeNormalized = ''firewall policy'' THEN ''FirewallPolicy''
            WHEN norm.ResourceTypeNormalized = ''dns zone'' THEN ''DnsZone''
            WHEN norm.ResourceTypeNormalized = ''route table'' THEN ''RouteTable''
            WHEN norm.ResourceTypeNormalized = ''front door waf policy'' THEN ''FrontDoorWafPolicy''
            WHEN norm.ResourceTypeNormalized = ''virtual network gateway'' THEN ''VirtualNetworkGateway''
            WHEN norm.ResourceTypeNormalized = ''connection'' THEN ''Connection''
            WHEN norm.ResourceTypeNormalized = ''relay'' THEN ''Relay''
            WHEN norm.ResourceTypeNormalized = ''api management service'' THEN ''ApiManagementService''
            WHEN norm.ResourceTypeNormalized = ''machine - azure arc'' THEN ''HybridVirtualMachine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''LogAnalyticsWorkspace''
            WHEN norm.ResourceTypeNormalized LIKE ''front door%'' THEN ''FrontDoor''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door and cdn%'' THEN ''FrontDoor''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''DeploymentSlot''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''AppServicePlan''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/bastionhosts%'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoorwebapplicationfirewallpolicies%'' THEN ''FrontDoorWafPolicy''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoors%'' THEN ''FrontDoor''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkwatchers%'' THEN ''NetworkWatcher''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privateendpoints%'' THEN ''PrivateEndpoint''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/publicipaddresses%'' THEN ''PublicIpAddress''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privatednszones%'' THEN ''PrivateDnsZone''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/applicationgateways%'' THEN ''ApplicationGateway''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/loadbalancers%'' THEN ''LoadBalancer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkinterfaces%'' THEN ''NetworkInterface''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/virtualnetworks%'' THEN ''VirtualNetwork''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''VirtualMachineScaleSet''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''HybridVirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SqlVirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SqlDatabase''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''ManagedInstance''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''RecoveryServicesVault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''BackupVault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''RestorePointCollection''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''StorageAccount''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''ManagedDisk''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''VirtualMachine''
            WHEN norm.ServiceNameNormalized LIKE ''%front door%'' THEN ''FrontDoor''
            WHEN norm.ServiceNameNormalized LIKE ''%bastion%'' THEN ''Bastion''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''AppService''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''NetworkService''
            ELSE ''Other''
        END AS SubcategoryCode,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''Virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''App Service deployment slot''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''App Service plan''
            WHEN norm.ResourceTypeNormalized = ''web app'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized = ''function app'' THEN ''Function app''
            WHEN norm.ResourceTypeNormalized = ''app service web app'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized = ''sql database'' THEN ''SQL database''
            WHEN norm.ResourceTypeNormalized = ''sql managed instance'' THEN ''Managed instance''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SQL server''
            WHEN norm.ResourceTypeNormalized = ''recovery services vault'' THEN ''Recovery Services vault''
            WHEN norm.ResourceTypeNormalized = ''backup vault'' THEN ''Backup vault''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Restore point collection''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Managed disk''
            WHEN norm.ResourceTypeNormalized = ''storage account'' THEN ''Storage account''
            WHEN norm.ResourceTypeNormalized = ''snapshot'' THEN ''Snapshot''
            WHEN norm.ResourceTypeNormalized = ''capacity reservation'' THEN ''Capacity reservation''
            WHEN norm.ResourceTypeNormalized = ''image'' THEN ''VM image''
            WHEN norm.ResourceTypeNormalized = ''vm image version'' THEN ''VM image version''
            WHEN norm.ResourceTypeNormalized = ''bastion'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized = ''private endpoint'' THEN ''Private endpoint''
            WHEN norm.ResourceTypeNormalized = ''public ip address'' THEN ''Public IP address''
            WHEN norm.ResourceTypeNormalized = ''private dns zone'' THEN ''Private DNS zone''
            WHEN norm.ResourceTypeNormalized = ''public ip prefix'' THEN ''Public IP prefix''
            WHEN norm.ResourceTypeNormalized = ''network watcher'' THEN ''Network watcher''
            WHEN norm.ResourceTypeNormalized = ''virtual network'' THEN ''Virtual network''
            WHEN norm.ResourceTypeNormalized = ''load balancer'' THEN ''Load balancer''
            WHEN norm.ResourceTypeNormalized = ''application gateway'' THEN ''Application gateway''
            WHEN norm.ResourceTypeNormalized = ''network interface'' THEN ''Network interface''
            WHEN norm.ResourceTypeNormalized = ''network security group'' THEN ''Network security group''
            WHEN norm.ResourceTypeNormalized = ''nat gateway'' THEN ''NAT gateway''
            WHEN norm.ResourceTypeNormalized = ''vpn gateway'' THEN ''VPN gateway''
            WHEN norm.ResourceTypeNormalized = ''expressroute circuit'' THEN ''ExpressRoute circuit''
            WHEN norm.ResourceTypeNormalized = ''traffic manager profile'' THEN ''Traffic Manager profile''
            WHEN norm.ResourceTypeNormalized = ''firewall'' THEN ''Firewall''
            WHEN norm.ResourceTypeNormalized = ''firewall policy'' THEN ''Firewall policy''
            WHEN norm.ResourceTypeNormalized = ''dns zone'' THEN ''DNS zone''
            WHEN norm.ResourceTypeNormalized = ''route table'' THEN ''Route table''
            WHEN norm.ResourceTypeNormalized = ''front door waf policy'' THEN ''Front Door WAF policy''
            WHEN norm.ResourceTypeNormalized = ''virtual network gateway'' THEN ''Virtual network gateway''
            WHEN norm.ResourceTypeNormalized = ''connection'' THEN ''Connection''
            WHEN norm.ResourceTypeNormalized = ''relay'' THEN ''Relay''
            WHEN norm.ResourceTypeNormalized = ''api management service'' THEN ''API Management service''
            WHEN norm.ResourceTypeNormalized = ''machine - azure arc'' THEN ''Azure Arc machine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Log Analytics workspace''
            WHEN norm.ResourceTypeNormalized LIKE ''front door%'' THEN ''Front Door''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door and cdn%'' THEN ''Front Door''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''App Service deployment slot''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''App Service plan''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/bastionhosts%'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoorwebapplicationfirewallpolicies%'' THEN ''Front Door WAF policy''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoors%'' THEN ''Front Door''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkwatchers%'' THEN ''Network watcher''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privateendpoints%'' THEN ''Private endpoint''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/publicipaddresses%'' THEN ''Public IP address''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privatednszones%'' THEN ''Private DNS zone''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/applicationgateways%'' THEN ''Application gateway''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/loadbalancers%'' THEN ''Load balancer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkinterfaces%'' THEN ''Network interface''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/virtualnetworks%'' THEN ''Virtual network''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''Virtual machine scale set''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''Hybrid virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SQL virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SQL database''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''Managed instance''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SQL server''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Recovery Services vault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup vault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Restore point collection''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage account''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Managed disk''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''Virtual machine''
            WHEN norm.ServiceNameNormalized LIKE ''%front door%'' THEN ''Front Door''
            WHEN norm.ServiceNameNormalized LIKE ''%bastion%'' THEN ''Bastion''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''App Service''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup service''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage service''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network service''
            ELSE ''Other''
        END AS SubcategoryLabel,
        CASE
            WHEN norm.ServiceCategoryNormalized = ''backup''
                OR norm.ServiceNameNormalized LIKE ''%backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%protected instance%''
                OR norm.ChargeDescriptionNormalized LIKE ''%pitr backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%archive%''
                THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'')
                OR norm.ChargeDescriptionNormalized LIKE ''%data transfer%''
                OR norm.ChargeDescriptionNormalized LIKE ''%ingress%''
                OR norm.ChargeDescriptionNormalized LIKE ''%egress%''
                THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''storage''
                OR norm.ChargeDescriptionNormalized LIKE ''%data stored%''
                OR norm.ChargeDescriptionNormalized LIKE ''%disk%''
                OR norm.ChargeDescriptionNormalized LIKE ''%snapshot%''
                OR norm.ChargeDescriptionNormalized LIKE ''%operations%''
                OR norm.ChargeDescriptionNormalized LIKE ''%io%''
                THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines licenses'', ''microsoft defender for cloud'')
                OR norm.ServiceNameNormalized LIKE ''%licenses%''
                OR norm.ServiceNameNormalized LIKE ''%license%''
                OR norm.ServiceNameNormalized LIKE ''%defender%''
                OR norm.ServiceNameNormalized LIKE ''%windows server%''
                THEN ''License''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''sql database'', ''azure app service'')
                OR norm.ResourceTypeNormalized = ''virtual machine''
                OR norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'')
                OR norm.ResourceTypeNormalized LIKE ''sql server%''
                OR norm.ResourceTypeNormalized IN (''app service plan'', ''web app'', ''function app'')
                OR norm.ResourceTypeNormalized LIKE ''app service deployment slot%''
                OR norm.ServiceNameNormalized LIKE ''%virtual machines%''
                OR norm.ServiceNameNormalized LIKE ''%sql database%''
                OR norm.ServiceNameNormalized LIKE ''%app service%''
                THEN ''Compute''
            ELSE ''Other''
        END AS CostNatureCode,
        CASE
            WHEN norm.ServiceCategoryNormalized = ''backup''
                OR norm.ServiceNameNormalized LIKE ''%backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%protected instance%''
                OR norm.ChargeDescriptionNormalized LIKE ''%pitr backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%archive%''
                THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'')
                OR norm.ChargeDescriptionNormalized LIKE ''%data transfer%''
                OR norm.ChargeDescriptionNormalized LIKE ''%ingress%''
                OR norm.ChargeDescriptionNormalized LIKE ''%egress%''
                THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''storage''
                OR norm.ChargeDescriptionNormalized LIKE ''%data stored%''
                OR norm.ChargeDescriptionNormalized LIKE ''%disk%''
                OR norm.ChargeDescriptionNormalized LIKE ''%snapshot%''
                OR norm.ChargeDescriptionNormalized LIKE ''%operations%''
                OR norm.ChargeDescriptionNormalized LIKE ''%io%''
                THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines licenses'', ''microsoft defender for cloud'')
                OR norm.ServiceNameNormalized LIKE ''%licenses%''
                OR norm.ServiceNameNormalized LIKE ''%license%''
                OR norm.ServiceNameNormalized LIKE ''%defender%''
                OR norm.ServiceNameNormalized LIKE ''%windows server%''
                THEN ''License''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''sql database'', ''azure app service'')
                OR norm.ResourceTypeNormalized = ''virtual machine''
                OR norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'')
                OR norm.ResourceTypeNormalized LIKE ''sql server%''
                OR norm.ResourceTypeNormalized IN (''app service plan'', ''web app'', ''function app'')
                OR norm.ResourceTypeNormalized LIKE ''app service deployment slot%''
                OR norm.ServiceNameNormalized LIKE ''%virtual machines%''
                OR norm.ServiceNameNormalized LIKE ''%sql database%''
                OR norm.ServiceNameNormalized LIKE ''%app service%''
                THEN ''Compute''
            ELSE ''Other''
        END AS CostNatureLabel
    FROM cost.CostFact AS cf
    CROSS APPLY (
        SELECT
            LOWER(ISNULL(cf.ResourceType, N'''')) AS ResourceTypeNormalized,
            LOWER(ISNULL(cf.ServiceCategory, N'''')) AS ServiceCategoryNormalized,
            LOWER(ISNULL(cf.ServiceName, N'''')) AS ServiceNameNormalized,
            LOWER(ISNULL(cf.ChargeDescription, N'''')) AS ChargeDescriptionNormalized
    ) AS norm;
    ');
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901175126_FixResourceCategoryReservationsAndVmScope'
)
BEGIN
    INSERT INTO [cost].[__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20260901175126_FixResourceCategoryReservationsAndVmScope', N'8.0.30');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901193250_FinalizeResourceCategoryNetworkAndVmRules'
)
BEGIN
    -- View: cost.vw_ResourceCategoryCost
    -- Centralized classification for Module 4 resource dashboards.
    -- Maps raw FOCUS cost rows into business-friendly resource categories,
    -- network/app subcategories, and cost nature buckets.
    --
    -- Classification priority order:
    --   1. Azure portal display names (how ResourceType is stored in FOCUS CSV exports)
    --   2. ARM resource type paths (forward-compatibility for future FOCUS versions)
    --   3. ServiceCategory / ServiceName fallbacks
    --
    -- Executed via dynamic SQL so CREATE OR ALTER survives EF idempotent scripts.
    EXEC(N'
    CREATE OR ALTER VIEW cost.vw_ResourceCategoryCost AS
    SELECT
        cf.CostFactId,
        cf.ChargePeriodStart,
        cf.ChargePeriodEnd,
        cf.BillingPeriod,
        cf.SubscriptionId,
        cf.SubscriptionName,
        cf.BillingCurrency,
        cf.ResourceGroup,
        cf.ResourceId,
        cf.ResourceName,
        cf.ResourceType,
        cf.ServiceCategory,
        cf.ServiceName,
        cf.ChargeDescription,
        cf.BilledCost,
        cf.EffectiveCost,
        cf.Tag_Application,
        cf.Tag_CostCenter,
        cf.Tag_Environment,
        cf.Tag_Owner,
        CASE
            -- Display names (primary: Azure FOCUS CSV exports store portal display name in ResourceType)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''web app'', ''function app'', ''app service web app'') THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'') THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized IN (''recovery services vault'', ''backup vault'') THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized IN (''storage account'', ''snapshot'') THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''reservation%'' OR norm.ResourceTypeNormalized LIKE ''capacity reservation%'' THEN ''Reservation''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image'', ''vm image version'', ''virtual machine image'', ''shared image gallery image'', ''shared image gallery version'') THEN ''Other''
            WHEN norm.ResourceTypeNormalized IN (''bastion'', ''private endpoint'', ''public ip address'', ''private dns zone'', ''public ip prefix'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''network watcher'', ''virtual network'', ''load balancer'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''application gateway'', ''network interface'', ''network security group'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''nat gateway'', ''vpn gateway'', ''expressroute circuit'', ''traffic manager profile'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''firewall'', ''firewall policy'', ''dns zone'', ''route table'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''virtual network gateway'', ''connection'', ''relay'', ''api management service'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''machine - azure arc'', ''azure arc enabled server'') THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door%'' THEN ''Network''
            -- ARM paths (fallback for future FOCUS spec versions)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/capacityreservationgroups%'' THEN ''Reservation''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/galleries/%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/images%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/%'' THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''virtual machines licenses'') THEN ''VirtualMachine''
            WHEN norm.ServiceNameNormalized LIKE ''%virtual machines%'' THEN ''VirtualMachine''
            WHEN norm.ServiceCategoryNormalized = ''sql database'' THEN ''SqlServer''
            WHEN norm.ServiceNameNormalized LIKE ''%sql database%'' THEN ''SqlServer''
            WHEN norm.ServiceCategoryNormalized = ''azure app service'' THEN ''Application''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''Application''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network''
            WHEN norm.ServiceCategoryNormalized LIKE ''%reservation%'' THEN ''Reservation''
            WHEN norm.ServiceNameNormalized LIKE ''%reservation%'' THEN ''Reservation''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            ELSE ''Other''
        END AS CategoryCode,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''web app'', ''function app'', ''app service web app'') THEN ''Application''
            WHEN norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'') THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized IN (''recovery services vault'', ''backup vault'') THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized IN (''storage account'', ''snapshot'') THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''reservation%'' OR norm.ResourceTypeNormalized LIKE ''capacity reservation%'' THEN ''Reservations''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image'', ''vm image version'', ''virtual machine image'', ''shared image gallery image'', ''shared image gallery version'') THEN ''Other''
            WHEN norm.ResourceTypeNormalized IN (''bastion'', ''private endpoint'', ''public ip address'', ''private dns zone'', ''public ip prefix'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''network watcher'', ''virtual network'', ''load balancer'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''application gateway'', ''network interface'', ''network security group'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''nat gateway'', ''vpn gateway'', ''expressroute circuit'', ''traffic manager profile'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''firewall'', ''firewall policy'', ''dns zone'', ''route table'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''virtual network gateway'', ''connection'', ''relay'', ''api management service'') THEN ''Network''
            WHEN norm.ResourceTypeNormalized IN (''machine - azure arc'', ''azure arc enabled server'') THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door%'' THEN ''Network''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''Application''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''Virtual machines''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/capacityreservationgroups%'' THEN ''Reservations''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/galleries/%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/images%'' THEN ''Other''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SQL servers''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Backup''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Storage''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/%'' THEN ''Network''
            -- ServiceCategory / ServiceName fallbacks
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''virtual machines licenses'') THEN ''Virtual machines''
            WHEN norm.ServiceNameNormalized LIKE ''%virtual machines%'' THEN ''Virtual machines''
            WHEN norm.ServiceCategoryNormalized = ''sql database'' THEN ''SQL servers''
            WHEN norm.ServiceNameNormalized LIKE ''%sql database%'' THEN ''SQL servers''
            WHEN norm.ServiceCategoryNormalized = ''azure app service'' THEN ''Application''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''Application''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network''
            WHEN norm.ServiceCategoryNormalized LIKE ''%reservation%'' THEN ''Reservations''
            WHEN norm.ServiceNameNormalized LIKE ''%reservation%'' THEN ''Reservations''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            ELSE ''Other''
        END AS CategoryLabel,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''VirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''DeploymentSlot''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''AppServicePlan''
            WHEN norm.ResourceTypeNormalized = ''web app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''function app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''app service web app'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized = ''sql database'' THEN ''SqlDatabase''
            WHEN norm.ResourceTypeNormalized = ''sql managed instance'' THEN ''ManagedInstance''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized = ''recovery services vault'' THEN ''RecoveryServicesVault''
            WHEN norm.ResourceTypeNormalized = ''backup vault'' THEN ''BackupVault''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''RestorePointCollection''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''ManagedDisk''
            WHEN norm.ResourceTypeNormalized = ''storage account'' THEN ''StorageAccount''
            WHEN norm.ResourceTypeNormalized = ''snapshot'' THEN ''Snapshot''
            WHEN norm.ResourceTypeNormalized = ''capacity reservation'' THEN ''CapacityReservation''
            WHEN norm.ResourceTypeNormalized IN (''image'', ''vm image version'') THEN ''VirtualMachineImage''
            WHEN norm.ResourceTypeNormalized = ''bastion'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized = ''private endpoint'' THEN ''PrivateEndpoint''
            WHEN norm.ResourceTypeNormalized = ''public ip address'' THEN ''PublicIpAddress''
            WHEN norm.ResourceTypeNormalized = ''private dns zone'' THEN ''PrivateDnsZone''
            WHEN norm.ResourceTypeNormalized = ''public ip prefix'' THEN ''PublicIpPrefix''
            WHEN norm.ResourceTypeNormalized = ''network watcher'' THEN ''NetworkWatcher''
            WHEN norm.ResourceTypeNormalized = ''virtual network'' THEN ''VirtualNetwork''
            WHEN norm.ResourceTypeNormalized = ''load balancer'' THEN ''LoadBalancer''
            WHEN norm.ResourceTypeNormalized = ''application gateway'' THEN ''ApplicationGateway''
            WHEN norm.ResourceTypeNormalized = ''network interface'' THEN ''NetworkInterface''
            WHEN norm.ResourceTypeNormalized = ''network security group'' THEN ''NetworkSecurityGroup''
            WHEN norm.ResourceTypeNormalized = ''nat gateway'' THEN ''NatGateway''
            WHEN norm.ResourceTypeNormalized = ''vpn gateway'' THEN ''VpnGateway''
            WHEN norm.ResourceTypeNormalized = ''expressroute circuit'' THEN ''ExpressRouteCircuit''
            WHEN norm.ResourceTypeNormalized = ''traffic manager profile'' THEN ''TrafficManagerProfile''
            WHEN norm.ResourceTypeNormalized = ''firewall'' THEN ''Firewall''
            WHEN norm.ResourceTypeNormalized = ''firewall policy'' THEN ''FirewallPolicy''
            WHEN norm.ResourceTypeNormalized = ''dns zone'' THEN ''DnsZone''
            WHEN norm.ResourceTypeNormalized = ''route table'' THEN ''RouteTable''
            WHEN norm.ResourceTypeNormalized = ''front door waf policy'' THEN ''FrontDoorWafPolicy''
            WHEN norm.ResourceTypeNormalized = ''virtual network gateway'' THEN ''VirtualNetworkGateway''
            WHEN norm.ResourceTypeNormalized = ''connection'' THEN ''Connection''
            WHEN norm.ResourceTypeNormalized = ''relay'' THEN ''Relay''
            WHEN norm.ResourceTypeNormalized = ''api management service'' THEN ''ApiManagementService''
            WHEN norm.ResourceTypeNormalized = ''machine - azure arc'' THEN ''HybridVirtualMachine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''LogAnalyticsWorkspace''
            WHEN norm.ResourceTypeNormalized LIKE ''front door%'' THEN ''FrontDoor''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door and cdn%'' THEN ''FrontDoor''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''DeploymentSlot''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''WebApp''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''AppServicePlan''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/bastionhosts%'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoorwebapplicationfirewallpolicies%'' THEN ''FrontDoorWafPolicy''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoors%'' THEN ''FrontDoor''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkwatchers%'' THEN ''NetworkWatcher''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privateendpoints%'' THEN ''PrivateEndpoint''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/publicipaddresses%'' THEN ''PublicIpAddress''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privatednszones%'' THEN ''PrivateDnsZone''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/applicationgateways%'' THEN ''ApplicationGateway''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/loadbalancers%'' THEN ''LoadBalancer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkinterfaces%'' THEN ''NetworkInterface''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/virtualnetworks%'' THEN ''VirtualNetwork''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''VirtualMachineScaleSet''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''HybridVirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SqlVirtualMachine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SqlDatabase''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''ManagedInstance''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SqlServer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''RecoveryServicesVault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''BackupVault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''RestorePointCollection''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''StorageAccount''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''ManagedDisk''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''VirtualMachine''
            WHEN norm.ServiceNameNormalized LIKE ''%front door%'' THEN ''FrontDoor''
            WHEN norm.ServiceNameNormalized LIKE ''%bastion%'' THEN ''Bastion''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''AppService''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''NetworkService''
            ELSE ''Other''
        END AS SubcategoryCode,
        CASE
            -- Display names (primary)
            WHEN norm.ResourceTypeNormalized = ''virtual machine'' THEN ''Virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''app service deployment slot%'' THEN ''App Service deployment slot''
            WHEN norm.ResourceTypeNormalized = ''app service plan'' THEN ''App Service plan''
            WHEN norm.ResourceTypeNormalized = ''web app'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized = ''function app'' THEN ''Function app''
            WHEN norm.ResourceTypeNormalized = ''app service web app'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized = ''sql database'' THEN ''SQL database''
            WHEN norm.ResourceTypeNormalized = ''sql managed instance'' THEN ''Managed instance''
            WHEN norm.ResourceTypeNormalized LIKE ''sql server%'' THEN ''SQL server''
            WHEN norm.ResourceTypeNormalized = ''recovery services vault'' THEN ''Recovery Services vault''
            WHEN norm.ResourceTypeNormalized = ''backup vault'' THEN ''Backup vault''
            WHEN norm.ResourceTypeNormalized = ''restore point collection'' THEN ''Restore point collection''
            WHEN norm.ResourceTypeNormalized = ''disk'' THEN ''Managed disk''
            WHEN norm.ResourceTypeNormalized = ''storage account'' THEN ''Storage account''
            WHEN norm.ResourceTypeNormalized = ''snapshot'' THEN ''Snapshot''
            WHEN norm.ResourceTypeNormalized = ''capacity reservation'' THEN ''Capacity reservation''
            WHEN norm.ResourceTypeNormalized = ''image'' THEN ''VM image''
            WHEN norm.ResourceTypeNormalized = ''vm image version'' THEN ''VM image version''
            WHEN norm.ResourceTypeNormalized = ''bastion'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized = ''private endpoint'' THEN ''Private endpoint''
            WHEN norm.ResourceTypeNormalized = ''public ip address'' THEN ''Public IP address''
            WHEN norm.ResourceTypeNormalized = ''private dns zone'' THEN ''Private DNS zone''
            WHEN norm.ResourceTypeNormalized = ''public ip prefix'' THEN ''Public IP prefix''
            WHEN norm.ResourceTypeNormalized = ''network watcher'' THEN ''Network watcher''
            WHEN norm.ResourceTypeNormalized = ''virtual network'' THEN ''Virtual network''
            WHEN norm.ResourceTypeNormalized = ''load balancer'' THEN ''Load balancer''
            WHEN norm.ResourceTypeNormalized = ''application gateway'' THEN ''Application gateway''
            WHEN norm.ResourceTypeNormalized = ''network interface'' THEN ''Network interface''
            WHEN norm.ResourceTypeNormalized = ''network security group'' THEN ''Network security group''
            WHEN norm.ResourceTypeNormalized = ''nat gateway'' THEN ''NAT gateway''
            WHEN norm.ResourceTypeNormalized = ''vpn gateway'' THEN ''VPN gateway''
            WHEN norm.ResourceTypeNormalized = ''expressroute circuit'' THEN ''ExpressRoute circuit''
            WHEN norm.ResourceTypeNormalized = ''traffic manager profile'' THEN ''Traffic Manager profile''
            WHEN norm.ResourceTypeNormalized = ''firewall'' THEN ''Firewall''
            WHEN norm.ResourceTypeNormalized = ''firewall policy'' THEN ''Firewall policy''
            WHEN norm.ResourceTypeNormalized = ''dns zone'' THEN ''DNS zone''
            WHEN norm.ResourceTypeNormalized = ''route table'' THEN ''Route table''
            WHEN norm.ResourceTypeNormalized = ''front door waf policy'' THEN ''Front Door WAF policy''
            WHEN norm.ResourceTypeNormalized = ''virtual network gateway'' THEN ''Virtual network gateway''
            WHEN norm.ResourceTypeNormalized = ''connection'' THEN ''Connection''
            WHEN norm.ResourceTypeNormalized = ''relay'' THEN ''Relay''
            WHEN norm.ResourceTypeNormalized = ''api management service'' THEN ''API Management service''
            WHEN norm.ResourceTypeNormalized = ''machine - azure arc'' THEN ''Azure Arc machine''
            WHEN norm.ResourceTypeNormalized = ''log analytics workspace'' THEN ''Log Analytics workspace''
            WHEN norm.ResourceTypeNormalized LIKE ''front door%'' THEN ''Front Door''
            WHEN norm.ResourceTypeNormalized LIKE ''%front door and cdn%'' THEN ''Front Door''
            -- ARM paths (fallback)
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites/slots%'' THEN ''App Service deployment slot''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/sites%'' THEN ''Web app''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.web/serverfarms%'' THEN ''App Service plan''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/bastionhosts%'' THEN ''Bastion''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoorwebapplicationfirewallpolicies%'' THEN ''Front Door WAF policy''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/frontdoors%'' THEN ''Front Door''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkwatchers%'' THEN ''Network watcher''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privateendpoints%'' THEN ''Private endpoint''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/publicipaddresses%'' THEN ''Public IP address''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/privatednszones%'' THEN ''Private DNS zone''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/applicationgateways%'' THEN ''Application gateway''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/loadbalancers%'' THEN ''Load balancer''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/networkinterfaces%'' THEN ''Network interface''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.network/virtualnetworks%'' THEN ''Virtual network''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachinescalesets%'' THEN ''Virtual machine scale set''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.hybridcompute/machines%'' THEN ''Hybrid virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sqlvirtualmachine/sqlvirtualmachines%'' THEN ''SQL virtual machine''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers/databases%'' THEN ''SQL database''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/managedinstances%'' THEN ''Managed instance''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.sql/servers%'' THEN ''SQL server''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.recoveryservices/vaults%'' THEN ''Recovery Services vault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.dataprotection/backupvaults%'' THEN ''Backup vault''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/restorepointcollections%'' THEN ''Restore point collection''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.storage/storageaccounts%'' THEN ''Storage account''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/disks%'' THEN ''Managed disk''
            WHEN norm.ResourceTypeNormalized LIKE ''microsoft.compute/virtualmachines%'' THEN ''Virtual machine''
            WHEN norm.ServiceNameNormalized LIKE ''%front door%'' THEN ''Front Door''
            WHEN norm.ServiceNameNormalized LIKE ''%bastion%'' THEN ''Bastion''
            WHEN norm.ServiceNameNormalized LIKE ''%app service%'' THEN ''App Service''
            WHEN norm.ServiceCategoryNormalized = ''backup'' THEN ''Backup service''
            WHEN norm.ServiceCategoryNormalized = ''storage'' THEN ''Storage service''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'') THEN ''Network service''
            ELSE ''Other''
        END AS SubcategoryLabel,
        CASE
            WHEN norm.ServiceCategoryNormalized = ''backup''
                OR norm.ServiceNameNormalized LIKE ''%backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%protected instance%''
                OR norm.ChargeDescriptionNormalized LIKE ''%pitr backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%archive%''
                THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'')
                OR norm.ChargeDescriptionNormalized LIKE ''%data transfer%''
                OR norm.ChargeDescriptionNormalized LIKE ''%ingress%''
                OR norm.ChargeDescriptionNormalized LIKE ''%egress%''
                THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''storage''
                OR norm.ChargeDescriptionNormalized LIKE ''%data stored%''
                OR norm.ChargeDescriptionNormalized LIKE ''%disk%''
                OR norm.ChargeDescriptionNormalized LIKE ''%snapshot%''
                OR norm.ChargeDescriptionNormalized LIKE ''%operations%''
                OR norm.ChargeDescriptionNormalized LIKE ''%io%''
                THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines licenses'', ''microsoft defender for cloud'')
                OR norm.ServiceNameNormalized LIKE ''%licenses%''
                OR norm.ServiceNameNormalized LIKE ''%license%''
                OR norm.ServiceNameNormalized LIKE ''%defender%''
                OR norm.ServiceNameNormalized LIKE ''%windows server%''
                THEN ''License''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''sql database'', ''azure app service'')
                OR norm.ResourceTypeNormalized = ''virtual machine''
                OR norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'')
                OR norm.ResourceTypeNormalized LIKE ''sql server%''
                OR norm.ResourceTypeNormalized IN (''app service plan'', ''web app'', ''function app'')
                OR norm.ResourceTypeNormalized LIKE ''app service deployment slot%''
                OR norm.ServiceNameNormalized LIKE ''%virtual machines%''
                OR norm.ServiceNameNormalized LIKE ''%sql database%''
                OR norm.ServiceNameNormalized LIKE ''%app service%''
                THEN ''Compute''
            ELSE ''Other''
        END AS CostNatureCode,
        CASE
            WHEN norm.ServiceCategoryNormalized = ''backup''
                OR norm.ServiceNameNormalized LIKE ''%backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%protected instance%''
                OR norm.ChargeDescriptionNormalized LIKE ''%pitr backup%''
                OR norm.ChargeDescriptionNormalized LIKE ''%archive%''
                THEN ''Backup''
            WHEN norm.ServiceCategoryNormalized IN (''bandwidth'', ''virtual network'', ''dns'', ''azure bastion'')
                OR norm.ChargeDescriptionNormalized LIKE ''%data transfer%''
                OR norm.ChargeDescriptionNormalized LIKE ''%ingress%''
                OR norm.ChargeDescriptionNormalized LIKE ''%egress%''
                THEN ''Network''
            WHEN norm.ServiceCategoryNormalized = ''storage''
                OR norm.ChargeDescriptionNormalized LIKE ''%data stored%''
                OR norm.ChargeDescriptionNormalized LIKE ''%disk%''
                OR norm.ChargeDescriptionNormalized LIKE ''%snapshot%''
                OR norm.ChargeDescriptionNormalized LIKE ''%operations%''
                OR norm.ChargeDescriptionNormalized LIKE ''%io%''
                THEN ''Storage''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines licenses'', ''microsoft defender for cloud'')
                OR norm.ServiceNameNormalized LIKE ''%licenses%''
                OR norm.ServiceNameNormalized LIKE ''%license%''
                OR norm.ServiceNameNormalized LIKE ''%defender%''
                OR norm.ServiceNameNormalized LIKE ''%windows server%''
                THEN ''License''
            WHEN norm.ServiceCategoryNormalized IN (''virtual machines'', ''sql database'', ''azure app service'')
                OR norm.ResourceTypeNormalized = ''virtual machine''
                OR norm.ResourceTypeNormalized IN (''sql database'', ''sql managed instance'')
                OR norm.ResourceTypeNormalized LIKE ''sql server%''
                OR norm.ResourceTypeNormalized IN (''app service plan'', ''web app'', ''function app'')
                OR norm.ResourceTypeNormalized LIKE ''app service deployment slot%''
                OR norm.ServiceNameNormalized LIKE ''%virtual machines%''
                OR norm.ServiceNameNormalized LIKE ''%sql database%''
                OR norm.ServiceNameNormalized LIKE ''%app service%''
                THEN ''Compute''
            ELSE ''Other''
        END AS CostNatureLabel
    FROM cost.CostFact AS cf
    CROSS APPLY (
        SELECT
            LOWER(ISNULL(cf.ResourceType, N'''')) AS ResourceTypeNormalized,
            LOWER(ISNULL(cf.ServiceCategory, N'''')) AS ServiceCategoryNormalized,
            LOWER(ISNULL(cf.ServiceName, N'''')) AS ServiceNameNormalized,
            LOWER(ISNULL(cf.ChargeDescription, N'''')) AS ChargeDescriptionNormalized
    ) AS norm;
    ');
END;
GO

IF NOT EXISTS (
    SELECT * FROM [cost].[__EFMigrationsHistory]
    WHERE [MigrationId] = N'20260901193250_FinalizeResourceCategoryNetworkAndVmRules'
)
BEGIN
    INSERT INTO [cost].[__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20260901193250_FinalizeResourceCategoryNetworkAndVmRules', N'8.0.30');
END;
GO

COMMIT;
GO

