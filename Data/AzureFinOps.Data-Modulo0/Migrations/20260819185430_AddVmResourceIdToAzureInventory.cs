using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace AzureFinOps.Data.Migrations
{
    /// <inheritdoc />
    public partial class AddVmResourceIdToAzureInventory : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "VmResourceId",
                schema: "cost",
                table: "AzureInventory",
                type: "nvarchar(1024)",
                maxLength: 1024,
                nullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_AzureInventory_VmResourceId",
                schema: "cost",
                table: "AzureInventory",
                column: "VmResourceId");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_AzureInventory_VmResourceId",
                schema: "cost",
                table: "AzureInventory");

            migrationBuilder.DropColumn(
                name: "VmResourceId",
                schema: "cost",
                table: "AzureInventory");
        }
    }
}
