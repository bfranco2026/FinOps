using AzureFinOps.Data;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace AzureFinOps.Data.Migrations
{
    [DbContext(typeof(AzureFinOpsDbContext))]
    [Migration("20260814180000_FixCategoryCodeMissingRules")]
    public partial class FixCategoryCodeMissingRules : Migration
    {
        // Root-cause fix for "Other | Virtual machines" CategoryCode/CategoryLabel mismatch.
        // Two rules were missing from the CategoryCode CASE block while present in CategoryLabel:
        //   1. Display name: IN ('capacity reservation', 'image', 'vm image version') -> VirtualMachine
        //   2. ServiceName fallback: LIKE '%virtual machines%' -> VirtualMachine
        //      (ServiceCategory = 'Compute' for these resources, not 'Virtual Machines',
        //       so the existing ServiceCategory IN check did not fire.)
        // Also adds ServiceName fallbacks for sql database and app service to CategoryCode
        // for full symmetry with CategoryLabel.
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
