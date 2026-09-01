using AzureFinOps.Data.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace AzureFinOps.Data.Configurations;

/// <summary>
/// Mapeamento Fluent API da tabela cost.AzureCommitment (Modulo 7 - Reservas
/// e Savings Plans).
/// </summary>
public class AzureCommitmentConfiguration : IEntityTypeConfiguration<AzureCommitment>
{
    public void Configure(EntityTypeBuilder<AzureCommitment> b)
    {
        b.ToTable("AzureCommitment", schema: "cost");

        b.HasKey(x => x.CommitmentId);

        b.Property(x => x.CommitmentId).HasMaxLength(128);
        b.Property(x => x.CommitmentArmId).HasMaxLength(512).IsRequired();
        b.Property(x => x.BenefitKind).HasMaxLength(32).IsRequired();
        b.Property(x => x.CommitmentOrderId).HasMaxLength(128);
        b.Property(x => x.CommitmentName).HasMaxLength(256);
        b.Property(x => x.SkuName).HasMaxLength(256);
        b.Property(x => x.ReservedResourceType).HasMaxLength(128);
        b.Property(x => x.RegionId).HasMaxLength(128);
        b.Property(x => x.RegionName).HasMaxLength(128);

        b.Property(x => x.CommitmentAmount).HasColumnType("decimal(38,10)");
        b.Property(x => x.CommitmentGrain).HasMaxLength(32);
        b.Property(x => x.CommitmentCurrency).HasMaxLength(16);

        b.Property(x => x.Term).HasMaxLength(16);
        b.Property(x => x.BillingPlan).HasMaxLength(32);
        b.Property(x => x.AppliedScopeType).HasMaxLength(64);
        b.Property(x => x.InstanceFlexibility).HasMaxLength(16);
        b.Property(x => x.ProvisioningState).HasMaxLength(64);
        b.Property(x => x.DisplayProvisioningState).HasMaxLength(64);

        b.Property(x => x.PurchaseDateUtc).HasColumnType("datetime2(3)");
        b.Property(x => x.EffectiveDateUtc).HasColumnType("datetime2(3)");
        b.Property(x => x.ExpiryDateUtc).HasColumnType("datetime2(3)");

        b.Property(x => x.RenewSourceArmId).HasMaxLength(512);
        b.Property(x => x.RenewDestinationArmId).HasMaxLength(512);

        b.Property(x => x.Utilization1DPercent).HasColumnType("decimal(9,4)");
        b.Property(x => x.Utilization7DPercent).HasColumnType("decimal(9,4)");
        b.Property(x => x.Utilization30DPercent).HasColumnType("decimal(9,4)");
        b.Property(x => x.UtilizationTrend).HasMaxLength(32);

        b.Property(x => x.LastSyncUtc)
            .HasColumnType("datetime2(3)")
            .HasDefaultValueSql("SYSUTCDATETIME()");

        b.HasIndex(x => x.CommitmentArmId)
            .HasDatabaseName("UX_AzureCommitment_ArmId")
            .IsUnique();

        b.HasIndex(x => x.BenefitKind)
            .HasDatabaseName("IX_AzureCommitment_BenefitKind");

        b.HasIndex(x => x.ExpiryDateUtc)
            .HasDatabaseName("IX_AzureCommitment_ExpiryDateUtc");
    }
}
