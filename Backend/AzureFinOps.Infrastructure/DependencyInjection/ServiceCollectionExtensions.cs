using AzureFinOps.Application.Costs.Abstractions;
using AzureFinOps.Application.Advisors.Abstractions;
using AzureFinOps.Application.Commitments.Abstractions;
using AzureFinOps.Application.VmCosts.Abstractions;
using AzureFinOps.Data;
using AzureFinOps.Infrastructure.Advisors;
using AzureFinOps.Infrastructure.Commitments;
using AzureFinOps.Infrastructure.Costs;
using AzureFinOps.Infrastructure.VmCosts;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace AzureFinOps.Infrastructure.DependencyInjection;

public static class ServiceCollectionExtensions
{
    public static IServiceCollection AddInfrastructure(this IServiceCollection services, IConfiguration configuration)
    {
        var connectionString = configuration.GetConnectionString("AzureFinOps")
            ?? Environment.GetEnvironmentVariable("AZUREFINOPS_CONNSTRING")
            ?? throw new InvalidOperationException(
                "Connection string 'AzureFinOps' was not found. Configure ConnectionStrings:AzureFinOps or AZUREFINOPS_CONNSTRING.");

        services.AddDbContext<AzureFinOpsDbContext>(options =>
        {
            options.UseSqlServer(connectionString, sql =>
            {
                sql.MigrationsHistoryTable("__EFMigrationsHistory", "cost");
            });
        });

        services.AddHttpClient("AzureManagementApi", client =>
        {
            client.Timeout = TimeSpan.FromSeconds(60);
        });

        services.AddScoped<ICostQueryService, CostQueryService>();
        services.AddScoped<IAdvisorQueryService, AdvisorQueryService>();
        services.AddScoped<ICommitmentQueryService, CommitmentQueryService>();
        services.AddScoped<IVmCostQueryService, VmCostQueryService>();
        return services;
    }
}