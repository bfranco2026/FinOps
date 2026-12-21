using Azure.Core;
using Azure.Identity;
using AzureFinOps.Infrastructure.Security;
using Microsoft.Extensions.Logging.Abstractions;

namespace AzureFinOps.Tests.Security;

public class KeyVaultAppRegistrationCredentialTests
{
    private static readonly TokenRequestContext Context = new(["https://management.azure.com/.default"]);

    private sealed class FakeSource : IAppRegistrationSecretSource
    {
        public Queue<Func<AppRegistrationSecrets>> Responses { get; } = new();

        public Func<AppRegistrationSecrets> Default { get; set; } = () => new AppRegistrationSecrets("tenant", "client", "secret");

        public int Loads { get; private set; }

        public string Description => "fake vault";

        public IReadOnlyList<string> SecretNames { get; } = ["FinOps--Azure--TenantId", "FinOps--Azure--ClientId", "FinOps--Azure--ClientSecret"];

        public AppRegistrationSecrets Load(CancellationToken cancellationToken)
        {
            Loads++;
            return Responses.Count > 0 ? Responses.Dequeue()() : Default();
        }

        public Task<AppRegistrationSecrets> LoadAsync(CancellationToken cancellationToken) => Task.FromResult(Load(cancellationToken));
    }

    private sealed class FakeInner : TokenCredential
    {
        public FakeInner(string secret) => Secret = secret;

        public string Secret { get; }

        public bool Reject { get; set; }

        public int Calls { get; private set; }

        public override AccessToken GetToken(TokenRequestContext requestContext, CancellationToken cancellationToken)
        {
            Calls++;
            if (Reject)
            {
                throw new AuthenticationFailedException("AADSTS7000215: Invalid client secret provided.");
            }

            return new AccessToken("token-" + Secret, DateTimeOffset.UtcNow.AddHours(1));
        }

        public override ValueTask<AccessToken> GetTokenAsync(TokenRequestContext requestContext, CancellationToken cancellationToken)
            => new(GetToken(requestContext, cancellationToken));
    }

    private sealed class Harness
    {
        public FakeSource Source { get; } = new();

        public List<FakeInner> Created { get; } = new();

        public Func<string, bool> RejectSecret { get; set; } = _ => false;

        public KeyVaultAppRegistrationCredential Credential { get; }

        public Harness()
        {
            Credential = new KeyVaultAppRegistrationCredential(
                Source,
                NullLogger<KeyVaultAppRegistrationCredential>.Instance,
                (tenant, client, secret) =>
                {
                    var inner = new FakeInner(secret) { Reject = RejectSecret(secret) };
                    Created.Add(inner);
                    return inner;
                });
        }
    }

    [Fact]
    public void Constructor_does_not_read_the_vault()
    {
        var h = new Harness();
        Assert.Equal(0, h.Source.Loads);
        Assert.Empty(h.Created);
    }

    [Fact]
    public async Task Secrets_are_read_once_and_cached_across_calls()
    {
        var h = new Harness();

        var t1 = await h.Credential.GetTokenAsync(Context, CancellationToken.None);
        var t2 = await h.Credential.GetTokenAsync(Context, CancellationToken.None);
        var t3 = h.Credential.GetToken(Context, CancellationToken.None);

        Assert.Equal("token-secret", t1.Token);
        Assert.Equal("token-secret", t2.Token);
        Assert.Equal("token-secret", t3.Token);
        Assert.Equal(1, h.Source.Loads);
        Assert.Single(h.Created);
        Assert.Equal(3, h.Created[0].Calls);
    }

    [Fact]
    public async Task Concurrent_first_calls_read_the_vault_once()
    {
        var h = new Harness();
        await Task.WhenAll(Enumerable.Range(0, 20)
            .Select(_ => Task.Run(async () => await h.Credential.GetTokenAsync(Context, CancellationToken.None))));
        Assert.Equal(1, h.Source.Loads);
        Assert.Single(h.Created);
    }

    [Theory]
    [InlineData(null, "client", "secret", "FinOps--Azure--TenantId")]
    [InlineData("tenant", "", "secret", "FinOps--Azure--ClientId")]
    [InlineData("tenant", "client", "  ", "FinOps--Azure--ClientSecret")]
    public async Task Empty_secret_throws_credential_unavailable(string? tenant, string? client, string? secret, string expectedName)
    {
        var h = new Harness();
        h.Source.Default = () => new AppRegistrationSecrets(tenant, client, secret);

        var ex = await Assert.ThrowsAsync<CredentialUnavailableException>(
            async () => await h.Credential.GetTokenAsync(Context, CancellationToken.None));
        Assert.Contains(expectedName, ex.Message);
        Assert.Empty(h.Created);

        Assert.Throws<CredentialUnavailableException>(() => h.Credential.GetToken(Context, CancellationToken.None));
    }

    [Fact]
    public async Task Vault_failure_is_not_cached_and_next_call_retries()
    {
        var h = new Harness();
        h.Source.Responses.Enqueue(() => throw new InvalidOperationException("vault unreachable"));

        var ex = await Assert.ThrowsAsync<CredentialUnavailableException>(
            async () => await h.Credential.GetTokenAsync(Context, CancellationToken.None));
        Assert.IsType<InvalidOperationException>(ex.InnerException);
        Assert.Contains("vault unreachable", ex.Message);

        var token = await h.Credential.GetTokenAsync(Context, CancellationToken.None);
        Assert.Equal("token-secret", token.Token);
        Assert.Equal(2, h.Source.Loads);
    }

    [Fact]
    public void Vault_failure_is_not_cached_sync()
    {
        var h = new Harness();
        h.Source.Responses.Enqueue(() => throw new InvalidOperationException("vault unreachable"));

        Assert.Throws<CredentialUnavailableException>(() => h.Credential.GetToken(Context, CancellationToken.None));
        Assert.Equal("token-secret", h.Credential.GetToken(Context, CancellationToken.None).Token);
        Assert.Equal(2, h.Source.Loads);
    }

    [Fact]
    public async Task Rejected_secret_reloads_once_and_retries()
    {
        var h = new Harness { RejectSecret = s => s == "old" };
        h.Source.Responses.Enqueue(() => new AppRegistrationSecrets("tenant", "client", "old"));
        h.Source.Default = () => new AppRegistrationSecrets("tenant", "client", "new");

        var token = await h.Credential.GetTokenAsync(Context, CancellationToken.None);

        Assert.Equal("token-new", token.Token);
        Assert.Equal(2, h.Source.Loads);
        Assert.Equal(2, h.Created.Count);

        // The new credential is now cached.
        await h.Credential.GetTokenAsync(Context, CancellationToken.None);
        Assert.Equal(2, h.Source.Loads);
    }

    [Fact]
    public void Rejected_secret_reloads_once_and_retries_sync()
    {
        var h = new Harness { RejectSecret = s => s == "old" };
        h.Source.Responses.Enqueue(() => new AppRegistrationSecrets("tenant", "client", "old"));
        h.Source.Default = () => new AppRegistrationSecrets("tenant", "client", "new");

        Assert.Equal("token-new", h.Credential.GetToken(Context, CancellationToken.None).Token);
        Assert.Equal(2, h.Source.Loads);
    }

    [Fact]
    public async Task Rejected_twice_propagates_after_a_single_retry()
    {
        var h = new Harness { RejectSecret = _ => true };

        await Assert.ThrowsAsync<AuthenticationFailedException>(
            async () => await h.Credential.GetTokenAsync(Context, CancellationToken.None));
        Assert.Equal(2, h.Source.Loads);
        Assert.Equal(2, h.Created.Count);
    }

    [Fact]
    public void Secrets_ToString_hides_client_secret()
    {
        var text = new AppRegistrationSecrets("tenant", "client", "super-secret").ToString();
        Assert.DoesNotContain("super-secret", text);
        Assert.Contains("client", text);
    }
}
