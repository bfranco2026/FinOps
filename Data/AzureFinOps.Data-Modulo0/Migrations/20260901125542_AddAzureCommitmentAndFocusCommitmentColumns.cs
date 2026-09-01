using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace AzureFinOps.Data.Migrations
{    /// <inheritdoc />
    public partial class AddAzureCommitmentAndFocusCommitmentColumns : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "CommitmentDiscountQuantity",
                schema: "cost",
                table: "Focus_Staging",
                type: "nvarchar(64)",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "CommitmentDiscountStatus",
                schema: "cost",
                table: "Focus_Staging",
                type: "nvarchar(32)",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "CommitmentDiscountUnit",
                schema: "cost",
                table: "Focus_Staging",
                type: "nvarchar(64)",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "PricingCategory",
                schema: "cost",
                table: "Focus_Staging",
                type: "nvarchar(64)",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "SkuId",
                schema: "cost",
                table: "Focus_Staging",
                type: "nvarchar(256)",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "SkuPriceId",
                schema: "cost",
                table: "Focus_Staging",
                type: "nvarchar(256)",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "CommitmentDiscountName",
                schema: "cost",
                table: "CostFact",
                type: "nvarchar(256)",
                maxLength: 256,
                nullable: true);

            migrationBuilder.AddColumn<decimal>(
                name: "CommitmentDiscountQuantity",
                schema: "cost",
                table: "CostFact",
                type: "decimal(38,10)",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "CommitmentDiscountStatus",
                schema: "cost",
                table: "CostFact",
                type: "nvarchar(32)",
                maxLength: 32,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "CommitmentDiscountUnit",
                schema: "cost",
                table: "CostFact",
                type: "nvarchar(64)",
                maxLength: 64,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "PricingCategory",
                schema: "cost",
                table: "CostFact",
                type: "nvarchar(64)",
                maxLength: 64,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "SkuId",
                schema: "cost",
                table: "CostFact",
                type: "nvarchar(256)",
                maxLength: 256,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "SkuPriceId",
                schema: "cost",
                table: "CostFact",
                type: "nvarchar(256)",
                maxLength: 256,
                nullable: true);

            migrationBuilder.CreateTable(
                name: "AzureCommitment",
                schema: "cost",
                columns: table => new
                {
                    CommitmentId = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: false),
                    CommitmentArmId = table.Column<string>(type: "nvarchar(512)", maxLength: 512, nullable: false),
                    BenefitKind = table.Column<string>(type: "nvarchar(32)", maxLength: 32, nullable: false),
                    CommitmentOrderId = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    CommitmentName = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    SkuName = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    ReservedResourceType = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    RegionId = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    RegionName = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    Quantity = table.Column<int>(type: "int", nullable: true),
                    CommitmentAmount = table.Column<decimal>(type: "decimal(38,10)", nullable: true),
                    CommitmentGrain = table.Column<string>(type: "nvarchar(32)", maxLength: 32, nullable: true),
                    CommitmentCurrency = table.Column<string>(type: "nvarchar(16)", maxLength: 16, nullable: true),
                    Term = table.Column<string>(type: "nvarchar(16)", maxLength: 16, nullable: true),
                    BillingPlan = table.Column<string>(type: "nvarchar(32)", maxLength: 32, nullable: true),
                    AppliedScopeType = table.Column<string>(type: "nvarchar(64)", maxLength: 64, nullable: true),
                    InstanceFlexibility = table.Column<string>(type: "nvarchar(16)", maxLength: 16, nullable: true),
                    ProvisioningState = table.Column<string>(type: "nvarchar(64)", maxLength: 64, nullable: true),
                    DisplayProvisioningState = table.Column<string>(type: "nvarchar(64)", maxLength: 64, nullable: true),
                    Archived = table.Column<bool>(type: "bit", nullable: false),
                    PurchaseDateUtc = table.Column<DateTime>(type: "datetime2(3)", nullable: true),
                    EffectiveDateUtc = table.Column<DateTime>(type: "datetime2(3)", nullable: true),
                    ExpiryDateUtc = table.Column<DateTime>(type: "datetime2(3)", nullable: true),
                    Renew = table.Column<bool>(type: "bit", nullable: false),
                    RenewSourceArmId = table.Column<string>(type: "nvarchar(512)", maxLength: 512, nullable: true),
                    RenewDestinationArmId = table.Column<string>(type: "nvarchar(512)", maxLength: 512, nullable: true),
                    Utilization1DPercent = table.Column<decimal>(type: "decimal(9,4)", nullable: true),
                    Utilization7DPercent = table.Column<decimal>(type: "decimal(9,4)", nullable: true),
                    Utilization30DPercent = table.Column<decimal>(type: "decimal(9,4)", nullable: true),
                    UtilizationTrend = table.Column<string>(type: "nvarchar(32)", maxLength: 32, nullable: true),
                    LastSyncUtc = table.Column<DateTime>(type: "datetime2(3)", nullable: false, defaultValueSql: "SYSUTCDATETIME()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_AzureCommitment", x => x.CommitmentId);
                });

            migrationBuilder.CreateIndex(
                name: "IX_CostFact_Commitment",
                schema: "cost",
                table: "CostFact",
                columns: new[] { "CommitmentDiscountId", "ChargePeriodStart" })
                .Annotation("SqlServer:Include", new[] { "ResourceId", "EffectiveCost", "ListCost", "CommitmentDiscountStatus" });

            migrationBuilder.CreateIndex(
                name: "IX_AzureCommitment_BenefitKind",
                schema: "cost",
                table: "AzureCommitment",
                column: "BenefitKind");

            migrationBuilder.CreateIndex(
                name: "IX_AzureCommitment_ExpiryDateUtc",
                schema: "cost",
                table: "AzureCommitment",
                column: "ExpiryDateUtc");

            migrationBuilder.CreateIndex(
                name: "UX_AzureCommitment_ArmId",
                schema: "cost",
                table: "AzureCommitment",
                column: "CommitmentArmId",
                unique: true);

            // O MERGE precisa propagar as colunas FOCUS novas antes das views usarem.
            migrationBuilder.Sql(SqlResource.Read("Programmability/usp_MergeStagingToFact.sql"));
            migrationBuilder.Sql(SqlResource.Read("Views/vw_CommitmentCoverage.sql"));
            migrationBuilder.Sql(SqlResource.Read("Views/vw_CommitmentUtilization.sql"));
            migrationBuilder.Sql(SqlResource.Read("Views/vw_UncoveredComputeResources.sql"));
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql("DROP VIEW IF EXISTS cost.vw_UncoveredComputeResources;");
            migrationBuilder.Sql("DROP VIEW IF EXISTS cost.vw_CommitmentUtilization;");
            migrationBuilder.Sql("DROP VIEW IF EXISTS cost.vw_CommitmentCoverage;");

            migrationBuilder.DropTable(
                name: "AzureCommitment",
                schema: "cost");

            migrationBuilder.DropIndex(
                name: "IX_CostFact_Commitment",
                schema: "cost",
                table: "CostFact");

            migrationBuilder.DropColumn(
                name: "CommitmentDiscountQuantity",
                schema: "cost",
                table: "Focus_Staging");

            migrationBuilder.DropColumn(
                name: "CommitmentDiscountStatus",
                schema: "cost",
                table: "Focus_Staging");

            migrationBuilder.DropColumn(
                name: "CommitmentDiscountUnit",
                schema: "cost",
                table: "Focus_Staging");

            migrationBuilder.DropColumn(
                name: "PricingCategory",
                schema: "cost",
                table: "Focus_Staging");

            migrationBuilder.DropColumn(
                name: "SkuId",
                schema: "cost",
                table: "Focus_Staging");

            migrationBuilder.DropColumn(
                name: "SkuPriceId",
                schema: "cost",
                table: "Focus_Staging");

            migrationBuilder.DropColumn(
                name: "CommitmentDiscountName",
                schema: "cost",
                table: "CostFact");

            migrationBuilder.DropColumn(
                name: "CommitmentDiscountQuantity",
                schema: "cost",
                table: "CostFact");

            migrationBuilder.DropColumn(
                name: "CommitmentDiscountStatus",
                schema: "cost",
                table: "CostFact");

            migrationBuilder.DropColumn(
                name: "CommitmentDiscountUnit",
                schema: "cost",
                table: "CostFact");

            migrationBuilder.DropColumn(
                name: "PricingCategory",
                schema: "cost",
                table: "CostFact");

            migrationBuilder.DropColumn(
                name: "SkuId",
                schema: "cost",
                table: "CostFact");

            migrationBuilder.DropColumn(
                name: "SkuPriceId",
                schema: "cost",
                table: "CostFact");
        }
    }
}
