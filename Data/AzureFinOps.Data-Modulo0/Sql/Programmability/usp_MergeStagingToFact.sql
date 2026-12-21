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

            -- Modulo Custo por VM. Fora do RowHash de proposito: o hash nao muda.
            TRY_CONVERT(DECIMAL(38,10), s.ConsumedQuantity)          AS ConsumedQuantity,
            s.SkuMeter,
            s.x_SkuMeterCategory                                     AS SkuMeterCategory,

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
        ConsumedQuantity,
        SkuMeter,
        SkuMeterCategory,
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
                ConsumedQuantity, SkuMeter, SkuMeterCategory,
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
                src.ConsumedQuantity, src.SkuMeter, src.SkuMeterCategory,
                src.Tag_Environment, src.Tag_Application, src.Tag_CostCenter, src.Tag_Owner, src.TagsJson,
                src.SourceBlobPath, src.RowHash);

    IF @SourceBlobPath IS NOT NULL
        DELETE FROM cost.Focus_Staging WHERE SourceBlobPath = @SourceBlobPath;

    DROP TABLE #src;
END
');
