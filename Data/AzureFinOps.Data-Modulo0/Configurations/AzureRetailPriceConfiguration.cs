using AzureFinOps.Data.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace AzureFinOps.Data.Configurations;

/// <summary>
/// Fluent mapping for daily Retail Prices snapshots.
/// </summary>
public class AzureRetailPriceConfiguration : IEntityTypeConfiguration<AzureRetailPrice>
{
    public void Configure(EntityTypeBuilder<AzureRetailPrice> b)
    {
        b.ToTable("AzureRetailPrice", schema: "cost");

        b.HasKey(x => x.RetailPriceId);

        b.Property(x => x.RetailPriceId)
            .ValueGeneratedOnAdd();

        b.Property(x => x.SnapshotDateUtc)
            .HasColumnType("datetime2(3)");

        b.Property(x => x.EffectiveStartDate)
            .HasColumnType("datetime2(3)");

        b.Property(x => x.CurrencyCode)
            .HasMaxLength(16)
            .HasDefaultValue("USD");

        b.Property(x => x.ServiceFamily).HasMaxLength(128);
        b.Property(x => x.ServiceName).HasMaxLength(256);
        b.Property(x => x.Type).HasMaxLength(64);
        b.Property(x => x.ArmRegionName).HasMaxLength(128);
        b.Property(x => x.ArmSkuName).HasMaxLength(256);
        b.Property(x => x.ProductName).HasMaxLength(512);
        b.Property(x => x.MeterName).HasMaxLength(512);
        b.Property(x => x.UnitOfMeasure).HasMaxLength(128);

        b.Property(x => x.UnitPrice).HasColumnType("decimal(18,8)");
        b.Property(x => x.RetailPrice).HasColumnType("decimal(18,8)");

        b.HasIndex(x => x.SnapshotDateUtc)
            .HasDatabaseName("IX_AzureRetailPrice_SnapshotDateUtc");

        b.HasIndex(x => new { x.ArmRegionName, x.ArmSkuName })
            .HasDatabaseName("IX_AzureRetailPrice_RegionSku");

        b.HasIndex(x => new { x.Type, x.CurrencyCode })
            .HasDatabaseName("IX_AzureRetailPrice_TypeCurrency");
    }
}
