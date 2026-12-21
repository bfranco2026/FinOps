using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace AzureFinOps.Data.Migrations
{
    /// <inheritdoc />
    public partial class AddVmCostAllocation : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "ExportName",
                schema: "cost",
                table: "IngestionLog",
                type: "nvarchar(256)",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "HasVmCostColumns",
                schema: "cost",
                table: "IngestionLog",
                type: "bit",
                nullable: true);

            migrationBuilder.AddColumn<DateOnly>(
                name: "RunEndDate",
                schema: "cost",
                table: "IngestionLog",
                type: "date",
                nullable: true);

            migrationBuilder.AddColumn<DateOnly>(
                name: "RunStartDate",
                schema: "cost",
                table: "IngestionLog",
                type: "date",
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "RunSubmittedUtc",
                schema: "cost",
                table: "IngestionLog",
                type: "datetime2(3)",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "SkuMeter",
                schema: "cost",
                table: "Focus_Staging",
                type: "nvarchar(256)",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "x_SkuMeterCategory",
                schema: "cost",
                table: "Focus_Staging",
                type: "nvarchar(128)",
                nullable: true);

            migrationBuilder.AddColumn<decimal>(
                name: "ConsumedQuantity",
                schema: "cost",
                table: "CostFact",
                type: "decimal(38,10)",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "SkuMeter",
                schema: "cost",
                table: "CostFact",
                type: "nvarchar(256)",
                maxLength: 256,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "SkuMeterCategory",
                schema: "cost",
                table: "CostFact",
                type: "nvarchar(128)",
                maxLength: 128,
                nullable: true);

            migrationBuilder.CreateTable(
                name: "VmBackupItem",
                schema: "cost",
                columns: table => new
                {
                    VmBackupItemId = table.Column<long>(type: "bigint", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    SnapshotDate = table.Column<DateOnly>(type: "date", nullable: false),
                    VaultName = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: false),
                    VaultSubscriptionName = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    ProtectedItemName = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    SourceResourceId = table.Column<string>(type: "nvarchar(1024)", maxLength: 1024, nullable: true),
                    ProtectionState = table.Column<string>(type: "nvarchar(64)", maxLength: 64, nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_VmBackupItem", x => x.VmBackupItemId);
                });

            migrationBuilder.CreateTable(
                name: "VmCostAllocation",
                schema: "cost",
                columns: table => new
                {
                    VmCostAllocationId = table.Column<long>(type: "bigint", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    BillingPeriod = table.Column<string>(type: "char(6)", nullable: false),
                    VmResourceId = table.Column<string>(type: "nvarchar(1024)", maxLength: 1024, nullable: false),
                    Category = table.Column<string>(type: "nvarchar(64)", maxLength: 64, nullable: false),
                    ResourceId = table.Column<string>(type: "nvarchar(1024)", maxLength: 1024, nullable: true),
                    ResourceName = table.Column<string>(type: "nvarchar(512)", maxLength: 512, nullable: true),
                    Cost = table.Column<decimal>(type: "decimal(38,10)", nullable: false),
                    Note = table.Column<string>(type: "nvarchar(512)", maxLength: 512, nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_VmCostAllocation", x => x.VmCostAllocationId);
                });

            migrationBuilder.CreateTable(
                name: "VmCostPeriodSummary",
                schema: "cost",
                columns: table => new
                {
                    BillingPeriod = table.Column<string>(type: "char(6)", nullable: false),
                    Status = table.Column<string>(type: "varchar(16)", nullable: false),
                    TotalBilled = table.Column<decimal>(type: "decimal(38,10)", nullable: false),
                    Allocated = table.Column<decimal>(type: "decimal(38,10)", nullable: false),
                    Unallocated = table.Column<decimal>(type: "decimal(38,10)", nullable: false),
                    Difference = table.Column<decimal>(type: "decimal(38,10)", nullable: false),
                    VmCount = table.Column<int>(type: "int", nullable: false),
                    ClosedOnDate = table.Column<DateOnly>(type: "date", nullable: false),
                    ComputedAtUtc = table.Column<DateTime>(type: "datetime2(3)", nullable: false),
                    SourceRunsJson = table.Column<string>(type: "nvarchar(max)", nullable: true),
                    InventoryCoverage = table.Column<string>(type: "varchar(16)", nullable: false),
                    InventorySnapshotFrom = table.Column<DateOnly>(type: "date", nullable: true),
                    InventorySnapshotTo = table.Column<DateOnly>(type: "date", nullable: true),
                    ReservationOrdersWithoutPurchaseJson = table.Column<string>(type: "nvarchar(max)", nullable: true),
                    StatusMessage = table.Column<string>(type: "nvarchar(2000)", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_VmCostPeriodSummary", x => x.BillingPeriod);
                });

            migrationBuilder.CreateTable(
                name: "VmCostPeriodVm",
                schema: "cost",
                columns: table => new
                {
                    VmCostPeriodVmId = table.Column<long>(type: "bigint", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    BillingPeriod = table.Column<string>(type: "char(6)", nullable: false),
                    VmResourceId = table.Column<string>(type: "nvarchar(1024)", maxLength: 1024, nullable: false),
                    VmName = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: false),
                    SubscriptionName = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    ResourceGroup = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    Application = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    Env = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    Size = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_VmCostPeriodVm", x => x.VmCostPeriodVmId);
                });

            migrationBuilder.CreateTable(
                name: "VmCostUnallocated",
                schema: "cost",
                columns: table => new
                {
                    VmCostUnallocatedId = table.Column<long>(type: "bigint", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    BillingPeriod = table.Column<string>(type: "char(6)", nullable: false),
                    Reason = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: false),
                    SubscriptionName = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    ResourceType = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    ResourceName = table.Column<string>(type: "nvarchar(1024)", maxLength: 1024, nullable: true),
                    Cost = table.Column<decimal>(type: "decimal(38,10)", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_VmCostUnallocated", x => x.VmCostUnallocatedId);
                });

            migrationBuilder.CreateTable(
                name: "VmInventorySnapshot",
                schema: "cost",
                columns: table => new
                {
                    VmInventorySnapshotId = table.Column<long>(type: "bigint", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    SnapshotDate = table.Column<DateOnly>(type: "date", nullable: false),
                    VmResourceId = table.Column<string>(type: "nvarchar(1024)", maxLength: 1024, nullable: false),
                    VmName = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: false),
                    SubscriptionId = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    SubscriptionName = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    ResourceGroup = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    Location = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    Size = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    TagApplication = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    TagEnv = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    CollectedAtUtc = table.Column<DateTime>(type: "datetime2(3)", nullable: false, defaultValueSql: "SYSUTCDATETIME()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_VmInventorySnapshot", x => x.VmInventorySnapshotId);
                });

            migrationBuilder.CreateTable(
                name: "VmResourceRelation",
                schema: "cost",
                columns: table => new
                {
                    VmResourceRelationId = table.Column<long>(type: "bigint", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    SnapshotDate = table.Column<DateOnly>(type: "date", nullable: false),
                    VmResourceId = table.Column<string>(type: "nvarchar(1024)", maxLength: 1024, nullable: false),
                    ResourceId = table.Column<string>(type: "nvarchar(1024)", maxLength: 1024, nullable: false),
                    Relation = table.Column<string>(type: "varchar(16)", nullable: false),
                    ResourceName = table.Column<string>(type: "nvarchar(512)", maxLength: 512, nullable: true),
                    DiskSizeGB = table.Column<int>(type: "int", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_VmResourceRelation", x => x.VmResourceRelationId);
                });

            migrationBuilder.CreateIndex(
                name: "IX_VmBackupItem_Date",
                schema: "cost",
                table: "VmBackupItem",
                column: "SnapshotDate");

            migrationBuilder.CreateIndex(
                name: "IX_VmCostAllocation_Period",
                schema: "cost",
                table: "VmCostAllocation",
                column: "BillingPeriod")
                .Annotation("SqlServer:Include", new[] { "Category", "Cost" });

            migrationBuilder.CreateIndex(
                name: "IX_VmCostPeriodVm_Period",
                schema: "cost",
                table: "VmCostPeriodVm",
                column: "BillingPeriod");

            migrationBuilder.CreateIndex(
                name: "IX_VmCostUnallocated_Period",
                schema: "cost",
                table: "VmCostUnallocated",
                column: "BillingPeriod");

            migrationBuilder.CreateIndex(
                name: "IX_VmInventorySnapshot_Date",
                schema: "cost",
                table: "VmInventorySnapshot",
                column: "SnapshotDate");

            migrationBuilder.CreateIndex(
                name: "IX_VmResourceRelation_Date",
                schema: "cost",
                table: "VmResourceRelation",
                column: "SnapshotDate");

            // Procedure passa a gravar ConsumedQuantity, SkuMeter e SkuMeterCategory
            // (RowHash inalterado). View base do dashboard Custo por VM.
            migrationBuilder.Sql(SqlResource.Read("Programmability/usp_MergeStagingToFact.sql"));
            migrationBuilder.Sql(SqlResource.Read("Views/vw_VmCostPerVm.sql"));
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql("DROP VIEW IF EXISTS [cost].[vw_VmCostPerVm];");
            // Volta a procedure para a versao anterior a este modulo (sem as colunas novas).
            migrationBuilder.Sql(SqlResource.Read("Programmability/History/usp_MergeStagingToFact_pre_VmCost.sql"));

            migrationBuilder.DropTable(
                name: "VmBackupItem",
                schema: "cost");

            migrationBuilder.DropTable(
                name: "VmCostAllocation",
                schema: "cost");

            migrationBuilder.DropTable(
                name: "VmCostPeriodSummary",
                schema: "cost");

            migrationBuilder.DropTable(
                name: "VmCostPeriodVm",
                schema: "cost");

            migrationBuilder.DropTable(
                name: "VmCostUnallocated",
                schema: "cost");

            migrationBuilder.DropTable(
                name: "VmInventorySnapshot",
                schema: "cost");

            migrationBuilder.DropTable(
                name: "VmResourceRelation",
                schema: "cost");

            migrationBuilder.DropColumn(
                name: "ExportName",
                schema: "cost",
                table: "IngestionLog");

            migrationBuilder.DropColumn(
                name: "HasVmCostColumns",
                schema: "cost",
                table: "IngestionLog");

            migrationBuilder.DropColumn(
                name: "RunEndDate",
                schema: "cost",
                table: "IngestionLog");

            migrationBuilder.DropColumn(
                name: "RunStartDate",
                schema: "cost",
                table: "IngestionLog");

            migrationBuilder.DropColumn(
                name: "RunSubmittedUtc",
                schema: "cost",
                table: "IngestionLog");

            migrationBuilder.DropColumn(
                name: "SkuMeter",
                schema: "cost",
                table: "Focus_Staging");

            migrationBuilder.DropColumn(
                name: "x_SkuMeterCategory",
                schema: "cost",
                table: "Focus_Staging");

            migrationBuilder.DropColumn(
                name: "ConsumedQuantity",
                schema: "cost",
                table: "CostFact");

            migrationBuilder.DropColumn(
                name: "SkuMeter",
                schema: "cost",
                table: "CostFact");

            migrationBuilder.DropColumn(
                name: "SkuMeterCategory",
                schema: "cost",
                table: "CostFact");
        }
    }
}
