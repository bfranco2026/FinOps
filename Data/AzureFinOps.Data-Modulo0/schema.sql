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

                s.CommitmentDiscountId, s.CommitmentDiscountType, s.CommitmentDiscountCategory,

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
            CommitmentDiscountType,
            CommitmentDiscountCategory,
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
                    CommitmentDiscountId, CommitmentDiscountType, CommitmentDiscountCategory,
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
                    src.CommitmentDiscountId, src.CommitmentDiscountType, src.CommitmentDiscountCategory,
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

                s.CommitmentDiscountId, s.CommitmentDiscountType, s.CommitmentDiscountCategory,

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
            CommitmentDiscountType,
            CommitmentDiscountCategory,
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
                    CommitmentDiscountId, CommitmentDiscountType, CommitmentDiscountCategory,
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
                    src.CommitmentDiscountId, src.CommitmentDiscountType, src.CommitmentDiscountCategory,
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

                s.CommitmentDiscountId, s.CommitmentDiscountType, s.CommitmentDiscountCategory,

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
            CommitmentDiscountType,
            CommitmentDiscountCategory,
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
                    CommitmentDiscountId, CommitmentDiscountType, CommitmentDiscountCategory,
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
                    src.CommitmentDiscountId, src.CommitmentDiscountType, src.CommitmentDiscountCategory,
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

