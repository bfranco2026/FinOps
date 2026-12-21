using AzureFinOps.Data.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace AzureFinOps.Data.Configurations;

/// <summary>
/// Mapeamento da tabela de staging cost.Focus_Staging. Colunas em texto para
/// tolerar variacoes de versao FOCUS e problemas de locale/decimal.
/// </summary>
public class FocusStagingConfiguration : IEntityTypeConfiguration<FocusStaging>
{
    public void Configure(EntityTypeBuilder<FocusStaging> b)
    {
        b.ToTable("Focus_Staging", schema: "cost");

        b.HasKey(x => x.StagingId);
        b.Property(x => x.StagingId).ValueGeneratedOnAdd();

        b.Property(x => x.BilledCost).HasColumnType("nvarchar(64)");
        b.Property(x => x.EffectiveCost).HasColumnType("nvarchar(64)");
        b.Property(x => x.ListCost).HasColumnType("nvarchar(64)");
        b.Property(x => x.ContractedCost).HasColumnType("nvarchar(64)");
        b.Property(x => x.BillingAccountId).HasColumnType("nvarchar(256)");
        b.Property(x => x.BillingAccountName).HasColumnType("nvarchar(256)");
        b.Property(x => x.BillingCurrency).HasColumnType("nvarchar(16)");
        b.Property(x => x.BillingPeriodStart).HasColumnType("nvarchar(64)");
        b.Property(x => x.BillingPeriodEnd).HasColumnType("nvarchar(64)");

        b.Property(x => x.ChargePeriodStart).HasColumnType("nvarchar(64)");
        b.Property(x => x.ChargePeriodEnd).HasColumnType("nvarchar(64)");

        b.Property(x => x.ChargeCategory).HasColumnType("nvarchar(64)");
        b.Property(x => x.ChargeClass).HasColumnType("nvarchar(64)");
        b.Property(x => x.ChargeDescription).HasColumnType("nvarchar(1024)");
        b.Property(x => x.ChargeFrequency).HasColumnType("nvarchar(64)");

        b.Property(x => x.SubAccountId).HasColumnType("nvarchar(256)");
        b.Property(x => x.SubAccountName).HasColumnType("nvarchar(256)");

        b.Property(x => x.ServiceCategory).HasColumnType("nvarchar(128)");
        b.Property(x => x.ServiceName).HasColumnType("nvarchar(256)");

        b.Property(x => x.ResourceId).HasColumnType("nvarchar(1024)");
        b.Property(x => x.ResourceName).HasColumnType("nvarchar(512)");
        b.Property(x => x.ResourceType).HasColumnType("nvarchar(256)");
        b.Property(x => x.RegionId).HasColumnType("nvarchar(128)");
        b.Property(x => x.RegionName).HasColumnType("nvarchar(128)");
        b.Property(x => x.AvailabilityZone).HasColumnType("nvarchar(128)");

        b.Property(x => x.ConsumedQuantity).HasColumnType("nvarchar(64)");
        b.Property(x => x.ConsumedUnit).HasColumnType("nvarchar(128)");
        b.Property(x => x.PricingQuantity).HasColumnType("nvarchar(64)");
        b.Property(x => x.PricingUnit).HasColumnType("nvarchar(128)");
        b.Property(x => x.ListUnitPrice).HasColumnType("nvarchar(64)");
        b.Property(x => x.ContractedUnitPrice).HasColumnType("nvarchar(64)");

        b.Property(x => x.CommitmentDiscountId).HasColumnType("nvarchar(512)");
        b.Property(x => x.CommitmentDiscountName).HasColumnType("nvarchar(256)");
        b.Property(x => x.CommitmentDiscountType).HasColumnType("nvarchar(128)");
        b.Property(x => x.CommitmentDiscountCategory).HasColumnType("nvarchar(128)");
        b.Property(x => x.CommitmentDiscountStatus).HasColumnType("nvarchar(32)");
        b.Property(x => x.CommitmentDiscountQuantity).HasColumnType("nvarchar(64)");
        b.Property(x => x.CommitmentDiscountUnit).HasColumnType("nvarchar(64)");

        b.Property(x => x.SkuId).HasColumnType("nvarchar(256)");
        b.Property(x => x.SkuPriceId).HasColumnType("nvarchar(256)");
        b.Property(x => x.PricingCategory).HasColumnType("nvarchar(64)");
        b.Property(x => x.SkuMeter).HasColumnType("nvarchar(256)");
        b.Property(x => x.SkuMeterCategory).HasColumnName("x_SkuMeterCategory").HasColumnType("nvarchar(128)");

        b.Property(x => x.ProviderName).HasColumnType("nvarchar(128)");
        b.Property(x => x.PublisherName).HasColumnType("nvarchar(256)");
        b.Property(x => x.InvoiceIssuerName).HasColumnType("nvarchar(256)");

        b.Property(x => x.Tags).HasColumnType("nvarchar(max)");

        b.Property(x => x.SourceBlobPath).HasColumnType("nvarchar(1024)");
        b.Property(x => x.LoadedAtUtc)
            .HasColumnType("datetime2(3)")
            .HasDefaultValueSql("SYSUTCDATETIME()");

        b.HasIndex(x => x.SourceBlobPath)
            .HasDatabaseName("IX_Focus_Staging_Blob");
    }
}
