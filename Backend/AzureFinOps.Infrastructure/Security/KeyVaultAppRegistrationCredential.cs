using Azure.Core;
using Azure.Identity;
using Microsoft.Extensions.Logging;

namespace AzureFinOps.Infrastructure.Security;

/// <summary>
/// <see cref="TokenCredential"/> for the FinOps app registration whose tenant, client id and client secret live in
/// Azure Key Vault. The vault is read lazily on the first token request (never at startup, so the dashboards keep
/// working when the vault is unreachable). Only a successful read is cached; a failed read is retried on the next
/// request. When the cached app registration is rejected by Entra ID (for example after a secret rotation) the
/// vault is read again once and the request retried once.
/// </summary>
public sealed class KeyVaultAppRegistrationCredential : TokenCredential
{
    private readonly IAppRegistrationSecretSource _source;
    private readonly ILogger<KeyVaultAppRegistrationCredential> _logger;
    private readonly Func<string, string, string, TokenCredential> _innerFactory;
    private readonly SemaphoreSlim _gate = new(1, 1);
    private TokenCredential? _inner;

    public KeyVaultAppRegistrationCredential(
        IAppRegistrationSecretSource source,
        ILogger<KeyVaultAppRegistrationCredential> logger,
        Func<string, string, string, TokenCredential>? innerFactory = null)
    {
        _source = source ?? throw new ArgumentNullException(nameof(source));
        _logger = logger ?? throw new ArgumentNullException(nameof(logger));
        _innerFactory = innerFactory ?? ((tenant, client, secret) => new ClientSecretCredential(tenant, client, secret));
    }

    public IAppRegistrationSecretSource Source => _source;

    public override AccessToken GetToken(TokenRequestContext requestContext, CancellationToken cancellationToken)
    {
        var inner = GetInner(cancellationToken);
        try
        {
            return inner.GetToken(requestContext, cancellationToken);
        }
        catch (AuthenticationFailedException ex)
        {
            LogRejected(ex);
            Invalidate(inner);
            return GetInner(cancellationToken).GetToken(requestContext, cancellationToken);
        }
    }

    public override async ValueTask<AccessToken> GetTokenAsync(TokenRequestContext requestContext, CancellationToken cancellationToken)
    {
        var inner = await GetInnerAsync(cancellationToken).ConfigureAwait(false);
        try
        {
            return await inner.GetTokenAsync(requestContext, cancellationToken).ConfigureAwait(false);
        }
        catch (AuthenticationFailedException ex)
        {
            LogRejected(ex);
            Invalidate(inner);
            inner = await GetInnerAsync(cancellationToken).ConfigureAwait(false);
            return await inner.GetTokenAsync(requestContext, cancellationToken).ConfigureAwait(false);
        }
    }

    private TokenCredential GetInner(CancellationToken cancellationToken)
    {
        var cached = Volatile.Read(ref _inner);
        if (cached is not null)
        {
            return cached;
        }

        _gate.Wait(cancellationToken);
        try
        {
            cached = Volatile.Read(ref _inner);
            if (cached is not null)
            {
                return cached;
            }

            AppRegistrationSecrets secrets;
            try
            {
                secrets = _source.Load(cancellationToken);
            }
            catch (Exception ex) when (ex is not OperationCanceledException)
            {
                throw LoadFailed(ex);
            }

            return Store(secrets);
        }
        finally
        {
            _gate.Release();
        }
    }

    private async Task<TokenCredential> GetInnerAsync(CancellationToken cancellationToken)
    {
        var cached = Volatile.Read(ref _inner);
        if (cached is not null)
        {
            return cached;
        }

        await _gate.WaitAsync(cancellationToken).ConfigureAwait(false);
        try
        {
            cached = Volatile.Read(ref _inner);
            if (cached is not null)
            {
                return cached;
            }

            AppRegistrationSecrets secrets;
            try
            {
                secrets = await _source.LoadAsync(cancellationToken).ConfigureAwait(false);
            }
            catch (Exception ex) when (ex is not OperationCanceledException)
            {
                throw LoadFailed(ex);
            }

            return Store(secrets);
        }
        finally
        {
            _gate.Release();
        }
    }

    // Called with the gate held.
    private TokenCredential Store(AppRegistrationSecrets secrets)
    {
        var missing = new List<string>();
        if (string.IsNullOrWhiteSpace(secrets.TenantId)) missing.Add(SecretName(0));
        if (string.IsNullOrWhiteSpace(secrets.ClientId)) missing.Add(SecretName(1));
        if (string.IsNullOrWhiteSpace(secrets.ClientSecret)) missing.Add(SecretName(2));

        if (missing.Count > 0)
        {
            var message =
                $"The FinOps app registration read from {_source.Description} is incomplete: secret(s) {string.Join(", ", missing)} " +
                "are empty. The Azure forecast is unavailable until the secrets are filled; the dashboards are not affected.";
            _logger.LogError("{Message}", message);
            throw new CredentialUnavailableException(message);
        }

        var inner = _innerFactory(secrets.TenantId!.Trim(), secrets.ClientId!.Trim(), secrets.ClientSecret!.Trim());
        Volatile.Write(ref _inner, inner);

        _logger.LogInformation(
            "Loaded the FinOps app registration from {Source}: tenant {TenantId}, client {ClientId} (secrets {SecretNames}).",
            _source.Description,
            secrets.TenantId!.Trim(),
            secrets.ClientId!.Trim(),
            string.Join(", ", _source.SecretNames));

        return inner;
    }

    private void Invalidate(TokenCredential rejected)
    {
        Interlocked.CompareExchange(ref _inner, null, rejected);
    }

    private CredentialUnavailableException LoadFailed(Exception ex)
    {
        var message =
            $"Could not read the FinOps app registration from {_source.Description} " +
            $"(secrets {string.Join(", ", _source.SecretNames)}): {ex.Message} " +
            "The Azure forecast is unavailable until the vault can be read; the dashboards are not affected. " +
            "The vault is read again on the next forecast request.";
        _logger.LogError(ex, "{Message}", message);
        return new CredentialUnavailableException(message, ex);
    }

    private void LogRejected(AuthenticationFailedException ex)
    {
        _logger.LogWarning(
            ex,
            "Entra ID rejected the FinOps app registration loaded from {Source}. Re-reading the secrets {SecretNames} once and retrying.",
            _source.Description,
            string.Join(", ", _source.SecretNames));
    }

    private string SecretName(int index)
    {
        var names = _source.SecretNames;
        return index < names.Count ? names[index] : index switch
        {
            0 => "TenantId",
            1 => "ClientId",
            _ => "ClientSecret",
        };
    }
}
