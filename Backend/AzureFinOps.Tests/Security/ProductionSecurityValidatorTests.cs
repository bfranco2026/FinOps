using AzureFinOps.Infrastructure.Security;
using Microsoft.Extensions.Configuration;

namespace AzureFinOps.Tests.Security;

public class ProductionSecurityValidatorTests
{
    private const string GoodConnection = "Server=sql01;Database=FinOps;Integrated Security=True;Encrypt=True;TrustServerCertificate=True";
    private const string GoodVault = "https://swm-kv-infra01.vault.azure.net/";

    private static IConfiguration Config(string? vaultUri = GoodVault, string? connection = GoodConnection)
    {
        var values = new Dictionary<string, string?>();
        if (vaultUri is not null) values["KeyVault:Uri"] = vaultUri;
        if (connection is not null) values["ConnectionStrings:AzureFinOps"] = connection;
        return new ConfigurationBuilder().AddInMemoryCollection(values).Build();
    }

    private static Func<string, string?> Env(params (string Name, string Value)[] vars)
    {
        var map = vars.ToDictionary(v => v.Name, v => (string?)v.Value);
        return name => map.TryGetValue(name, out var v) ? v : null;
    }

    [Fact]
    public void Production_with_secure_configuration_has_no_errors()
    {
        Assert.Empty(ProductionSecurityValidator.Validate(Config(), "Production", Env()));
    }

    [Theory]
    [InlineData("Server=sql01;Database=FinOps;Integrated Security=SSPI;Encrypt=True")]
    [InlineData("Server=sql01;Database=FinOps;Trusted_Connection=True")]
    [InlineData("Data Source=sql01;Initial Catalog=FinOps;Integrated Security=true")]
    public void Production_accepts_integrated_security_variants(string connection)
    {
        Assert.Empty(ProductionSecurityValidator.Validate(Config(connection: connection), "Production", Env()));
    }

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("http://swm-kv-infra01.vault.azure.net/")]
    [InlineData("swm-kv-infra01")]
    public void Production_requires_https_vault_uri(string? vaultUri)
    {
        var errors = ProductionSecurityValidator.Validate(Config(vaultUri: vaultUri), "Production", Env());
        Assert.Single(errors);
        Assert.Contains("KeyVault:Uri", errors[0]);
    }

    [Theory]
    [InlineData("AZURE_TENANT_ID")]
    [InlineData("AZURE_CLIENT_ID")]
    [InlineData("AZURE_CLIENT_SECRET")]
    public void Production_rejects_app_identity_environment_variables(string name)
    {
        var errors = ProductionSecurityValidator.Validate(Config(), "Production", Env((name, "x")));
        Assert.Single(errors);
        Assert.Contains(name, errors[0]);
        Assert.Contains("Key Vault", errors[0]);
    }

    [Fact]
    public void Production_lists_all_errors_together()
    {
        var errors = ProductionSecurityValidator.Validate(
            Config(vaultUri: null, connection: "Server=sql01;Database=FinOps;User ID=sa;Password=REPLACE_WITH_PASSWORD"),
            "Production",
            Env(("AZURE_TENANT_ID", "t"), ("AZURE_CLIENT_ID", "c"), ("AZURE_CLIENT_SECRET", "s")));

        // vault + 3 env vars + password + placeholder + not integrated
        Assert.Equal(7, errors.Count);
    }

    [Theory]
    [InlineData("Server=sql01;Database=FinOps;Integrated Security=True;Password=x")]
    [InlineData("Server=sql01;Database=FinOps;Integrated Security=True;PWD=x")]
    [InlineData("Server=sql01;Database=FinOps;Integrated Security=True; password = x")]
    public void Production_rejects_password_in_connection_string(string connection)
    {
        var errors = ProductionSecurityValidator.Validate(Config(connection: connection), "Production", Env());
        Assert.Contains(errors, e => e.Contains("password", StringComparison.OrdinalIgnoreCase));
    }

    [Fact]
    public void Production_rejects_placeholder_in_connection_string()
    {
        var errors = ProductionSecurityValidator.Validate(
            Config(connection: "Server=REPLACE_WITH_SQL_SERVER;Database=FinOps;Integrated Security=True"),
            "Production",
            Env());
        Assert.Single(errors);
        Assert.Contains("REPLACE_WITH", errors[0]);
    }

    [Theory]
    [InlineData("Server=sql01;Database=FinOps")]
    [InlineData("Server=sql01;Database=FinOps;Integrated Security=False")]
    [InlineData("this is not a connection string")]
    public void Production_requires_integrated_security(string connection)
    {
        var errors = ProductionSecurityValidator.Validate(Config(connection: connection), "Production", Env());
        Assert.Contains(errors, e => e.Contains("Integrated Security"));
    }

    [Fact]
    public void Production_requires_connection_string()
    {
        var errors = ProductionSecurityValidator.Validate(Config(connection: null), "Production", Env());
        Assert.Single(errors);
        Assert.Contains("ConnectionStrings:AzureFinOps", errors[0]);
    }

    [Theory]
    [InlineData("Development")]
    [InlineData("Staging")]
    [InlineData("")]
    public void Non_production_is_never_blocked(string environment)
    {
        var errors = ProductionSecurityValidator.Validate(
            Config(vaultUri: null, connection: "Server=.;Database=FinOps;User ID=sa;Password=REPLACE_WITH"),
            environment,
            Env(("AZURE_TENANT_ID", "t"), ("AZURE_CLIENT_ID", "c"), ("AZURE_CLIENT_SECRET", "s")));
        Assert.Empty(errors);
        ProductionSecurityValidator.EnsureValid(Config(vaultUri: null, connection: null), environment, Env());
    }

    [Fact]
    public void EnsureValid_throws_with_every_error_in_production()
    {
        var ex = Assert.Throws<InvalidOperationException>(() => ProductionSecurityValidator.EnsureValid(
            Config(vaultUri: null),
            "Production",
            Env(("AZURE_CLIENT_SECRET", "s"))));
        Assert.Contains("KeyVault:Uri", ex.Message);
        Assert.Contains("AZURE_CLIENT_SECRET", ex.Message);
        Assert.DoesNotContain("=s", ex.Message);
    }
}
