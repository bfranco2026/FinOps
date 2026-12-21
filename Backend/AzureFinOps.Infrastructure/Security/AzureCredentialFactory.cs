using Azure.Core;
using Azure.Identity;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;

namespace AzureFinOps.Infrastructure.Security;

/// <summary>
/// Chooses the <see cref="TokenCredential"/> used for Azure Resource Manager calls (Cost Management forecast).
/// </summary>
public static class AzureCredentialFactory
{
    /// <summary>
    /// <list type="bullet">
    /// <item>KeyVault:Uri configured: app registration read from Key Vault; the vault is reached with the managed
    /// identity of the Azure Arc server in Production, with DefaultAzureCredential (az login) elsewhere.</item>
    /// <item>KeyVault:Uri not configured outside Production: DefaultAzureCredential (local development).</item>
    /// <item>KeyVault:Uri not configured in Production: rejected.</item>
    /// </list>
    /// No network call is made here; the vault is read on the first token request.
    /// </summary>
    public static TokenCredential Create(IConfiguration configuration, bool isProduction, ILoggerFactory loggerFactory)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        ArgumentNullException.ThrowIfNull(loggerFactory);

        var rawVaultUri = configuration[ProductionSecurityValidator.KeyVaultUriKey];
        if (string.IsNullOrWhiteSpace(rawVaultUri))
        {
            if (isProduction)
            {
                throw new InvalidOperationException(
                    $"{ProductionSecurityValidator.KeyVaultUriKey} is required in Production. Set the KeyVault__Uri environment variable in web.config.");
            }

            return new DefaultAzureCredential();
        }

        if (!ProductionSecurityValidator.TryParseVaultUri(rawVaultUri, out var vaultUri))
        {
            throw new InvalidOperationException(
                $"{ProductionSecurityValidator.KeyVaultUriKey} must be an absolute https URL such as https://swm-kv-infra01.vault.azure.net/.");
        }

        var source = new KeyVaultAppRegistrationSecretSource(vaultUri!, CreateVaultCredential(isProduction));
        return new KeyVaultAppRegistrationCredential(source, loggerFactory.CreateLogger<KeyVaultAppRegistrationCredential>());
    }

    /// <summary>
    /// Production: only the managed identity of the Azure Arc server. Elsewhere: the developer sign-in.
    /// </summary>
    public static TokenCredential CreateVaultCredential(bool isProduction)
        => isProduction ? new ManagedIdentityCredential(ManagedIdentityId.SystemAssigned) : new DefaultAzureCredential();
}
