using AzureFinOps.Data.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace AzureFinOps.Data.Configurations;

/// <summary>
/// Mapeamento Fluent API da tabela cost.CostFact, incluindo tipos decimais
/// precisos, colunas de tag e todos os indices previstos no schema.
/// </summary>
public class CostFactConfiguration : IEntityTypeConfiguration<CostFact>
{
    public void Configure(EntityTypeBuilder<CostFact> b)
    {
        b.ToTable("CostFact", schema: "cost");

        b.HasKey(x => x.CostFactId)
            .IsClustered(false); // PK nonclustered; clustered vai na data (abaixo)

        b.Property(x => x.CostFactId).ValueGeneratedOnAdd();

        b.Property(x => x.ChargePeriodStart).HasColumnType("date").IsRequired();
        b.Property(x => x.ChargePeriodEnd).HasColumnType("date");
        b.Property(x => x.BillingPeriod).HasColumnType("char(6)");

        b.Property(x => x.ProviderName).HasMaxLength(128);

        b.Property(x => x.SubscriptionId).HasMaxLength(256);
        b.Property(x => x.SubscriptionName).HasMaxLength(256);
        b.Property(x => x.ResourceGroup).HasMaxLength(256);
        b.Property(x => x.ResourceId).HasMaxLength(1024);
        b.Property(x => x.ResourceName).HasMaxLength(512);
        b.Property(x => x.ResourceType).HasMaxLength(256);

        b.Property(x => x.ServiceCategory).HasMaxLength(128);
        b.Property(x => x.ServiceName).HasMaxLength(256);
        b.Property(x => x.ChargeCategory).HasMaxLength(64);
        b.Property(x => x.ChargeDescription).HasMaxLength(1024);

        b.Property(x => x.RegionId).HasMaxLength(128);
        b.Property(x => x.RegionName).HasMaxLength(128);

        // Metricas monetarias: precisao alta para evitar arredondamentos
        b.Property(x => x.BilledCost).HasColumnType("decimal(38,10)");
        b.Property(x => x.EffectiveCost).HasColumnType("decimal(38,10)");
        b.Property(x => x.ListCost).HasColumnType("decimal(38,10)");
        b.Property(x => x.ContractedCost).HasColumnType("decimal(38,10)");
        b.Property(x => x.BillingCurrency).HasMaxLength(16);

        b.Property(x => x.PricingQuantity).HasColumnType("decimal(38,10)");
        b.Property(x => x.PricingUnit).HasMaxLength(128);

        b.Property(x => x.CommitmentDiscountId).HasMaxLength(512);
        b.Property(x => x.CommitmentDiscountName).HasMaxLength(256);
        b.Property(x => x.CommitmentDiscountType).HasMaxLength(128);
        b.Property(x => x.CommitmentDiscountCategory).HasMaxLength(128);
        b.Property(x => x.CommitmentDiscountStatus).HasMaxLength(32);
        b.Property(x => x.CommitmentDiscountQuantity).HasColumnType("decimal(38,10)");
        b.Property(x => x.CommitmentDiscountUnit).HasMaxLength(64);

        b.Property(x => x.SkuId).HasMaxLength(256);
        b.Property(x => x.SkuPriceId).HasMaxLength(256);
        b.Property(x => x.PricingCategory).HasMaxLength(64);

        b.Property(x => x.ConsumedQuantity).HasColumnType("decimal(38,10)");
        b.Property(x => x.SkuMeter).HasMaxLength(256);
        b.Property(x => x.SkuMeterCategory).HasMaxLength(128);

        b.Property(x => x.TagEnvironment).HasColumnName("Tag_Environment").HasMaxLength(128);
        b.Property(x => x.TagApplication).HasColumnName("Tag_Application").HasMaxLength(128);
        b.Property(x => x.TagCostCenter).HasColumnName("Tag_CostCenter").HasMaxLength(128);
        b.Property(x => x.TagOwner).HasColumnName("Tag_Owner").HasMaxLength(128);
        b.Property(x => x.TagsJson).HasColumnType("nvarchar(max)");

        b.Property(x => x.SourceBlobPath).HasMaxLength(1024);
        b.Property(x => x.RowHash).HasColumnType("varbinary(32)");
        b.Property(x => x.LoadedAtUtc)
            .HasColumnType("datetime2(3)")
            .HasDefaultValueSql("SYSUTCDATETIME()");

        // Indice clusterizado por data (ranges mensais)
        b.HasIndex(x => x.ChargePeriodStart)
            .HasDatabaseName("CIX_CostFact_Period")
            .IsClustered();

        b.HasIndex(x => new { x.SubscriptionId, x.ChargePeriodStart })
            .HasDatabaseName("IX_CostFact_Subscription")
            .IncludeProperties(x => new { x.BilledCost, x.EffectiveCost });

        b.HasIndex(x => new { x.ResourceGroup, x.ChargePeriodStart })
            .HasDatabaseName("IX_CostFact_ResourceGroup")
            .IncludeProperties(x => new { x.BilledCost, x.EffectiveCost });

        b.HasIndex(x => new { x.ServiceCategory, x.ServiceName, x.ChargePeriodStart })
            .HasDatabaseName("IX_CostFact_Service")
            .IncludeProperties(x => x.BilledCost);

        b.HasIndex(x => new { x.TagApplication, x.ChargePeriodStart })
            .HasDatabaseName("IX_CostFact_TagApp")
            .IncludeProperties(x => new { x.BilledCost, x.EffectiveCost });

        b.HasIndex(x => new { x.CommitmentDiscountId, x.ChargePeriodStart })
            .HasDatabaseName("IX_CostFact_Commitment")
            .IncludeProperties(x => new { x.ResourceId, x.EffectiveCost, x.ListCost, x.CommitmentDiscountStatus });

        // Dedupe por hash (idempotencia) - unico e filtrado
        b.HasIndex(x => x.RowHash)
            .HasDatabaseName("UX_CostFact_RowHash")
            .IsUnique()
            .HasFilter("[RowHash] IS NOT NULL");
    }
}
