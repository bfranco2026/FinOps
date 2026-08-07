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
    INSERT INTO [cost].[__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20260807194617_InitialCreate', N'8.0.29');
END;
GO

COMMIT;
GO

