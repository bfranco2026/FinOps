using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace AzureFinOps.Data.Migrations
{
    /// <inheritdoc />
    public partial class AddAzureInventory : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "AzureInventory",
                schema: "cost",
                columns: table => new
                {
                    ResourceId = table.Column<string>(type: "nvarchar(1024)", maxLength: 1024, nullable: false),
                    SubscriptionId = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    SubscriptionName = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    ResourceGroup = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    ResourceName = table.Column<string>(type: "nvarchar(512)", maxLength: 512, nullable: true),
                    ResourceType = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    Location = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    Sku = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                    VCpuCount = table.Column<int>(type: "int", nullable: true),
                    MemoryGB = table.Column<int>(type: "int", nullable: true),
                    LicenseType = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    HybridBenefitEnabled = table.Column<bool>(type: "bit", nullable: false),
                    OperatingSystem = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    SqlEdition = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    SqlServiceTier = table.Column<string>(type: "nvarchar(128)", maxLength: 128, nullable: true),
                    LastInventoryDateUtc = table.Column<DateTime>(type: "datetime2(3)", nullable: false, defaultValueSql: "SYSUTCDATETIME()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_AzureInventory", x => x.ResourceId);
                });

            migrationBuilder.CreateIndex(
                name: "IX_AzureInventory_HybridBenefitEnabled",
                schema: "cost",
                table: "AzureInventory",
                column: "HybridBenefitEnabled");

            migrationBuilder.CreateIndex(
                name: "IX_AzureInventory_LastInventoryDateUtc",
                schema: "cost",
                table: "AzureInventory",
                column: "LastInventoryDateUtc");

            migrationBuilder.CreateIndex(
                name: "IX_AzureInventory_ResourceType",
                schema: "cost",
                table: "AzureInventory",
                column: "ResourceType");

            migrationBuilder.CreateIndex(
                name: "IX_AzureInventory_Subscription",
                schema: "cost",
                table: "AzureInventory",
                column: "SubscriptionId");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "AzureInventory",
                schema: "cost");
        }
    }
}
