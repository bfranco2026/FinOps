import pytest

import azure_auth as a

VAULT = "https://swm-kv-infra01.vault.azure.net/"
TRUSTED = "Driver={ODBC Driver 18 for SQL Server};Server=s;Database=FinOps;Trusted_Connection=yes;Encrypt=yes;"
SECRETS = {
    "FinOps--Azure--TenantId": "tenant",
    "FinOps--Azure--ClientId": "client",
    "FinOps--Azure--ClientSecret": "secret",
}


def prod_env(**extra):
    env = {"FINOPS_KEYVAULT_URI": VAULT, "FINOPS_ENVIRONMENT": "Production"}
    env.update(extra)
    return env


def reader_from(values, calls=None):
    def read(uri, name):
        if calls is not None:
            calls.append((uri, name))
        return values.get(name)
    return read


# ---- ambiente -------------------------------------------------------------------------------------------------

def test_environment_defaults_to_production_with_vault_and_development_without():
    assert a.resolve_environment({"FINOPS_KEYVAULT_URI": VAULT}) == "Production"
    assert a.resolve_environment({}) == "Development"
    assert a.resolve_environment({"FINOPS_KEYVAULT_URI": VAULT, "FINOPS_ENVIRONMENT": "Development"}) == "Development"


# ---- guardas de producao --------------------------------------------------------------------------------------

def test_valid_production_config_has_no_errors():
    assert a.production_config_errors(prod_env(), TRUSTED) == []


def test_development_is_never_blocked():
    env = {"AZURE_CLIENT_SECRET": "x", "FINOPS_ENVIRONMENT": "Development"}
    assert a.production_config_errors(env, "Driver=x;UID=u;PWD=p") == []


@pytest.mark.parametrize("name", ["AZURE_TENANT_ID", "AZURE_CLIENT_ID", "AZURE_CLIENT_SECRET"])
def test_app_identity_in_env_is_rejected_in_production(name):
    errors = a.production_config_errors(prod_env(**{name: "value"}), TRUSTED)
    assert any(name in e for e in errors)


def test_empty_identity_variables_are_ignored():
    assert a.production_config_errors(prod_env(AZURE_CLIENT_SECRET=""), TRUSTED) == []


@pytest.mark.parametrize("conn", [
    "Driver=x;Server=s;Database=FinOps;UID=u;PWD=p;",
    "Server=s;Database=FinOps;User Id=u;Password=p;",
])
def test_sql_password_is_rejected_in_production(conn):
    errors = a.production_config_errors(prod_env(), conn)
    assert any("senha" in e for e in errors)


def test_sql_without_trusted_connection_is_rejected():
    errors = a.production_config_errors(prod_env(), "Driver=x;Server=s;Database=FinOps;")
    assert any("Trusted_Connection" in e for e in errors)


def test_replace_with_placeholder_is_rejected():
    errors = a.production_config_errors(prod_env(), TRUSTED + "Server=REPLACE_WITH_SQL;")
    assert any("REPLACE_WITH" in e for e in errors)


def test_production_without_vault_is_rejected():
    errors = a.production_config_errors({"FINOPS_ENVIRONMENT": "Production"}, TRUSTED)
    assert any("FINOPS_KEYVAULT_URI" in e for e in errors)


def test_http_vault_uri_is_rejected():
    errors = a.production_config_errors(prod_env(FINOPS_KEYVAULT_URI="http://kv"), TRUSTED)
    assert any("https" in e for e in errors)


def test_enforce_raises_with_all_messages():
    with pytest.raises(a.CollectorSecurityError) as ex:
        a.enforce_production_guards(prod_env(AZURE_CLIENT_SECRET="x"), "UID=u;PWD=p")
    assert "AZURE_CLIENT_SECRET" in str(ex.value) and "senha" in str(ex.value)


# ---- credencial -----------------------------------------------------------------------------------------------

def test_without_vault_uses_default_credential_in_development():
    sentinel = object()
    cred = a.build_azure_credential(env={}, default_credential_factory=lambda: sentinel)
    assert cred is sentinel


def test_without_vault_in_production_raises():
    with pytest.raises(a.CollectorSecurityError):
        a.build_azure_credential(env={"FINOPS_ENVIRONMENT": "Production"}, default_credential_factory=object)


def test_vault_reads_three_secrets_and_builds_client_secret_credential():
    calls = []
    built = {}

    def factory(t, c, s):
        built.update(tenant=t, client=c, secret=s)
        return "cred"

    cred = a.build_azure_credential(
        env=prod_env(), secret_reader=reader_from(SECRETS, calls), client_secret_credential_factory=factory)
    assert cred == "cred"
    assert built == {"tenant": "tenant", "client": "client", "secret": "secret"}
    assert [n for _, n in calls] == list(a.SECRET_NAMES)
    assert all(u == VAULT for u, _ in calls)


@pytest.mark.parametrize("environment,expected_prod", [("Production", True), ("Development", False)])
def test_default_reader_uses_secret_client_with_vault_credential(monkeypatch, environment, expected_prod):
    import azure.keyvault.secrets as kv

    seen = {"prod": [], "clients": []}
    vault_cred = object()

    class FakeSecret:
        def __init__(self, value):
            self.value = value

    class FakeSecretClient:
        def __init__(self, vault_url, credential):
            seen["clients"].append((vault_url, credential))

        def get_secret(self, name):
            return FakeSecret(SECRETS[name])

    monkeypatch.setattr(kv, "SecretClient", FakeSecretClient)

    def vault_factory(prod):
        seen["prod"].append(prod)
        return vault_cred

    cred = a.build_azure_credential(env=prod_env(FINOPS_ENVIRONMENT=environment),
                                    vault_credential_factory=vault_factory,
                                    client_secret_credential_factory=lambda t, c, s: (t, c, s))
    assert cred == ("tenant", "client", "secret")
    assert seen["prod"] == [expected_prod]
    assert seen["clients"] == [(VAULT, vault_cred)]          # um SecretClient para os tres segredos


@pytest.mark.parametrize("missing", list(SECRETS))
def test_empty_secret_raises(missing):
    values = dict(SECRETS)
    values[missing] = "  "
    with pytest.raises(a.CollectorSecurityError) as ex:
        a.build_azure_credential(env=prod_env(), secret_reader=reader_from(values),
                                 client_secret_credential_factory=lambda *x: 1)
    assert missing in str(ex.value)


def test_vault_failure_is_reported_without_secret_values():
    def failing(uri, name):
        raise PermissionError("Forbidden")

    with pytest.raises(a.CollectorSecurityError) as ex:
        a.build_azure_credential(env=prod_env(), secret_reader=failing, client_secret_credential_factory=lambda *x: 1)
    assert "FinOps--Azure--TenantId" in str(ex.value) and "Forbidden" in str(ex.value)


def test_secret_value_is_never_logged(caplog):
    caplog.set_level("DEBUG")
    a.build_azure_credential(env=prod_env(), secret_reader=reader_from(SECRETS),
                             client_secret_credential_factory=lambda *x: 1)
    assert "secret" not in [r.getMessage() for r in caplog.records]
    assert not any("=secret" in r.getMessage() or " secret " in r.getMessage() for r in caplog.records)
    assert any("clientId=client" in r.getMessage() for r in caplog.records)


# ---- integracao com o coletor ---------------------------------------------------------------------------------

def test_collector_main_aborts_with_exit_code_4_on_insecure_production_config(monkeypatch):
    import collect_azure_costs as c

    monkeypatch.setenv("FINOPS_KEYVAULT_URI", VAULT)
    monkeypatch.setenv("FINOPS_ENVIRONMENT", "Production")
    monkeypatch.setenv("AZURE_CLIENT_SECRET", "x")
    monkeypatch.setattr(c, "SQL_CONN_STR", TRUSTED)
    monkeypatch.setattr(c, "get_sql_connection", lambda: pytest.fail("nao deve abrir o SQL"))
    monkeypatch.setattr(c, "get_blob_service", lambda: pytest.fail("nao deve chamar o Azure"))
    with pytest.raises(SystemExit) as ex:
        c.main([])
    assert ex.value.code == 4


def test_collector_uses_one_credential_for_the_whole_run(monkeypatch):
    import collect_azure_costs as c

    built = []
    monkeypatch.setattr(c, "_AZURE_CREDENTIAL", None)
    monkeypatch.setattr(c.azure_auth, "build_azure_credential", lambda: built.append(1) or "cred")
    assert c.get_azure_credential() == "cred"
    assert c.get_azure_credential() == "cred"
    assert built == [1]
