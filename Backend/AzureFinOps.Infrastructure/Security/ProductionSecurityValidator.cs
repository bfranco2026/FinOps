using System.Text.RegularExpressions;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;

namespace AzureFinOps.Infrastructure.Security;

/// <summary>
/// Startup checks that only apply in the Production environment: the app identity must come from Key Vault and
/// SQL Server must be reached with Windows integrated security (the gMSA of the app pool), never with a password.
/// </summary>
public static class ProductionSecurityValidator
{
    public const string KeyVaultUriKey = "KeyVault:Uri";
    public const string ConnectionStringName = "AzureFinOps";

    private static readonly string[] ForbiddenEnvironmentVariables = ["AZURE_TENANT_ID", "AZURE_CLIENT_ID", "AZURE_CLIENT_SECRET"];

    private static readonly Regex PasswordPattern = new(
        @"(^|;)\s*(password|pwd)\s*=",
        RegexOptions.IgnoreCase | RegexOptions.CultureInvariant | RegexOptions.Compiled);

    /// <summary>
    /// Returns every violation found. Always empty outside Production.
    /// </summary>
    public static IReadOnlyList<string> Validate(
        IConfiguration configuration,
        string environmentName,
        Func<string, string?> getEnvironmentVariable)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        ArgumentNullException.ThrowIfNull(getEnvironmentVariable);

        if (!string.Equals(environmentName, "Production", StringComparison.OrdinalIgnoreCase))
        {
            return Array.Empty<string>();
        }

        var errors = new List<string>();

        var vaultUri = configuration[KeyVaultUriKey];
        if (string.IsNullOrWhiteSpace(vaultUri))
        {
            errors.Add($"{KeyVaultUriKey} is not configured. Set the KeyVault__Uri environment variable in web.config (for example https://swm-kv-infra01.vault.azure.net/).");
        }
        else if (!TryParseVaultUri(vaultUri, out _))
        {
            errors.Add($"{KeyVaultUriKey} must be an absolute https URL such as https://swm-kv-infra01.vault.azure.net/.");
        }

        foreach (var name in ForbiddenEnvironmentVariables)
        {
            if (!string.IsNullOrEmpty(getEnvironmentVariable(name)))
            {
                errors.Add($"Environment variable {name} is set. In Production the app identity must come from Key Vault; remove {name} from web.config.");
            }
        }

        var connectionString = configuration.GetConnectionString(ConnectionStringName);
        if (string.IsNullOrWhiteSpace(connectionString))
        {
            errors.Add($"ConnectionStrings:{ConnectionStringName} is not configured. Set ConnectionStrings__{ConnectionStringName} in web.config with Integrated Security=True.");
        }
        else
        {
            if (PasswordPattern.IsMatch(connectionString))
            {
                errors.Add($"ConnectionStrings:{ConnectionStringName} contains a password. In Production SQL Server must be reached with Integrated Security (the app pool gMSA); remove User ID/Password.");
            }

            if (connectionString.Contains("REPLACE_WITH", StringComparison.OrdinalIgnoreCase))
            {
                errors.Add($"ConnectionStrings:{ConnectionStringName} still contains a REPLACE_WITH placeholder.");
            }

            if (!UsesIntegratedSecurity(connectionString))
            {
                errors.Add($"ConnectionStrings:{ConnectionStringName} must use Integrated Security=True (or Trusted_Connection=True) in Production.");
            }
        }

        return errors;
    }

    /// <summary>
    /// Throws <see cref="InvalidOperationException"/> listing every violation (Production only).
    /// </summary>
    public static void EnsureValid(
        IConfiguration configuration,
        string environmentName,
        Func<string, string?> getEnvironmentVariable)
    {
        var errors = Validate(configuration, environmentName, getEnvironmentVariable);
        if (errors.Count > 0)
        {
            throw new InvalidOperationException(
                "AzureFinOps API refused to start: the Production security configuration is invalid."
                + Environment.NewLine + " - " + string.Join(Environment.NewLine + " - ", errors));
        }
    }

    public static bool TryParseVaultUri(string? value, out Uri? uri)
    {
        uri = null;
        if (string.IsNullOrWhiteSpace(value)
            || !Uri.TryCreate(value.Trim(), UriKind.Absolute, out var parsed)
            || parsed.Scheme != Uri.UriSchemeHttps)
        {
            return false;
        }

        uri = parsed;
        return true;
    }

    private static bool UsesIntegratedSecurity(string connectionString)
    {
        try
        {
            return new SqlConnectionStringBuilder(connectionString).IntegratedSecurity;
        }
        catch (Exception ex) when (ex is ArgumentException or FormatException or KeyNotFoundException)
        {
            return false;
        }
    }
}
