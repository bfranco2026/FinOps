# =============================================================================
# azure_auth.py
# -----------------------------------------------------------------------------
# Credencial Azure do coletor e guardas de seguranca de producao.
#
# Producao (FINOPS_KEYVAULT_URI definido):
#   managed identity do Azure Arc --> Key Vault --> FinOps--Azure--{TenantId,ClientId,ClientSecret}
#   --> ClientSecretCredential do app registration (Blob, Resource Graph, Reservations).
#   Nenhum segredo fica no .env; o SQL usa Trusted_Connection (gMSA).
#
# Desenvolvimento (sem FINOPS_KEYVAULT_URI): DefaultAzureCredential (az login), como antes.
#
# Ver Docs/Plano_Modernizacao_Seguranca.md e deploy/DEPLOY.md.
# =============================================================================

import logging
import os
import re
from typing import Callable, List, Mapping, Optional, Tuple

log = logging.getLogger("collect_azure_costs")

PRODUCTION = "Production"
SECRET_PREFIX = "FinOps--Azure--"
SECRET_NAMES = (
    SECRET_PREFIX + "TenantId",
    SECRET_PREFIX + "ClientId",
    SECRET_PREFIX + "ClientSecret",
)
FORBIDDEN_ENV_IN_PRODUCTION = ("AZURE_TENANT_ID", "AZURE_CLIENT_ID", "AZURE_CLIENT_SECRET")


class CollectorSecurityError(RuntimeError):
    """Configuracao insegura ou incompleta em producao. O coletor nao deve continuar."""


def resolve_environment(env: Mapping[str, str]) -> str:
    """FINOPS_ENVIRONMENT explicito; senao Production quando ha Key Vault, Development quando nao ha."""
    explicit = (env.get("FINOPS_ENVIRONMENT") or "").strip()
    if explicit:
        return explicit
    return PRODUCTION if (env.get("FINOPS_KEYVAULT_URI") or "").strip() else "Development"


def is_production(env: Mapping[str, str]) -> bool:
    return resolve_environment(env).lower() == PRODUCTION.lower()


def production_config_errors(env: Mapping[str, str], sql_connection_string: Optional[str]) -> List[str]:
    """Lista de problemas de configuracao em producao (vazia = ok). Fora de producao, sempre vazia."""
    if not is_production(env):
        return []
    errors: List[str] = []

    vault_uri = (env.get("FINOPS_KEYVAULT_URI") or "").strip()
    if not vault_uri:
        errors.append("FINOPS_KEYVAULT_URI nao definido: em producao a identidade do app vem do Key Vault.")
    elif not re.match(r"^https://[^/\s]+", vault_uri, re.IGNORECASE):
        errors.append("FINOPS_KEYVAULT_URI precisa ser uma URL https, por exemplo https://swm-kv-infra01.vault.azure.net/.")

    present = [name for name in FORBIDDEN_ENV_IN_PRODUCTION if (env.get(name) or "").strip()]
    if present:
        errors.append(
            "Identidade do app fora do Key Vault: remova " + ", ".join(present)
            + " do .env e do ambiente (em producao elas ficam so no Key Vault)."
        )

    conn = sql_connection_string or ""
    if re.search(r"(^|;)\s*(pwd|password)\s*=", conn, re.IGNORECASE):
        errors.append("SQL_CONNECTION_STRING tem senha (PWD=/Password=): em producao use Trusted_Connection=yes (gMSA).")
    elif conn and not re.search(r"(^|;)\s*(trusted_connection\s*=\s*yes|integrated security\s*=\s*(sspi|true))", conn, re.IGNORECASE):
        errors.append("SQL_CONNECTION_STRING sem Trusted_Connection=yes: em producao o SQL e acessado pela gMSA.")
    if "REPLACE_WITH" in conn.upper():
        errors.append("SQL_CONNECTION_STRING ainda tem REPLACE_WITH_*.")
    return errors


def enforce_production_guards(env: Mapping[str, str], sql_connection_string: Optional[str]) -> None:
    errors = production_config_errors(env, sql_connection_string)
    if errors:
        raise CollectorSecurityError("Configuracao de producao invalida: " + " | ".join(errors))


SecretReader = Callable[[str, str], Optional[str]]   # (vault_uri, secret_name) -> valor


def _default_secret_reader(vault_credential) -> SecretReader:
    from azure.keyvault.secrets import SecretClient

    clients = {}

    def read(vault_uri: str, name: str) -> Optional[str]:
        client = clients.get(vault_uri)
        if client is None:
            client = clients[vault_uri] = SecretClient(vault_url=vault_uri, credential=vault_credential)
        return client.get_secret(name).value

    return read


def read_app_registration(vault_uri: str, reader: SecretReader) -> Tuple[str, str, str]:
    values = []
    for name in SECRET_NAMES:
        try:
            value = reader(vault_uri, name)
        except Exception as ex:  # noqa: BLE001
            raise CollectorSecurityError(
                f"Falha ao ler o segredo {name} do Key Vault {vault_uri}: {type(ex).__name__}: {ex}"
            ) from ex
        if not (value or "").strip():
            raise CollectorSecurityError(f"Segredo {name} vazio ou inexistente no Key Vault {vault_uri}.")
        values.append(value.strip())
    return values[0], values[1], values[2]


def build_azure_credential(
    env: Optional[Mapping[str, str]] = None,
    secret_reader: Optional[SecretReader] = None,
    vault_credential_factory: Optional[Callable[[bool], object]] = None,
    client_secret_credential_factory: Optional[Callable[[str, str, str], object]] = None,
    default_credential_factory: Optional[Callable[[], object]] = None,
):
    """
    Credencial unica para Blob Storage e management.azure.com.
    Os factories existem para os testes; em execucao normal ficam None.
    """
    env = os.environ if env is None else env
    vault_uri = (env.get("FINOPS_KEYVAULT_URI") or "").strip()
    production = is_production(env)

    if not vault_uri:
        if production:
            raise CollectorSecurityError("FINOPS_KEYVAULT_URI nao definido em producao.")
        log.warning("Sem FINOPS_KEYVAULT_URI: usando DefaultAzureCredential (modo desenvolvimento).")
        if default_credential_factory is None:
            from azure.identity import DefaultAzureCredential
            return DefaultAzureCredential()
        return default_credential_factory()

    if vault_credential_factory is None:
        def vault_credential_factory(prod: bool):
            from azure.identity import DefaultAzureCredential, ManagedIdentityCredential
            # Producao: so a managed identity do servidor Azure Arc. Fora: az login do desenvolvedor.
            return ManagedIdentityCredential() if prod else DefaultAzureCredential()

    if secret_reader is None:
        secret_reader = _default_secret_reader(vault_credential_factory(production))

    tenant_id, client_id, client_secret = read_app_registration(vault_uri, secret_reader)
    log.info(
        "Identidade Azure lida do Key Vault %s (segredos %s): clientId=%s",
        vault_uri, ", ".join(SECRET_NAMES), client_id,
    )
    if client_secret_credential_factory is None:
        from azure.identity import ClientSecretCredential
        return ClientSecretCredential(tenant_id, client_id, client_secret)
    return client_secret_credential_factory(tenant_id, client_id, client_secret)
