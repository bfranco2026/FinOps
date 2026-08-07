using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Design;

namespace AzureFinOps.Data;

/// <summary>
/// Factory usada pelo EF CLI (dotnet ef) em tempo de design para criar o
/// DbContext sem precisar subir a aplicacao. A connection string real vem de
/// configuracao/ambiente na API; aqui usamos uma padrao (sobreponivel via
/// variavel de ambiente AZUREFINOPS_CONNSTRING).
/// </summary>
public class DesignTimeDbContextFactory : IDesignTimeDbContextFactory<AzureFinOpsDbContext>
{
    public AzureFinOpsDbContext CreateDbContext(string[] args)
    {
        var conn = Environment.GetEnvironmentVariable("AZUREFINOPS_CONNSTRING")
            ?? "Server=localhost;Database=FinOps;Trusted_Connection=True;TrustServerCertificate=True;";

        var options = new DbContextOptionsBuilder<AzureFinOpsDbContext>()
            .UseSqlServer(conn, sql =>
            {
                sql.MigrationsHistoryTable("__EFMigrationsHistory", "cost");
            })
            .Options;

        return new AzureFinOpsDbContext(options);
    }
}
