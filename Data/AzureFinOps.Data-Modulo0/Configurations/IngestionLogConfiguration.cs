using AzureFinOps.Data.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace AzureFinOps.Data.Configurations;

/// <summary>
/// Mapeamento da tabela cost.IngestionLog (controle de idempotencia da carga).
/// </summary>
public class IngestionLogConfiguration : IEntityTypeConfiguration<IngestionLog>
{
    public void Configure(EntityTypeBuilder<IngestionLog> b)
    {
        b.ToTable("IngestionLog", schema: "cost");

        b.HasKey(x => x.IngestionId);
        b.Property(x => x.IngestionId).ValueGeneratedOnAdd();

        b.Property(x => x.BlobPath).HasColumnType("nvarchar(1024)").IsRequired();
        b.Property(x => x.ManifestRunId).HasColumnType("nvarchar(200)");
        b.Property(x => x.BillingPeriod).HasColumnType("char(6)");
        b.Property(x => x.FileHash).HasColumnType("varbinary(32)");

        b.Property(x => x.Status)
            .HasColumnType("varchar(20)")
            .HasDefaultValue("STARTED")
            .IsRequired();

        b.Property(x => x.ErrorMessage).HasColumnType("nvarchar(max)");

        b.Property(x => x.StartedAtUtc)
            .HasColumnType("datetime2(3)")
            .HasDefaultValueSql("SYSUTCDATETIME()");
        b.Property(x => x.FinishedAtUtc).HasColumnType("datetime2(3)");

        b.Property(x => x.ExportName).HasColumnType("nvarchar(256)");
        b.Property(x => x.RunStartDate).HasColumnType("date");
        b.Property(x => x.RunEndDate).HasColumnType("date");
        b.Property(x => x.RunSubmittedUtc).HasColumnType("datetime2(3)");
        b.Property(x => x.HasVmCostColumns);

        b.HasIndex(x => x.BlobPath)
            .HasDatabaseName("UX_IngestionLog_Blob")
            .IsUnique();
    }
}
