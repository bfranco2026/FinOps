using Azure.Core;
using Azure.Security.KeyVault.Secrets;

namespace AzureFinOps.Infrastructure.Security;

/// <summary>
/// Reads exactly three secrets from Azure Key Vault. The vault is shared with other applications,
/// so no other secret name is ever requested.
/// </summary>
public sealed class KeyVaultAppRegistrationSecretSource : IAppRegistrationSecretSource
{
    public const string TenantIdSecretName = "FinOps--Azure--TenantId";
    public const string ClientIdSecretName = "FinOps--Azure--ClientId";
    public const string ClientSecretSecretName = "FinOps--Azure--ClientSecret";

    private static readonly string[] Names = [TenantIdSecretName, ClientIdSecretName, ClientSecretSecretName];

    private readonly SecretClient _client;

    public KeyVaultAppRegistrationSecretSource(Uri vaultUri, TokenCredential vaultCredential)
    {
        VaultUri = vaultUri ?? throw new ArgumentNullException(nameof(vaultUri));
        VaultCredential = vaultCredential ?? throw new ArgumentNullException(nameof(vaultCredential));
        _client = new SecretClient(vaultUri, vaultCredential);
    }

    public Uri VaultUri { get; }

    /// <summary>Credential used to reach the vault (managed identity in production).</summary>
    public TokenCredential VaultCredential { get; }

    public string Description => $"Key Vault {VaultUri}";

    public IReadOnlyList<string> SecretNames => Names;

    public AppRegistrationSecrets Load(CancellationToken cancellationToken)
    {
        return new AppRegistrationSecrets(
            _client.GetSecret(TenantIdSecretName, cancellationToken: cancellationToken).Value.Value,
            _client.GetSecret(ClientIdSecretName, cancellationToken: cancellationToken).Value.Value,
            _client.GetSecret(ClientSecretSecretName, cancellationToken: cancellationToken).Value.Value);
    }

    public async Task<AppRegistrationSecrets> LoadAsync(CancellationToken cancellationToken)
    {
        var tenant = await _client.GetSecretAsync(TenantIdSecretName, cancellationToken: cancellationToken).ConfigureAwait(false);
        var client = await _client.GetSecretAsync(ClientIdSecretName, cancellationToken: cancellationToken).ConfigureAwait(false);
        var secret = await _client.GetSecretAsync(ClientSecretSecretName, cancellationToken: cancellationToken).ConfigureAwait(false);
        return new AppRegistrationSecrets(tenant.Value.Value, client.Value.Value, secret.Value.Value);
    }
}
