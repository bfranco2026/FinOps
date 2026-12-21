namespace AzureFinOps.Infrastructure.Security;

/// <summary>
/// The three values of the FinOps app registration (client credentials flow).
/// <see cref="ToString"/> never prints the client secret.
/// </summary>
public sealed class AppRegistrationSecrets
{
    public AppRegistrationSecrets(string? tenantId, string? clientId, string? clientSecret)
    {
        TenantId = tenantId;
        ClientId = clientId;
        ClientSecret = clientSecret;
    }

    public string? TenantId { get; }

    public string? ClientId { get; }

    public string? ClientSecret { get; }

    public override string ToString() => $"TenantId={TenantId}, ClientId={ClientId}, ClientSecret=***";
}

/// <summary>
/// Reads the app registration values from a secret store (Azure Key Vault in production).
/// </summary>
public interface IAppRegistrationSecretSource
{
    /// <summary>Human readable origin used in log messages (for example the vault URI). Never contains secrets.</summary>
    string Description { get; }

    /// <summary>Names of the secrets read, for log messages.</summary>
    IReadOnlyList<string> SecretNames { get; }

    AppRegistrationSecrets Load(CancellationToken cancellationToken);

    Task<AppRegistrationSecrets> LoadAsync(CancellationToken cancellationToken);
}
