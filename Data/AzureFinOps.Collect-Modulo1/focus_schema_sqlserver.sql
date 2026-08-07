/* =============================================================================
   Sistema de Controle de Custos Azure - Schema SQL Server (alinhado ao FOCUS)
   Autor: apoio para Bruno Franco (SWM Brasil)
   Alvo : SQL Server 2019+ / Azure SQL
   Padrao: FinOps Open Cost and Usage Specification (FOCUS) 1.x
   -----------------------------------------------------------------------------
   Estrategia:
   - Tabela STAGING (carga bruta do CSV/Parquet do export FOCUS).
   - Tabela FATO particionavel por data (custo/uso normalizado).
   - Dimensoes de apoio (Subscription, Service, Resource) para consultas rapidas.
   - Controle de ingestao (arquivos ja processados) para idempotencia.
============================================================================= */

------------------------------------------------------------------------------
-- 0) Schema dedicado
------------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'cost')
    EXEC('CREATE SCHEMA cost AUTHORIZATION dbo;');
GO

------------------------------------------------------------------------------
-- 1) Controle de ingestao (idempotencia)
--    Evita reprocessar o mesmo arquivo (blob) duas vezes.
------------------------------------------------------------------------------
IF OBJECT_ID('cost.IngestionLog', 'U') IS NULL
BEGIN
    CREATE TABLE cost.IngestionLog
    (
        IngestionId     BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        BlobPath        NVARCHAR(1024)  NOT NULL,   -- caminho do arquivo no container
        ManifestRunId   NVARCHAR(200)   NULL,       -- runId do manifest.json
        BillingPeriod   CHAR(6)         NULL,       -- AAAAMM
        RowsLoaded      BIGINT          NULL,
        FileHash        VARBINARY(32)   NULL,       -- SHA-256 opcional para deduplicar
        Status          VARCHAR(20)     NOT NULL DEFAULT('STARTED'), -- STARTED/DONE/ERROR
        ErrorMessage    NVARCHAR(MAX)   NULL,
        StartedAtUtc    DATETIME2(3)    NOT NULL DEFAULT SYSUTCDATETIME(),
        FinishedAtUtc   DATETIME2(3)    NULL
    );

    CREATE UNIQUE INDEX UX_IngestionLog_Blob
        ON cost.IngestionLog(BlobPath);
END
GO

------------------------------------------------------------------------------
-- 2) STAGING - carga bruta do export FOCUS
--    Todas as colunas como NVARCHAR para tolerar variacoes de versao FOCUS
--    e problemas de locale/decimal. A conversao acontece no MERGE p/ fato.
------------------------------------------------------------------------------
IF OBJECT_ID('cost.Focus_Staging', 'U') IS NOT NULL
    DROP TABLE cost.Focus_Staging;
GO

CREATE TABLE cost.Focus_Staging
(
    -- Identificacao / faturamento
    BilledCost                    NVARCHAR(64)   NULL,
    EffectiveCost                 NVARCHAR(64)   NULL,
    ListCost                      NVARCHAR(64)   NULL,
    ContractedCost                NVARCHAR(64)   NULL,
    BillingAccountId              NVARCHAR(256)  NULL,
    BillingAccountName            NVARCHAR(256)  NULL,
    BillingCurrency               NVARCHAR(16)   NULL,
    BillingPeriodStart            NVARCHAR(64)   NULL,
    BillingPeriodEnd              NVARCHAR(64)   NULL,

    -- Periodo do consumo
    ChargePeriodStart             NVARCHAR(64)   NULL,
    ChargePeriodEnd               NVARCHAR(64)   NULL,

    -- Classificacao da cobranca
    ChargeCategory                NVARCHAR(64)   NULL,   -- Usage/Purchase/Tax/Credit...
    ChargeClass                   NVARCHAR(64)   NULL,
    ChargeDescription             NVARCHAR(1024) NULL,
    ChargeFrequency               NVARCHAR(64)   NULL,

    -- Conta / assinatura (sub account)
    SubAccountId                  NVARCHAR(256)  NULL,   -- SubscriptionId
    SubAccountName                NVARCHAR(256)  NULL,   -- SubscriptionName

    -- Servico
    ServiceCategory               NVARCHAR(128)  NULL,   -- Compute/Storage/Networking...
    ServiceName                   NVARCHAR(256)  NULL,

    -- Recurso
    ResourceId                    NVARCHAR(1024) NULL,   -- ARM path
    ResourceName                  NVARCHAR(512)  NULL,
    ResourceType                  NVARCHAR(256)  NULL,
    RegionId                      NVARCHAR(128)  NULL,
    RegionName                    NVARCHAR(128)  NULL,
    AvailabilityZone              NVARCHAR(128)  NULL,

    -- Medicao / preco
    ConsumedQuantity              NVARCHAR(64)   NULL,
    ConsumedUnit                  NVARCHAR(128)  NULL,
    PricingQuantity               NVARCHAR(64)   NULL,
    PricingUnit                   NVARCHAR(128)  NULL,
    ListUnitPrice                 NVARCHAR(64)   NULL,
    ContractedUnitPrice           NVARCHAR(64)   NULL,

    -- Descontos / commitments (reservas / savings plan)
    CommitmentDiscountId          NVARCHAR(512)  NULL,
    CommitmentDiscountName        NVARCHAR(256)  NULL,
    CommitmentDiscountType        NVARCHAR(128)  NULL,
    CommitmentDiscountCategory    NVARCHAR(128)  NULL,

    -- Provedor / publicador
    ProviderName                  NVARCHAR(128)  NULL,   -- "Microsoft"
    PublisherName                 NVARCHAR(256)  NULL,
    InvoiceIssuerName             NVARCHAR(256)  NULL,

    -- Tags (JSON bruto vindo do FOCUS)
    Tags                          NVARCHAR(MAX)  NULL,   -- ex: {"Environment":"Prod","Application":"APP01"}

    -- Rastreabilidade da carga
    SourceBlobPath                NVARCHAR(1024) NULL,
    LoadedAtUtc                   DATETIME2(3)   NOT NULL DEFAULT SYSUTCDATETIME()
);
GO

CREATE INDEX IX_Focus_Staging_Blob ON cost.Focus_Staging(SourceBlobPath);
GO

------------------------------------------------------------------------------
-- 3) FATO - custo normalizado (tipado)
--    Particionada logicamente por ChargePeriodStart (use particionamento
--    fisico se o volume justificar).
------------------------------------------------------------------------------
IF OBJECT_ID('cost.CostFact', 'U') IS NULL
BEGIN
    CREATE TABLE cost.CostFact
    (
        CostFactId              BIGINT IDENTITY(1,1) NOT NULL,

        -- chaves de negocio
        ChargePeriodStart       DATE            NOT NULL,
        ChargePeriodEnd         DATE            NULL,
        BillingPeriod           CHAR(6)         NULL,        -- AAAAMM

        SubscriptionId          NVARCHAR(256)   NULL,
        SubscriptionName        NVARCHAR(256)   NULL,
        ResourceGroup           NVARCHAR(256)   NULL,        -- derivado do ResourceId
        ResourceId              NVARCHAR(1024)  NULL,
        ResourceName            NVARCHAR(512)   NULL,
        ResourceType            NVARCHAR(256)   NULL,

        ServiceCategory         NVARCHAR(128)   NULL,
        ServiceName             NVARCHAR(256)   NULL,
        ChargeCategory          NVARCHAR(64)    NULL,
        ChargeDescription       NVARCHAR(1024)  NULL,

        RegionId                NVARCHAR(128)   NULL,
        RegionName              NVARCHAR(128)   NULL,

        -- metricas
        BilledCost              DECIMAL(38,10)  NULL,
        EffectiveCost           DECIMAL(38,10)  NULL,
        ListCost                DECIMAL(38,10)  NULL,
        ContractedCost          DECIMAL(38,10)  NULL,
        BillingCurrency         NVARCHAR(16)    NULL,

        PricingQuantity         DECIMAL(38,10)  NULL,
        PricingUnit             NVARCHAR(128)   NULL,

        -- commitment
        CommitmentDiscountId    NVARCHAR(512)   NULL,
        CommitmentDiscountType  NVARCHAR(128)   NULL,

        -- tags mais usadas (extraidas do JSON para acelerar consultas)
        Tag_Environment         NVARCHAR(128)   NULL,
        Tag_Application         NVARCHAR(128)   NULL,
        Tag_CostCenter          NVARCHAR(128)   NULL,
        Tag_Owner               NVARCHAR(128)   NULL,
        TagsJson                NVARCHAR(MAX)   NULL,

        -- rastreabilidade
        SourceBlobPath          NVARCHAR(1024)  NULL,
        RowHash                 VARBINARY(32)   NULL,        -- dedupe (idempotencia)
        LoadedAtUtc             DATETIME2(3)    NOT NULL DEFAULT SYSUTCDATETIME(),

        CONSTRAINT PK_CostFact PRIMARY KEY NONCLUSTERED (CostFactId)
    );

    -- indice clusterizado por data ajuda ranges mensais
    CREATE CLUSTERED INDEX CIX_CostFact_Period
        ON cost.CostFact(ChargePeriodStart);

    CREATE INDEX IX_CostFact_Subscription
        ON cost.CostFact(SubscriptionId, ChargePeriodStart)
        INCLUDE (BilledCost, EffectiveCost);

    CREATE INDEX IX_CostFact_ResourceGroup
        ON cost.CostFact(ResourceGroup, ChargePeriodStart)
        INCLUDE (BilledCost, EffectiveCost);

    CREATE INDEX IX_CostFact_Service
        ON cost.CostFact(ServiceCategory, ServiceName, ChargePeriodStart)
        INCLUDE (BilledCost);

    CREATE INDEX IX_CostFact_TagApp
        ON cost.CostFact(Tag_Application, ChargePeriodStart)
        INCLUDE (BilledCost, EffectiveCost);

    -- dedupe por hash (idempotencia da carga)
    CREATE UNIQUE INDEX UX_CostFact_RowHash
        ON cost.CostFact(RowHash) WHERE RowHash IS NOT NULL;
END
GO

------------------------------------------------------------------------------
-- 4) Funcao utilitaria: extrair ResourceGroup do ResourceId (ARM path)
--    /subscriptions/{sub}/resourceGroups/{RG}/providers/...
------------------------------------------------------------------------------
IF OBJECT_ID('cost.fn_ExtractResourceGroup', 'FN') IS NOT NULL
    DROP FUNCTION cost.fn_ExtractResourceGroup;
GO
CREATE FUNCTION cost.fn_ExtractResourceGroup(@ResourceId NVARCHAR(1024))
RETURNS NVARCHAR(256)
AS
BEGIN
    DECLARE @rg NVARCHAR(256) = NULL;
    DECLARE @marker NVARCHAR(20) = N'/resourceGroups/';
    DECLARE @pos INT = CHARINDEX(@marker, @ResourceId COLLATE Latin1_General_CI_AS);
    IF @pos > 0
    BEGIN
        DECLARE @rest NVARCHAR(1024) = SUBSTRING(@ResourceId, @pos + LEN(@marker), 1024);
        DECLARE @slash INT = CHARINDEX('/', @rest);
        SET @rg = CASE WHEN @slash > 0 THEN LEFT(@rest, @slash - 1) ELSE @rest END;
    END
    RETURN @rg;
END
GO

------------------------------------------------------------------------------
-- 5) Procedure de MERGE: STAGING -> FATO
--    - Converte tipos com seguranca (TRY_CONVERT).
--    - Extrai ResourceGroup e tags.
--    - Idempotente via RowHash.
------------------------------------------------------------------------------
IF OBJECT_ID('cost.usp_MergeStagingToFact', 'P') IS NOT NULL
    DROP PROCEDURE cost.usp_MergeStagingToFact;
GO
CREATE PROCEDURE cost.usp_MergeStagingToFact
    @SourceBlobPath NVARCHAR(1024) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    ;WITH src AS
    (
        SELECT
            TRY_CONVERT(DATE, LEFT(s.ChargePeriodStart, 10))          AS ChargePeriodStart,
            TRY_CONVERT(DATE, LEFT(s.ChargePeriodEnd, 10))            AS ChargePeriodEnd,
            CONVERT(CHAR(6), TRY_CONVERT(DATE, LEFT(s.BillingPeriodStart,10)), 112) AS BillingPeriod,

            s.SubAccountId                                            AS SubscriptionId,
            s.SubAccountName                                         AS SubscriptionName,
            cost.fn_ExtractResourceGroup(s.ResourceId)              AS ResourceGroup,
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

            s.CommitmentDiscountId, s.CommitmentDiscountType,

            JSON_VALUE(s.Tags, '$.Environment')                     AS Tag_Environment,
            JSON_VALUE(s.Tags, '$.Application')                     AS Tag_Application,
            JSON_VALUE(s.Tags, '$.CostCenter')                      AS Tag_CostCenter,
            JSON_VALUE(s.Tags, '$.Owner')                           AS Tag_Owner,
            s.Tags                                                   AS TagsJson,

            s.SourceBlobPath,
            -- hash da linha para dedupe idempotente
            HASHBYTES('SHA2_256',
                CONCAT(
                    ISNULL(s.ChargePeriodStart,''), '|',
                    ISNULL(s.ResourceId,''), '|',
                    ISNULL(s.ChargeDescription,''), '|',
                    ISNULL(s.ServiceName,''), '|',
                    ISNULL(s.BilledCost,''), '|',
                    ISNULL(s.EffectiveCost,''), '|',
                    ISNULL(s.PricingQuantity,'')
                )
            )                                                        AS RowHash
        FROM cost.Focus_Staging s
        WHERE (@SourceBlobPath IS NULL OR s.SourceBlobPath = @SourceBlobPath)
    )
    MERGE cost.CostFact AS tgt
    USING src ON tgt.RowHash = src.RowHash
    WHEN NOT MATCHED BY TARGET THEN
        INSERT (ChargePeriodStart, ChargePeriodEnd, BillingPeriod,
                SubscriptionId, SubscriptionName, ResourceGroup,
                ResourceId, ResourceName, ResourceType,
                ServiceCategory, ServiceName, ChargeCategory, ChargeDescription,
                RegionId, RegionName,
                BilledCost, EffectiveCost, ListCost, ContractedCost, BillingCurrency,
                PricingQuantity, PricingUnit,
                CommitmentDiscountId, CommitmentDiscountType,
                Tag_Environment, Tag_Application, Tag_CostCenter, Tag_Owner, TagsJson,
                SourceBlobPath, RowHash)
        VALUES (src.ChargePeriodStart, src.ChargePeriodEnd, src.BillingPeriod,
                src.SubscriptionId, src.SubscriptionName, src.ResourceGroup,
                src.ResourceId, src.ResourceName, src.ResourceType,
                src.ServiceCategory, src.ServiceName, src.ChargeCategory, src.ChargeDescription,
                src.RegionId, src.RegionName,
                src.BilledCost, src.EffectiveCost, src.ListCost, src.ContractedCost, src.BillingCurrency,
                src.PricingQuantity, src.PricingUnit,
                src.CommitmentDiscountId, src.CommitmentDiscountType,
                src.Tag_Environment, src.Tag_Application, src.Tag_CostCenter, src.Tag_Owner, src.TagsJson,
                src.SourceBlobPath, src.RowHash);

    -- limpa staging do arquivo processado
    IF @SourceBlobPath IS NOT NULL
        DELETE FROM cost.Focus_Staging WHERE SourceBlobPath = @SourceBlobPath;
END
GO

------------------------------------------------------------------------------
-- 6) VIEWS de consumo (dashboards)
------------------------------------------------------------------------------

-- 6.1 Custo diario por assinatura
IF OBJECT_ID('cost.vw_DailyBySubscription', 'V') IS NOT NULL
    DROP VIEW cost.vw_DailyBySubscription;
GO
CREATE VIEW cost.vw_DailyBySubscription AS
SELECT
    ChargePeriodStart          AS UsageDate,
    SubscriptionId,
    SubscriptionName,
    BillingCurrency,
    SUM(BilledCost)            AS BilledCost,
    SUM(EffectiveCost)        AS EffectiveCost
FROM cost.CostFact
GROUP BY ChargePeriodStart, SubscriptionId, SubscriptionName, BillingCurrency;
GO

-- 6.2 Custo consolidado por APLICACAO (VM + OS + disco + rede via tag)
IF OBJECT_ID('cost.vw_CostByApplication', 'V') IS NOT NULL
    DROP VIEW cost.vw_CostByApplication;
GO
CREATE VIEW cost.vw_CostByApplication AS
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
GO

-- 6.3 Showback / Chargeback por centro de custo
IF OBJECT_ID('cost.vw_ChargebackByCostCenter', 'V') IS NOT NULL
    DROP VIEW cost.vw_ChargebackByCostCenter;
GO
CREATE VIEW cost.vw_ChargebackByCostCenter AS
SELECT
    BillingPeriod,
    Tag_CostCenter             AS CostCenter,
    BillingCurrency,
    SUM(BilledCost)            AS BilledCost
FROM cost.CostFact
WHERE Tag_CostCenter IS NOT NULL
GROUP BY BillingPeriod, Tag_CostCenter, BillingCurrency;
GO

PRINT 'Schema de custos Azure (FOCUS) criado com sucesso.';
GO
