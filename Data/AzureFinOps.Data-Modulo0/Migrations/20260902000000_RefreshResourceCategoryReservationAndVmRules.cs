using AzureFinOps.Data;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace AzureFinOps.Data.Migrations
{
    public partial class RefreshResourceCategoryReservationAndVmRules : Migration
    {
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql(SqlResource.Read("Views/vw_ResourceCategoryCost.sql"));
        }

        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql(SqlResource.Read("Views/vw_ResourceCategoryCost.sql"));
        }
    }
}
