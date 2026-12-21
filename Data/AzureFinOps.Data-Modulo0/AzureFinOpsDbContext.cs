using AzureFinOps.Data.Entities;
using Microsoft.EntityFrameworkCore;

namespace AzureFinOps.Data;

/// <summary>
/// DbContext do AzureFinOps (Modulo 0 - Fundacao de Dados).
///
/// Portabilidade: usa apenas recursos padrao do SQL Server (roda on-prem,
/// em VM ou RDS). Nada especifico de Azure SQL.
///
/// As tabelas sao geradas por migrations. Views, funcao e stored procedure
/// sao versionadas via migrationBuilder.Sql (ver a migration InitialCreate),
/// para entrarem tanto nas migrations (ambientes em uso) quanto no script
/// exportado (novos ambientes).
/// </summary>
public class AzureFinOpsDbContext : DbContext
{
    public AzureFinOpsDbContext(DbContextOptions<AzureFinOpsDbContext> options)
        : base(options)
    {
    }

    public DbSet<CostFact> CostFacts => Set<CostFact>();
    public DbSet<AzureInventory> AzureInventories => Set<AzureInventory>();
    public DbSet<AzureCommitment> AzureCommitments => Set<AzureCommitment>();
    public DbSet<AzureRetailPrice> AzureRetailPrices => Set<AzureRetailPrice>();
    public DbSet<FocusStaging> FocusStaging => Set<FocusStaging>();
    public DbSet<IngestionLog> IngestionLogs => Set<IngestionLog>();

    // Modulo Custo por VM
    public DbSet<VmInventorySnapshot> VmInventorySnapshots => Set<VmInventorySnapshot>();
    public DbSet<VmResourceRelation> VmResourceRelations => Set<VmResourceRelation>();
    public DbSet<VmBackupItem> VmBackupItems => Set<VmBackupItem>();
    public DbSet<VmCostPeriodSummary> VmCostPeriodSummaries => Set<VmCostPeriodSummary>();
    public DbSet<VmCostPeriodVm> VmCostPeriodVms => Set<VmCostPeriodVm>();
    public DbSet<VmCostAllocation> VmCostAllocations => Set<VmCostAllocation>();
    public DbSet<VmCostUnallocated> VmCostUnallocated => Set<VmCostUnallocated>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);

        // Aplica todas as IEntityTypeConfiguration deste assembly
        modelBuilder.ApplyConfigurationsFromAssembly(typeof(AzureFinOpsDbContext).Assembly);
    }
}
