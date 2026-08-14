using AzureFinOps.Data;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace AzureFinOps.Data.Migrations
{
    [DbContext(typeof(AzureFinOpsDbContext))]
    [Migration("20260814120000_FixResourceCategoryDisplayNames")]
    public partial class FixResourceCategoryDisplayNames : Migration
    {
        // Reason: Azure FOCUS CSV exports store ResourceType as portal display names
        // (e.g. "Virtual machine", "Disk") not ARM paths (e.g. "microsoft.compute/virtualmachines").
        // The original view only matched ARM paths, leaving 492 resources as "Other".
        // This migration re-applies the view with display-name matching as primary rule.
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
