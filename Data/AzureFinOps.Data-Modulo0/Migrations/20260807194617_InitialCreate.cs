using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace AzureFinOps.Data.Migrations
{
    /// <inheritdoc />
    public partial class InitialCreate : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.EnsureSchema(
                name: "cost");

            migrationBuilder.CreateTable(
                name: "CostFact",
                schema: "cost",
                columns: table => new
                {
                    CostFactId = table.Column<long>(type: "bigint", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    ChargePeriodStart = table.Column<DateOnly>(type: "date", nullable: false),
                    ChargePeriodEnd = table.Column<DateOnly>(type: "date", nullable: true),
                    BillingPeriod = table.Column<string>(type: "char(6)", nullable: true),
                    ProviderName = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    SubscriptionId = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    SubscriptionName = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    ResourceGroup = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    ResourceId = table.Column<string>(type: "nvarchar(1024)", maxLength: 1024, nullable: true),
                    ResourceName = table.Column<string>(type: "nvarchar(512)", maxLength: 512, nullable: true),
                    ResourceType = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    ServiceCategory = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    ServiceName = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    ChargeCategory = table.Column<string>(type: "nvarchar(64)", maxLength: 64, nullable: true),
                    ChargeDescription = table.Column<string>(type: "nvarchar(1024)", maxLength: 1024, nullable: true),
                    RegionId = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    RegionName = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    BilledCost = table.Column<decimal>(type: "decimal(38,10)", nullable: true),
                    EffectiveCost = table.Column<decimal>(type: "decimal(38,10)", nullable: true),
                    ListCost = table.Column<decimal>(type: "decimal(38,10)", nullable: true),
                    ContractedCost = table.Column<decimal>(type: "decimal(38,10)", nullable: true),
                    BillingCurrency = table.Column<string>(type: "nvarchar(16)", maxLength: 16, nullable: true),
                    PricingQuantity = table.Column<decimal>(type: "decimal(38,10)", nullable: true),
                    PricingUnit = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    CommitmentDiscountId = table.Column<string>(type: "nvarchar(512)", maxLength: 512, nullable: true),
                    CommitmentDiscountType = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    CommitmentDiscountCategory = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    Tag_Environment = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    Tag_Application = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    Tag_CostCenter = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    Tag_Owner = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    TagsJson = table.Column<string>(type: "nvarchar(max)", nullable: true),
                    SourceBlobPath = table.Column<string>(type: "nvarchar(1024)", maxLength: 1024, nullable: true),
                    RowHash = table.Column<byte[]>(type: "varbinary(32)", nullable: true),
                    LoadedAtUtc = table.Column<DateTime>(type: "datetime2(3)", nullable: false, defaultValueSql: "SYSUTCDATETIME()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_CostFact", x => x.CostFactId)
                        .Annotation("SqlServer:Clustered", false);
                });

            migrationBuilder.CreateTable(
                name: "Focus_Staging",
                schema: "cost",
                columns: table => new
                {
                    StagingId = table.Column<long>(type: "bigint", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    BilledCost = table.Column<string>(type: "nvarchar(64)", nullable: true),
                    EffectiveCost = table.Column<string>(type: "nvarchar(64)", nullable: true),
                    ListCost = table.Column<string>(type: "nvarchar(64)", nullable: true),
                    ContractedCost = table.Column<string>(type: "nvarchar(64)", nullable: true),
                    BillingAccountId = table.Column<string>(type: "nvarchar(256)", nullable: true),
                    BillingAccountName = table.Column<string>(type: "nvarchar(256)", nullable: true),
                    BillingCurrency = table.Column<string>(type: "nvarchar(16)", nullable: true),
                    BillingPeriodStart = table.Column<string>(type: "nvarchar(64)", nullable: true),
                    BillingPeriodEnd = table.Column<string>(type: "nvarchar(64)", nullable: true),
                    ChargePeriodStart = table.Column<string>(type: "nvarchar(64)", nullable: true),
                    ChargePeriodEnd = table.Column<string>(type: "nvarchar(64)", nullable: true),
                    ChargeCategory = table.Column<string>(type: "nvarchar(64)", nullable: true),
                    ChargeClass = table.Column<string>(type: "nvarchar(64)", nullable: true),
                    ChargeDescription = table.Column<string>(type: "nvarchar(1024)", nullable: true),
                    ChargeFrequency = table.Column<string>(type: "nvarchar(64)", nullable: true),
                    SubAccountId = table.Column<string>(type: "nvarchar(256)", nullable: true),
                    SubAccountName = table.Column<string>(type: "nvarchar(256)", nullable: true),
                    ServiceCategory = table.Column<string>(type: "nvarchar(128)", nullable: true),
                    ServiceName = table.Column<string>(type: "nvarchar(256)", nullable: true),
                    ResourceId = table.Column<string>(type: "nvarchar(1024)", nullable: true),
                    ResourceName = table.Column<string>(type: "nvarchar(512)", nullable: true),
                    ResourceType = table.Column<string>(type: "nvarchar(256)", nullable: true),
                    RegionId = table.Column<string>(type: "nvarchar(128)", nullable: true),
                    RegionName = table.Column<string>(type: "nvarchar(128)", nullable: true),
                    AvailabilityZone = table.Column<string>(type: "nvarchar(128)", nullable: true),
                    ConsumedQuantity = table.Column<string>(type: "nvarchar(64)", nullable: true),
                    ConsumedUnit = table.Column<string>(type: "nvarchar(128)", nullable: true),
                    PricingQuantity = table.Column<string>(type: "nvarchar(64)", nullable: true),
                    PricingUnit = table.Column<string>(type: "nvarchar(128)", nullable: true),
                    ListUnitPrice = table.Column<string>(type: "nvarchar(64)", nullable: true),
                    ContractedUnitPrice = table.Column<string>(type: "nvarchar(64)", nullable: true),
                    CommitmentDiscountId = table.Column<string>(type: "nvarchar(512)", nullable: true),
                    CommitmentDiscountName = table.Column<string>(type: "nvarchar(256)", nullable: true),
                    CommitmentDiscountType = table.Column<string>(type: "nvarchar(128)", nullable: true),
                    CommitmentDiscountCategory = table.Column<string>(type: "nvarchar(128)", nullable: true),
                    ProviderName = table.Column<string>(type: "nvarchar(128)", nullable: true),
                    PublisherName = table.Column<string>(type: "nvarchar(256)", nullable: true),
                    InvoiceIssuerName = table.Column<string>(type: "nvarchar(256)", nullable: true),
                    Tags = table.Column<string>(type: "nvarchar(max)", nullable: true),
                    SourceBlobPath = table.Column<string>(type: "nvarchar(1024)", nullable: true),
                    LoadedAtUtc = table.Column<DateTime>(type: "datetime2(3)", nullable: false, defaultValueSql: "SYSUTCDATETIME()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_Focus_Staging", x => x.StagingId);
                });

            migrationBuilder.CreateTable(
                name: "IngestionLog",
                schema: "cost",
                columns: table => new
                {
                    IngestionId = table.Column<long>(type: "bigint", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    BlobPath = table.Column<string>(type: "nvarchar(1024)", nullable: false),
                    ManifestRunId = table.Column<string>(type: "nvarchar(200)", nullable: true),
                    BillingPeriod = table.Column<string>(type: "char(6)", nullable: true),
                    RowsLoaded = table.Column<long>(type: "bigint", nullable: true),
                    FileHash = table.Column<byte[]>(type: "varbinary(32)", nullable: true),
                    Status = table.Column<string>(type: "varchar(20)", nullable: false, defaultValue: "STARTED"),
                    ErrorMessage = table.Column<string>(type: "nvarchar(max)", nullable: true),
                    StartedAtUtc = table.Column<DateTime>(type: "datetime2(3)", nullable: false, defaultValueSql: "SYSUTCDATETIME()"),
                    FinishedAtUtc = table.Column<DateTime>(type: "datetime2(3)", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_IngestionLog", x => x.IngestionId);
                });

            migrationBuilder.CreateIndex(
                name: "CIX_CostFact_Period",
                schema: "cost",
                table: "CostFact",
                column: "ChargePeriodStart")
                .Annotation("SqlServer:Clustered", true);

            migrationBuilder.CreateIndex(
                name: "IX_CostFact_ResourceGroup",
                schema: "cost",
                table: "CostFact",
                columns: new[] { "ResourceGroup", "ChargePeriodStart" })
                .Annotation("SqlServer:Include", new[] { "BilledCost", "EffectiveCost" });

            migrationBuilder.CreateIndex(
                name: "IX_CostFact_Service",
                schema: "cost",
                table: "CostFact",
                columns: new[] { "ServiceCategory", "ServiceName", "ChargePeriodStart" })
                .Annotation("SqlServer:Include", new[] { "BilledCost" });

            migrationBuilder.CreateIndex(
                name: "IX_CostFact_Subscription",
                schema: "cost",
                table: "CostFact",
                columns: new[] { "SubscriptionId", "ChargePeriodStart" })
                .Annotation("SqlServer:Include", new[] { "BilledCost", "EffectiveCost" });

            migrationBuilder.CreateIndex(
                name: "IX_CostFact_TagApp",
                schema: "cost",
                table: "CostFact",
                columns: new[] { "Tag_Application", "ChargePeriodStart" })
                .Annotation("SqlServer:Include", new[] { "BilledCost", "EffectiveCost" });

            migrationBuilder.CreateIndex(
                name: "UX_CostFact_RowHash",
                schema: "cost",
                table: "CostFact",
                column: "RowHash",
                unique: true,
                filter: "[RowHash] IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "IX_Focus_Staging_Blob",
                schema: "cost",
                table: "Focus_Staging",
                column: "SourceBlobPath");

            migrationBuilder.CreateIndex(
                name: "UX_IngestionLog_Blob",
                schema: "cost",
                table: "IngestionLog",
                column: "BlobPath",
                unique: true);

            // Objetos "nao-tabela" (funcao, procedure, views) - versionados como
            // arquivos .sql embarcados (ver Sql/) para entrarem tanto nas migrations
            // quanto no script exportado (dotnet ef migrations script), sem drift.
            migrationBuilder.Sql(SqlResource.Read("Programmability/fn_ExtractResourceGroup.sql"));
            migrationBuilder.Sql(SqlResource.Read("Programmability/usp_MergeStagingToFact.sql"));
            migrationBuilder.Sql(SqlResource.Read("Views/vw_DailyBySubscription.sql"));
            migrationBuilder.Sql(SqlResource.Read("Views/vw_CostByApplication.sql"));
            migrationBuilder.Sql(SqlResource.Read("Views/vw_ChargebackByCostCenter.sql"));
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql("DROP VIEW IF EXISTS [cost].[vw_ChargebackByCostCenter];");
            migrationBuilder.Sql("DROP VIEW IF EXISTS [cost].[vw_CostByApplication];");
            migrationBuilder.Sql("DROP VIEW IF EXISTS [cost].[vw_DailyBySubscription];");
            migrationBuilder.Sql("DROP PROCEDURE IF EXISTS [cost].[usp_MergeStagingToFact];");
            migrationBuilder.Sql("DROP FUNCTION IF EXISTS [cost].[fn_ExtractResourceGroup];");

            migrationBuilder.DropTable(
                name: "CostFact",
                schema: "cost");

            migrationBuilder.DropTable(
                name: "Focus_Staging",
                schema: "cost");

            migrationBuilder.DropTable(
                name: "IngestionLog",
                schema: "cost");
        }
    }
}
