using AzureFinOps.Data;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace AzureFinOps.Data.Migrations
{
    [DbContext(typeof(AzureFinOpsDbContext))]
    [Migration("20260814140000_FixResourceCategoryMissingDisplayNames")]
    public partial class FixResourceCategoryMissingDisplayNames : Migration
    {
        // Fixes identified in Phase 2 Step B2 testing:
        // - "App Service web app" was not matched (display name differs from "web app")
        // - "Snapshot" was not mapped to Storage
        // - "Public IP Prefix" was not mapped to Network
        // - "Firewall Policy" was not mapped to Network
        // - "Front Door WAF policy" subcategory was FrontDoor instead of FrontDoorWafPolicy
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
