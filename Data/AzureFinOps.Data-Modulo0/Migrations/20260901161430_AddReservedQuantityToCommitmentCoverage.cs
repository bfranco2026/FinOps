using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace AzureFinOps.Data.Migrations
{
    /// <inheritdoc />
    public partial class AddReservedQuantityToCommitmentCoverage : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql(SqlResource.Read("Views/vw_CommitmentCoverage.sql"));
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql(SqlResource.Read("Views/vw_CommitmentCoverage.sql"));
        }
    }
}
