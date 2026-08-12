using AzureFinOps.Data;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace AzureFinOps.Data.Migrations
{
    [DbContext(typeof(AzureFinOpsDbContext))]
    [Migration("20260812103000_OverwriteMonthToDateSnapshots")]
    /// <inheritdoc />
    public partial class OverwriteMonthToDateSnapshots : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql(SqlResource.Read("Programmability/usp_MergeStagingToFact.sql"));
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql(SqlResource.Read("Programmability/usp_MergeStagingToFact.sql"));
        }
    }
}