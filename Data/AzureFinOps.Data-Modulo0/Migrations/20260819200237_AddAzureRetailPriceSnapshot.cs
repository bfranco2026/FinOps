using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace AzureFinOps.Data.Migrations
{
    /// <inheritdoc />
    public partial class AddAzureRetailPriceSnapshot : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "AzureRetailPrice",
                schema: "cost",
                columns: table => new
                {
                    RetailPriceId = table.Column<long>(type: "bigint", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    SnapshotDateUtc = table.Column<DateTime>(type: "datetime2(3)", nullable: false),
                    EffectiveStartDate = table.Column<DateTime>(type: "datetime2(3)", nullable: true),
                    CurrencyCode = table.Column<string>(type: "nvarchar(16)", maxLength: 16, nullable: false, defaultValue: "USD"),
                    ServiceFamily = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    ServiceName = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    Type = table.Column<string>(type: "nvarchar(64)", maxLength: 64, nullable: true),
                    ArmRegionName = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    ArmSkuName = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    ProductName = table.Column<string>(type: "nvarchar(512)", maxLength: 512, nullable: true),
                    MeterName = table.Column<string>(type: "nvarchar(512)", maxLength: 512, nullable: true),
                    UnitOfMeasure = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    UnitPrice = table.Column<decimal>(type: "decimal(18,8)", nullable: false),
                    RetailPrice = table.Column<decimal>(type: "decimal(18,8)", nullable: false),
                    IsPrimaryMeterRegion = table.Column<bool>(type: "bit", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_AzureRetailPrice", x => x.RetailPriceId);
                });

            migrationBuilder.CreateIndex(
                name: "IX_AzureRetailPrice_RegionSku",
                schema: "cost",
                table: "AzureRetailPrice",
                columns: new[] { "ArmRegionName", "ArmSkuName" });

            migrationBuilder.CreateIndex(
                name: "IX_AzureRetailPrice_SnapshotDateUtc",
                schema: "cost",
                table: "AzureRetailPrice",
                column: "SnapshotDateUtc");

            migrationBuilder.CreateIndex(
                name: "IX_AzureRetailPrice_TypeCurrency",
                schema: "cost",
                table: "AzureRetailPrice",
                columns: new[] { "Type", "CurrencyCode" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "AzureRetailPrice",
                schema: "cost");
        }
    }
}
