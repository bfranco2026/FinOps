using Azure.Identity;
using AzureFinOps.Infrastructure.Security;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging.Abstractions;

namespace AzureFinOps.Tests.Security;

public class AzureCredentialFactoryTests
{
    private static IConfiguration Config(string? vaultUri)
    {
        var values = new Dictionary<string, string?>();
        if (vaultUri is not null) values["KeyVault:Uri"] = vaultUri;
        return new ConfigurationBuilder().AddInMemoryCollection(values).Build();
    }

    [Theory]
    [InlineData(true, typeof(ManagedIdentityCredential))]
    [InlineData(false, typeof(DefaultAzureCredential))]
    public void Vault_uri_configured_uses_key_vault_credential(bool isProduction, Type expectedVaultCredential)
    {
        var credential = AzureCredentialFactory.Create(
            Config("https://swm-kv-infra01.vault.azure.net/"), isProduction, NullLoggerFactory.Instance);

        var kv = Assert.IsType<KeyVaultAppRegistrationCredential>(credential);
        var source = Assert.IsType<KeyVaultAppRegistrationSecretSource>(kv.Source);
        Assert.Equal(new Uri("https://swm-kv-infra01.vault.azure.net/"), source.VaultUri);
        Assert.IsType(expectedVaultCredential, source.VaultCredential);
        Assert.Equal(
            ["FinOps--Azure--TenantId", "FinOps--Azure--ClientId", "FinOps--Azure--ClientSecret"],
            source.SecretNames);
    }

    [Fact]
    public void No_vault_uri_outside_production_keeps_default_credential()
    {
        var credential = AzureCredentialFactory.Create(Config(null), isProduction: false, NullLoggerFactory.Instance);
        Assert.IsType<DefaultAzureCredential>(credential);
    }

    [Fact]
    public void No_vault_uri_in_production_throws()
    {
        var ex = Assert.Throws<InvalidOperationException>(
            () => AzureCredentialFactory.Create(Config(null), isProduction: true, NullLoggerFactory.Instance));
        Assert.Contains("KeyVault:Uri", ex.Message);
    }

    [Theory]
    [InlineData("http://swm-kv-infra01.vault.azure.net/", false)]
    [InlineData("not a uri", false)]
    [InlineData("http://swm-kv-infra01.vault.azure.net/", true)]
    public void Invalid_vault_uri_throws(string vaultUri, bool isProduction)
    {
        var ex = Assert.Throws<InvalidOperationException>(
            () => AzureCredentialFactory.Create(Config(vaultUri), isProduction, NullLoggerFactory.Instance));
        Assert.Contains("https", ex.Message);
    }
}
