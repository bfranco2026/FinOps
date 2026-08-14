using AzureFinOps.Data;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace AzureFinOps.Data.Migrations
{
    [DbContext(typeof(AzureFinOpsDbContext))]
    [Migration("20260814160000_FixResourceCategoryComputeImages")]
    public partial class FixResourceCategoryComputeImages : Migration
    {
        // Fixes identified from investigation query on "Other | Virtual machines" mismatch:
        // - "Capacity reservation" → VirtualMachine (VM capacity reserved in Azure)
        // - "Image"               → VirtualMachine (VM disk image in Compute gallery)
        // - "VM image version"    → VirtualMachine (version of a Shared Image Gallery image)
        // Also restores missing network display name conditions in CategoryLabel CASE block.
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
