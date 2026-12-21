using AzureFinOps.Application.Costs.Abstractions;
using AzureFinOps.Application.Advisors.Abstractions;
using AzureFinOps.Application.Commitments.Abstractions;
using AzureFinOps.Application.VmCosts.Abstractions;
using AzureFinOps.Data;
using AzureFinOps.Infrastructure.Advisors;
using AzureFinOps.Infrastructure.Commitments;
using AzureFinOps.Infrastructure.Costs;
using AzureFinOps.Infrastructure.Security;
using AzureFinOps.Infrastructure.VmCosts;
using Azure.Core;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;

namespace AzureFinOps.Infrastructure.DependencyInjection;

public static class ServiceCollectionExtensions
{
    /// <param name="services">Service collection.</param>
    /// <param name="configuration">Application configuration.</param>
    /// <param name="isProduction">
    /// True in the Production environment: the AZUREFINOPS_CONNSTRING fallback is ignored and the Azure app identity
    /// must come from Key Vault (KeyVault:Uri).
    /// </param>
    public static IServiceCollection AddInfrastructure(this IServiceCollection services, IConfiguration configuration, bool isProduction)
    {
        var connectionString = configuration.GetConnectionString("AzureFinOps");
        if (string.IsNullOrWhiteSpace(connectionString) && !isProduction)
        {
            connectionString = Environment.GetEnvironmentVariable("AZUREFINOPS_CONNSTRING");
        }

        if (string.IsNullOrWhiteSpace(connectionString))
        {
            throw new InvalidOperationException(isProduction
                ? "Connection string 'AzureFinOps' was not found. Configure ConnectionStrings__AzureFinOps in web.config."
                : "Connection string 'AzureFinOps' was not found. Configure ConnectionStrings:AzureFinOps or AZUREFINOPS_CONNSTRING.");
        }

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

        // Credential for Azure Resource Manager (Cost Management forecast). Created once; the Key Vault variant only
        // reads the vault on the first token request, so the vault is never a startup dependency.
        services.AddSingleton<TokenCredential>(sp =>
            AzureCredentialFactory.Create(configuration, isProduction, sp.GetRequiredService<ILoggerFactory>()));

        services.AddScoped<ICostQueryService, CostQueryService>();
        services.AddScoped<IAdvisorQueryService, AdvisorQueryService>();
        services.AddScoped<ICommitmentQueryService, CommitmentQueryService>();
        services.AddScoped<IVmCostQueryService, VmCostQueryService>();
        return services;
    }
}