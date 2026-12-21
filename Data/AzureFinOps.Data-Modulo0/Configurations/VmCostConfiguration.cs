using AzureFinOps.Data.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace AzureFinOps.Data.Configurations;

// Mapeamentos do modulo Custo por VM. Ver Entities/VmCost.cs.

public class VmInventorySnapshotConfiguration : IEntityTypeConfiguration<VmInventorySnapshot>
{
    public void Configure(EntityTypeBuilder<VmInventorySnapshot> b)
    {
        b.ToTable("VmInventorySnapshot", schema: "cost");
        b.HasKey(x => x.VmInventorySnapshotId);
        b.Property(x => x.VmInventorySnapshotId).ValueGeneratedOnAdd();
        b.Property(x => x.SnapshotDate).HasColumnType("date");
        b.Property(x => x.VmResourceId).HasMaxLength(1024).IsRequired();
        b.Property(x => x.VmName).HasMaxLength(256).IsRequired();
        b.Property(x => x.SubscriptionId).HasMaxLength(256);
        b.Property(x => x.SubscriptionName).HasMaxLength(256);
        b.Property(x => x.ResourceGroup).HasMaxLength(256);
        b.Property(x => x.Location).HasMaxLength(128);
        b.Property(x => x.Size).HasMaxLength(128);
        b.Property(x => x.TagApplication).HasMaxLength(256);
        b.Property(x => x.TagEnv).HasMaxLength(128);
        b.Property(x => x.CollectedAtUtc)
            .HasColumnType("datetime2(3)")
            .HasDefaultValueSql("SYSUTCDATETIME()");
        b.HasIndex(x => x.SnapshotDate).HasDatabaseName("IX_VmInventorySnapshot_Date");
    }
}

public class VmResourceRelationConfiguration : IEntityTypeConfiguration<VmResourceRelation>
{
    public void Configure(EntityTypeBuilder<VmResourceRelation> b)
    {
        b.ToTable("VmResourceRelation", schema: "cost");
        b.HasKey(x => x.VmResourceRelationId);
        b.Property(x => x.VmResourceRelationId).ValueGeneratedOnAdd();
        b.Property(x => x.SnapshotDate).HasColumnType("date");
        b.Property(x => x.VmResourceId).HasMaxLength(1024).IsRequired();
        b.Property(x => x.ResourceId).HasMaxLength(1024).IsRequired();
        b.Property(x => x.Relation).HasColumnType("varchar(16)").IsRequired();
        b.Property(x => x.ResourceName).HasMaxLength(512);
        b.HasIndex(x => x.SnapshotDate).HasDatabaseName("IX_VmResourceRelation_Date");
    }
}

public class VmBackupItemConfiguration : IEntityTypeConfiguration<VmBackupItem>
{
    public void Configure(EntityTypeBuilder<VmBackupItem> b)
    {
        b.ToTable("VmBackupItem", schema: "cost");
        b.HasKey(x => x.VmBackupItemId);
        b.Property(x => x.VmBackupItemId).ValueGeneratedOnAdd();
        b.Property(x => x.SnapshotDate).HasColumnType("date");
        b.Property(x => x.VaultName).HasMaxLength(256).IsRequired();
        b.Property(x => x.VaultSubscriptionName).HasMaxLength(256);
        b.Property(x => x.ProtectedItemName).HasMaxLength(256);
        b.Property(x => x.SourceResourceId).HasMaxLength(1024);
        b.Property(x => x.ProtectionState).HasMaxLength(64);
        b.HasIndex(x => x.SnapshotDate).HasDatabaseName("IX_VmBackupItem_Date");
    }
}

public class VmCostPeriodSummaryConfiguration : IEntityTypeConfiguration<VmCostPeriodSummary>
{
    public void Configure(EntityTypeBuilder<VmCostPeriodSummary> b)
    {
        b.ToTable("VmCostPeriodSummary", schema: "cost");
        b.HasKey(x => x.BillingPeriod);
        b.Property(x => x.BillingPeriod).HasColumnType("char(6)");
        b.Property(x => x.Status).HasColumnType("varchar(16)").IsRequired();
        b.Property(x => x.TotalBilled).HasColumnType("decimal(38,10)");
        b.Property(x => x.Allocated).HasColumnType("decimal(38,10)");
        b.Property(x => x.Unallocated).HasColumnType("decimal(38,10)");
        b.Property(x => x.Difference).HasColumnType("decimal(38,10)");
        b.Property(x => x.ClosedOnDate).HasColumnType("date");
        b.Property(x => x.ComputedAtUtc).HasColumnType("datetime2(3)");
        b.Property(x => x.SourceRunsJson).HasColumnType("nvarchar(max)");
        b.Property(x => x.InventoryCoverage).HasColumnType("varchar(16)").IsRequired();
        b.Property(x => x.InventorySnapshotFrom).HasColumnType("date");
        b.Property(x => x.InventorySnapshotTo).HasColumnType("date");
        b.Property(x => x.ReservationOrdersWithoutPurchaseJson).HasColumnType("nvarchar(max)");
        b.Property(x => x.StatusMessage).HasColumnType("nvarchar(2000)");
    }
}

public class VmCostPeriodVmConfiguration : IEntityTypeConfiguration<VmCostPeriodVm>
{
    public void Configure(EntityTypeBuilder<VmCostPeriodVm> b)
    {
        b.ToTable("VmCostPeriodVm", schema: "cost");
        b.HasKey(x => x.VmCostPeriodVmId);
        b.Property(x => x.VmCostPeriodVmId).ValueGeneratedOnAdd();
        b.Property(x => x.BillingPeriod).HasColumnType("char(6)").IsRequired();
        b.Property(x => x.VmResourceId).HasMaxLength(1024).IsRequired();
        b.Property(x => x.VmName).HasMaxLength(256).IsRequired();
        b.Property(x => x.SubscriptionName).HasMaxLength(256);
        b.Property(x => x.ResourceGroup).HasMaxLength(256);
        b.Property(x => x.Application).HasMaxLength(256);
        b.Property(x => x.Env).HasMaxLength(128);
        b.Property(x => x.Size).HasMaxLength(128);
        b.HasIndex(x => x.BillingPeriod).HasDatabaseName("IX_VmCostPeriodVm_Period");
    }
}

public class VmCostAllocationConfiguration : IEntityTypeConfiguration<VmCostAllocation>
{
    public void Configure(EntityTypeBuilder<VmCostAllocation> b)
    {
        b.ToTable("VmCostAllocation", schema: "cost");
        b.HasKey(x => x.VmCostAllocationId);
        b.Property(x => x.VmCostAllocationId).ValueGeneratedOnAdd();
        b.Property(x => x.BillingPeriod).HasColumnType("char(6)").IsRequired();
        b.Property(x => x.VmResourceId).HasMaxLength(1024).IsRequired();
        b.Property(x => x.Category).HasMaxLength(64).IsRequired();
        b.Property(x => x.ResourceId).HasMaxLength(1024);
        b.Property(x => x.ResourceName).HasMaxLength(512);
        b.Property(x => x.Cost).HasColumnType("decimal(38,10)");
        b.Property(x => x.Note).HasMaxLength(512);
        b.HasIndex(x => x.BillingPeriod)
            .HasDatabaseName("IX_VmCostAllocation_Period")
            .IncludeProperties(x => new { x.Category, x.Cost });
    }
}

public class VmCostUnallocatedConfiguration : IEntityTypeConfiguration<VmCostUnallocated>
{
    public void Configure(EntityTypeBuilder<VmCostUnallocated> b)
    {
        b.ToTable("VmCostUnallocated", schema: "cost");
        b.HasKey(x => x.VmCostUnallocatedId);
        b.Property(x => x.VmCostUnallocatedId).ValueGeneratedOnAdd();
        b.Property(x => x.BillingPeriod).HasColumnType("char(6)").IsRequired();
        b.Property(x => x.Reason).HasMaxLength(128).IsRequired();
        b.Property(x => x.SubscriptionName).HasMaxLength(256);
        b.Property(x => x.ResourceType).HasMaxLength(256);
        b.Property(x => x.ResourceName).HasMaxLength(1024);
        b.Property(x => x.Cost).HasColumnType("decimal(38,10)");
        b.HasIndex(x => x.BillingPeriod).HasDatabaseName("IX_VmCostUnallocated_Period");
    }
}
