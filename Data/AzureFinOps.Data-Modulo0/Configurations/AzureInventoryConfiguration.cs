using AzureFinOps.Data.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace AzureFinOps.Data.Configurations;

/// <summary>
/// Mapeamento Fluent API da tabela cost.AzureInventory, usada pela analise de
/// Hybrid Benefit e pela futura camada de Advisor.
/// </summary>
public class AzureInventoryConfiguration : IEntityTypeConfiguration<AzureInventory>
{
    public void Configure(EntityTypeBuilder<AzureInventory> b)
    {
        b.ToTable("AzureInventory", schema: "cost");

        b.HasKey(x => x.ResourceId);

        b.Property(x => x.ResourceId).HasMaxLength(1024);
        b.Property(x => x.VmResourceId).HasMaxLength(1024);
        b.Property(x => x.SubscriptionId).HasMaxLength(256);
        b.Property(x => x.SubscriptionName).HasMaxLength(256);
        b.Property(x => x.ResourceGroup).HasMaxLength(256);
        b.Property(x => x.ResourceName).HasMaxLength(512);
        b.Property(x => x.ResourceType).HasMaxLength(256);
        b.Property(x => x.Location).HasMaxLength(128);
        b.Property(x => x.Sku).HasMaxLength(256);
        b.Property(x => x.LicenseType).HasMaxLength(128);
        b.Property(x => x.OperatingSystem).HasMaxLength(128);
        b.Property(x => x.SqlEdition).HasMaxLength(128);
        b.Property(x => x.SqlServiceTier).HasMaxLength(128);
        b.Property(x => x.LastInventoryDateUtc)
            .HasColumnType("datetime2(3)")
            .HasDefaultValueSql("SYSUTCDATETIME()");

        b.HasIndex(x => x.SubscriptionId)
            .HasDatabaseName("IX_AzureInventory_Subscription");

        b.HasIndex(x => x.ResourceType)
            .HasDatabaseName("IX_AzureInventory_ResourceType");

        b.HasIndex(x => x.VmResourceId)
            .HasDatabaseName("IX_AzureInventory_VmResourceId");

        b.HasIndex(x => x.HybridBenefitEnabled)
            .HasDatabaseName("IX_AzureInventory_HybridBenefitEnabled");

        b.HasIndex(x => x.LastInventoryDateUtc)
            .HasDatabaseName("IX_AzureInventory_LastInventoryDateUtc");
    }
}