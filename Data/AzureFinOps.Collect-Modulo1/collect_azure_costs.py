#!/usr/bin/env python3
# =============================================================================
# collect_azure_costs.py
# -----------------------------------------------------------------------------
# Coleta de dados de custo da Azure (formato FOCUS) a partir de uma
# Storage Account e carga no SQL Server.
#
# Fluxo:
#   Cost Management Export (FOCUS) --> Blob Storage --> este script --> SQL Server
#
# O script:
#   1. Localiza a execucao mais recente do export via manifest.json.
#   2. Baixa todos os "parts" (CSV ou Parquet) referenciados no manifest.
#   3. Normaliza colunas para o schema FOCUS esperado.
#   4. Faz BULK INSERT na tabela de staging (cost.Focus_Staging).
#   5. Chama a procedure cost.usp_MergeStagingToFact (idempotente).
#   6. Registra a ingestao em cost.IngestionLog.
#
# Autor: apoio para Bruno Franco (SWM Brasil)
# Requisitos: ver requirements.txt
# =============================================================================

import argparse
import os
import re
import sys
import json
import gzip
from decimal import Decimal, InvalidOperation
import urllib.error
import urllib.parse
import urllib.request
import hashlib
import logging
from datetime import datetime, timezone
from io import BytesIO
from typing import List, Tuple

import pandas as pd
import pyodbc
from azure.storage.blob import BlobServiceClient
from dotenv import load_dotenv

import azure_auth
import vm_cost_allocation


# Carrega .env local (mesmo diretorio do script) antes de ler os os.getenv().
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
DOTENV_PATH = os.path.join(SCRIPT_DIR, ".env")
load_dotenv(dotenv_path=DOTENV_PATH)

# -----------------------------------------------------------------------------
# Configuracao (use variaveis de ambiente / .env)
# -----------------------------------------------------------------------------
STORAGE_ACCOUNT_URL = os.getenv("AZURE_STORAGE_ACCOUNT_URL")   # https://<conta>.blob.core.windows.net
CONTAINER_NAME      = os.getenv("AZURE_EXPORT_CONTAINER", "cost-exports")
EXPORT_DIRECTORY    = os.getenv("AZURE_EXPORT_DIRECTORY", "focus")   # pasta do export

SQL_CONN_STR        = os.getenv("SQL_CONNECTION_STRING")       # ODBC connection string
STAGING_TABLE       = "cost.Focus_Staging"
INVENTORY_TABLE     = "cost.AzureInventory"
RETAIL_PRICE_TABLE  = "cost.AzureRetailPrice"

BATCH_SIZE          = int(os.getenv("BATCH_SIZE", "5000"))
RESOURCE_GRAPH_SCOPE = os.getenv("AZURE_RESOURCE_GRAPH_SCOPE", "/subscriptions")
RESOURCE_GRAPH_SUBSCRIPTIONS = os.getenv("AZURE_RESOURCE_GRAPH_SUBSCRIPTIONS", "")
RESOURCE_GRAPH_BATCH_SIZE = int(os.getenv("RESOURCE_GRAPH_BATCH_SIZE", "1000"))
RETAIL_PRICES_ENABLED = os.getenv("RETAIL_PRICES_ENABLED", "1") == "1"
RETAIL_PRICES_CURRENCY = os.getenv("RETAIL_PRICES_CURRENCY", "USD")
RETAIL_PRICES_PAGE_SIZE = int(os.getenv("RETAIL_PRICES_PAGE_SIZE", "1000"))
RETAIL_PRICES_API_URL = "https://prices.azure.com/api/retail/prices"

COMMITMENTS_ENABLED = os.getenv("COMMITMENTS_ENABLED", "1") == "1"
COMMITMENT_TABLE = "cost.AzureCommitment"
RESERVATIONS_API_VERSION = os.getenv("RESERVATIONS_API_VERSION", "2022-11-01")
SAVINGS_PLANS_API_VERSION = os.getenv("SAVINGS_PLANS_API_VERSION", "2022-11-01")

# Modulo Custo por VM (ver Docs/Plano_Dashboard_Custo_por_VM.md)
VM_COST_ENABLED = os.getenv("VM_COST_ENABLED", "1") == "1"
VM_COST_SUBSCRIPTIONS = [
    part.strip()
    for part in os.getenv(
        "VM_COST_SUBSCRIPTIONS",
        "Production,Infrastructure,SWMINTL Azure Subscription,Dev/Test",
    ).split(",")
    if part.strip()
]

# Colunas FOCUS que queremos persistir no staging (subset pratico).
# Se o export trouxer nomes ligeiramente diferentes por versao, o mapeamento
# em COLUMN_ALIASES resolve.
FOCUS_COLUMNS = [
    "BilledCost", "EffectiveCost", "ListCost", "ContractedCost",
    "BillingAccountId", "BillingAccountName", "BillingCurrency",
    "BillingPeriodStart", "BillingPeriodEnd",
    "ChargePeriodStart", "ChargePeriodEnd",
    "ChargeCategory", "ChargeClass", "ChargeDescription", "ChargeFrequency",
    "SubAccountId", "SubAccountName",
    "ServiceCategory", "ServiceName",
    "ResourceId", "ResourceName", "ResourceType",
    "RegionId", "RegionName", "AvailabilityZone",
    "ConsumedQuantity", "ConsumedUnit", "PricingQuantity", "PricingUnit",
    "ListUnitPrice", "ContractedUnitPrice",
    "CommitmentDiscountId", "CommitmentDiscountName",
    "CommitmentDiscountType", "CommitmentDiscountCategory",
    "CommitmentDiscountStatus", "CommitmentDiscountQuantity", "CommitmentDiscountUnit",
    "SkuId", "SkuPriceId", "PricingCategory",
    "ProviderName", "PublisherName", "InvoiceIssuerName",
    "Tags",
    # Modulo Custo por VM
    "SkuMeter", "x_SkuMeterCategory",
]

# Aliases para tolerar variacoes de versao FOCUS (1.0 / 1.0r2 / 1.2)
COLUMN_ALIASES = {
    "x_SubscriptionId": "SubAccountId",
    "x_SubscriptionName": "SubAccountName",
    "SubAccountId": "SubAccountId",
    "SubAccountName": "SubAccountName",
    "Region": "RegionName",
    "x_ResourceType": "ResourceType",
    "x_ResourceGroupName": None,   # RG e derivado do ResourceId no SQL
}

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    stream=sys.stdout,
)
log = logging.getLogger("collect_azure_costs")


def configure_sdk_logging() -> None:
    """
    Keep collector logs readable by default.
    Set AZURE_SDK_VERBOSE=1 to re-enable verbose Azure SDK request logs.
    """
    if os.getenv("AZURE_SDK_VERBOSE", "0") == "1":
        return

    logging.getLogger("azure").setLevel(logging.WARNING)
    logging.getLogger("azure.identity").setLevel(logging.WARNING)
    logging.getLogger("azure.core").setLevel(logging.WARNING)
    logging.getLogger("azure.storage").setLevel(logging.WARNING)


# -----------------------------------------------------------------------------
# Helpers de banco
# -----------------------------------------------------------------------------
def get_sql_connection():
    if not SQL_CONN_STR:
        raise RuntimeError("SQL_CONNECTION_STRING nao definido.")
    conn = pyodbc.connect(SQL_CONN_STR, autocommit=False)
    return conn


def blob_already_ingested(conn, blob_path: str) -> bool:
    cur = conn.cursor()
    cur.execute(
        "SELECT Status FROM cost.IngestionLog WHERE BlobPath = ?", blob_path
    )
    row = cur.fetchone()
    return bool(row and row[0] == "DONE")


def extract_run_metadata(manifest: dict) -> dict:
    """Nome do export e datas do run (manifest.json), usados no fechamento do mes."""
    run_info = manifest.get("runInfo") or {}
    export_config = manifest.get("exportConfig") or {}

    def _date(value):
        try:
            return datetime.fromisoformat(str(value)[:10]).date() if value else None
        except ValueError:
            return None

    def _datetime(value):
        if not value:
            return None
        text = str(value).replace("Z", "+00:00")
        # fromisoformat do Python 3.10 aceita no maximo 6 casas decimais
        text = re.sub(r"(\.\d{6})\d+", r"\1", text)
        try:
            parsed = datetime.fromisoformat(text)
        except ValueError:
            return None
        if parsed.tzinfo is not None:
            parsed = parsed.astimezone(timezone.utc).replace(tzinfo=None)
        return parsed

    return {
        "export_name": export_config.get("exportName"),
        "run_start": _date(run_info.get("startDate")),
        "run_end": _date(run_info.get("endDate")),
        "run_submitted": _datetime(run_info.get("submittedTime")),
    }


def backfill_run_metadata(conn, parts: List[str], run_meta: dict) -> None:
    """
    Preenche ExportName/RunStartDate/RunEndDate/RunSubmittedUtc de blobs ja ingeridos
    antes do modulo Custo por VM. Nao altera HasVmCostColumns nem dados de custo.
    """
    if not parts or not run_meta.get("export_name"):
        return
    cur = conn.cursor()
    for part in parts:
        cur.execute(
            """
            UPDATE cost.IngestionLog
            SET ExportName = ?, RunStartDate = ?, RunEndDate = ?, RunSubmittedUtc = ?
            WHERE BlobPath = ? AND ExportName IS NULL
            """,
            run_meta["export_name"],
            run_meta["run_start"],
            run_meta["run_end"],
            run_meta["run_submitted"],
            part,
        )
    conn.commit()


def log_ingestion_start(conn, blob_path, run_id, billing_period, file_hash, run_meta: dict | None = None):
    run_meta = run_meta or {}
    cur = conn.cursor()

    # Reaproveita a linha existente quando o blob ja foi tentado antes
    # (ERROR/STARTED), evitando violar UX_IngestionLog_Blob em retentativas.
    cur.execute(
        """
        SELECT IngestionId, Status
        FROM cost.IngestionLog
        WHERE BlobPath = ?
        """,
        blob_path,
    )
    existing = cur.fetchone()
    if existing:
        ingestion_id, status = existing[0], existing[1]

        if status == "DONE":
            # Ja processado com sucesso; o caller costuma pular antes.
            return None

        cur.execute(
            """
            UPDATE cost.IngestionLog
            SET ManifestRunId = ?,
                BillingPeriod = ?,
                FileHash = ?,
                ExportName = ?,
                RunStartDate = ?,
                RunEndDate = ?,
                RunSubmittedUtc = ?,
                HasVmCostColumns = 1,
                RowsLoaded = NULL,
                Status = 'STARTED',
                ErrorMessage = NULL,
                StartedAtUtc = SYSUTCDATETIME(),
                FinishedAtUtc = NULL
            WHERE IngestionId = ?
            """,
            run_id,
            billing_period,
            file_hash,
            run_meta.get("export_name"),
            run_meta.get("run_start"),
            run_meta.get("run_end"),
            run_meta.get("run_submitted"),
            ingestion_id,
        )
        conn.commit()
        return ingestion_id

    cur.execute(
        """
        INSERT INTO cost.IngestionLog (
            BlobPath, ManifestRunId, BillingPeriod, FileHash, Status,
            ExportName, RunStartDate, RunEndDate, RunSubmittedUtc, HasVmCostColumns
        )
        OUTPUT INSERTED.IngestionId
        VALUES (?, ?, ?, ?, 'STARTED', ?, ?, ?, ?, 1)
        """,
        blob_path, run_id, billing_period, file_hash,
        run_meta.get("export_name"),
        run_meta.get("run_start"),
        run_meta.get("run_end"),
        run_meta.get("run_submitted"),
    )
    ingestion_id = cur.fetchone()[0]
    conn.commit()
    return ingestion_id


def log_ingestion_finish(conn, ingestion_id, rows, status, error=None):
    cur = conn.cursor()
    cur.execute(
        """
        UPDATE cost.IngestionLog
        SET RowsLoaded = ?, Status = ?, ErrorMessage = ?, FinishedAtUtc = SYSUTCDATETIME()
        WHERE IngestionId = ?
        """,
        rows, status, error, ingestion_id,
    )
    conn.commit()


# -----------------------------------------------------------------------------
# Helpers de blob / manifest
# -----------------------------------------------------------------------------
_AZURE_CREDENTIAL = None


def get_azure_credential():
    """Credencial unica da execucao (Key Vault em producao; ver azure_auth.py). Criada uma vez."""
    global _AZURE_CREDENTIAL
    if _AZURE_CREDENTIAL is None:
        _AZURE_CREDENTIAL = azure_auth.build_azure_credential()
    return _AZURE_CREDENTIAL


def get_blob_service() -> BlobServiceClient:
    if not STORAGE_ACCOUNT_URL:
        raise RuntimeError("AZURE_STORAGE_ACCOUNT_URL nao definido.")
    return BlobServiceClient(account_url=STORAGE_ACCOUNT_URL, credential=get_azure_credential())


def get_azure_management_token() -> str:
    token = get_azure_credential().get_token("https://management.azure.com/.default")
    return token.token


def parse_resource_graph_subscriptions() -> List[str]:
    explicit = [
        part.strip()
        for part in RESOURCE_GRAPH_SUBSCRIPTIONS.split(",")
        if part.strip()
    ]
    if explicit:
        return explicit

    # Fallback opcional: extrai subscriptions do escopo quando vier no formato
    # /subscriptions/<guid>[/...]. Mantem compatibilidade com execucoes antigas.
    from_scope = re.findall(r"/subscriptions/([0-9a-fA-F-]{36})", RESOURCE_GRAPH_SCOPE)
    return list(dict.fromkeys(from_scope))


def invoke_resource_graph_query(
    query: str,
    bearer_token: str,
    subscriptions: List[str] | None = None,
    skip_token: str | None = None,
) -> dict:
    payload: dict = {
        "query": query,
        "options": {
            "resultFormat": "objectArray",
            "top": RESOURCE_GRAPH_BATCH_SIZE,
        },
    }

    if subscriptions:
        payload["subscriptions"] = subscriptions

    if skip_token:
        payload["options"]["skipToken"] = skip_token

    req = urllib.request.Request(
        "https://management.azure.com/providers/Microsoft.ResourceGraph/resources?api-version=2022-10-01",
        data=json.dumps(payload).encode("utf-8"),
        headers={
            "Authorization": f"Bearer {bearer_token}",
            "Content-Type": "application/json",
        },
        method="POST",
    )

    try:
        with urllib.request.urlopen(req, timeout=120) as response:
            return json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        body = exc.read().decode("utf-8", errors="ignore")
        raise RuntimeError(f"Resource Graph query failed ({exc.code}): {body}") from exc


def get_resource_graph_subscription_map() -> dict[str, str]:
    query = "resourcecontainers | where type == 'microsoft.resources/subscriptions' | project subscriptionId = tostring(subscriptionId), subscriptionName = tostring(name)"
    bearer_token = get_azure_management_token()
    response = invoke_resource_graph_query(query, bearer_token)
    rows = response.get("data") or []
    subscriptions = {
        str(row.get("subscriptionId")): str(row.get("subscriptionName") or row.get("subscriptionId"))
        for row in rows
        if row.get("subscriptionId")
    }
    if not subscriptions:
        log.warning("Nenhuma subscription retornada pelo Resource Graph. Usando scope configurado: %s", RESOURCE_GRAPH_SCOPE)
    return subscriptions


def infer_vm_size_specs(vm_size: str | None) -> tuple[int | None, int | None]:
    if not vm_size:
        return None, None

    match = re.search(r"(?:^|_)([BEFDG][A-Z0-9]*?)(\d+)(?:s|ms|ds|as|ps|v|_v)?", vm_size, re.IGNORECASE)
    if not match:
        return None, None

    cores = int(match.group(2))
    memory_map = {
        1: 4,
        2: 8,
        4: 16,
        8: 32,
        16: 64,
        32: 128,
        48: 192,
        64: 256,
    }
    return cores, memory_map.get(cores)


def collect_resource_graph_rows(subscription_map: dict[str, str]) -> List[dict]:
    bearer_token = get_azure_management_token()
    configured_subscriptions = parse_resource_graph_subscriptions()
    subscriptions = configured_subscriptions or list(subscription_map.keys()) or None

    queries = [
        {
            "family": "Windows VM",
            "query": r"""
resources
| where type =~ 'microsoft.compute/virtualmachines'
| extend vmSize = tostring(properties.hardwareProfile.vmSize)
| extend licenseType = tostring(properties.licenseType)
| extend osType = tostring(properties.storageProfile.osDisk.osType)
| extend osOffer = tostring(properties.storageProfile.imageReference.offer)
| extend osSku = tostring(properties.storageProfile.imageReference.sku)
| extend resourceGroup = extract(@'/resourceGroups/([^/]+)/', 1, id)
| project
    ResourceId = id,
    SubscriptionId = tostring(subscriptionId),
    SubscriptionName = tostring(subscriptionId),
    ResourceGroup = resourceGroup,
    ResourceName = name,
    ResourceType = type,
    Location = location,
    Sku = vmSize,
    VCpuCount = int(null),
    MemoryGB = int(null),
    LicenseType = licenseType,
    HybridBenefitEnabled = iif(licenseType == 'Windows_Server', true, false),
    OperatingSystem = case(
        isnotempty(osOffer) and isnotempty(osSku), strcat(osOffer, ' ', osSku),
        isnotempty(osSku), osSku,
        osType),
    SqlEdition = '',
    SqlServiceTier = ''
""",
        },
        {
            "family": "SQL VM",
            "query": r"""
resources
| where type =~ 'microsoft.sqlvirtualmachine/sqlvirtualmachines'
| extend vmResourceId = tolower(tostring(properties.virtualMachineResourceId))
| extend sqlServerLicenseType = tostring(properties.sqlServerLicenseType)
| extend resourceGroup = extract(@'/resourceGroups/([^/]+)/', 1, id)
| project
    ResourceId = id,
    VmResourceId = vmResourceId,
    SubscriptionId = tostring(subscriptionId),
    SubscriptionName = tostring(subscriptionId),
    ResourceGroup = resourceGroup,
    ResourceName = name,
    ResourceType = type,
    Location = location,
    Sku = tostring(properties.sqlImageSku),
    VCpuCount = int(null),
    MemoryGB = int(null),
    LicenseType = iif(isnotempty(sqlServerLicenseType), sqlServerLicenseType, tostring(properties.licenseType)),
    HybridBenefitEnabled = iif(sqlServerLicenseType =~ 'AHUB' or tostring(properties.licenseType) =~ 'AHUB', true, false),
    OperatingSystem = '',
    SqlEdition = tostring(properties.sqlImageSku),
    SqlServiceTier = tostring(properties.sqlImageOffer)
""",
        },
        {
            "family": "Azure SQL Database",
            "query": r"""
resources
| where type =~ 'microsoft.sql/servers/databases'
| extend resourceGroup = extract(@'/resourceGroups/([^/]+)/', 1, id)
| extend licenseType = tostring(properties.licenseType)
| extend skuTier = tostring(properties.currentSku.tier)
| project
    ResourceId = id,
    SubscriptionId = tostring(subscriptionId),
    SubscriptionName = tostring(subscriptionId),
    ResourceGroup = resourceGroup,
    ResourceName = name,
    ResourceType = type,
    Location = location,
    Sku = tostring(properties.currentSku.name),
    VCpuCount = toint(properties.currentSku.capacity),
    MemoryGB = int(null),
    LicenseType = licenseType,
    HybridBenefitEnabled = iif(licenseType =~ 'BasePrice' or licenseType =~ 'AzureHybridBenefit', true, false),
    OperatingSystem = '',
    SqlEdition = skuTier,
    SqlServiceTier = skuTier
""",
        },
        {
            "family": "SQL Managed Instance",
            "query": r"""
resources
| where type =~ 'microsoft.sql/managedinstances'
| extend resourceGroup = extract(@'/resourceGroups/([^/]+)/', 1, id)
| project
    ResourceId = id,
    SubscriptionId = tostring(subscriptionId),
    SubscriptionName = tostring(subscriptionId),
    ResourceGroup = resourceGroup,
    ResourceName = name,
    ResourceType = type,
    Location = location,
    Sku = tostring(sku.name),
    VCpuCount = toint(properties.vCores),
    MemoryGB = int(null),
    LicenseType = tostring(properties.licenseType),
    HybridBenefitEnabled = iif(tostring(properties.licenseType) =~ 'BasePrice', true, false),
    OperatingSystem = '',
    SqlEdition = tostring(properties.serviceTier),
    SqlServiceTier = tostring(properties.serviceTier)
""",
        },
    ]

    collected_rows: List[dict] = []
    for query_info in queries:
        skip_token = None
        while True:
            response = invoke_resource_graph_query(
                query_info["query"],
                bearer_token,
                subscriptions=subscriptions,
                skip_token=skip_token,
            )
            rows = response.get("data") or []
            for row in rows:
                row["_resource_family"] = query_info["family"]
                collected_rows.append(row)

            skip_token = response.get("skipToken") or response.get("$skipToken")
            if not skip_token:
                break

    return collected_rows


def normalize_inventory_rows(rows: List[dict], subscription_map: dict[str, str]) -> pd.DataFrame:
    if not rows:
        return pd.DataFrame(columns=[
            "ResourceId", "VmResourceId", "SubscriptionId", "SubscriptionName", "ResourceGroup", "ResourceName", "ResourceType",
            "Location", "Sku", "VCpuCount", "MemoryGB", "LicenseType", "HybridBenefitEnabled",
            "OperatingSystem", "SqlEdition", "SqlServiceTier", "LastInventoryDateUtc",
        ])

    df = pd.DataFrame(rows)
    rename_map = {
        "ResourceId": "ResourceId",
        "VmResourceId": "VmResourceId",
        "SubscriptionId": "SubscriptionId",
        "SubscriptionName": "SubscriptionName",
        "ResourceGroup": "ResourceGroup",
        "ResourceName": "ResourceName",
        "ResourceType": "ResourceType",
        "Location": "Location",
        "Sku": "Sku",
        "VCpuCount": "VCpuCount",
        "MemoryGB": "MemoryGB",
        "LicenseType": "LicenseType",
        "HybridBenefitEnabled": "HybridBenefitEnabled",
        "OperatingSystem": "OperatingSystem",
        "SqlEdition": "SqlEdition",
        "SqlServiceTier": "SqlServiceTier",
    }
    df = df.rename(columns=rename_map)

    for column in [
        "ResourceId", "VmResourceId", "SubscriptionId", "SubscriptionName", "ResourceGroup", "ResourceName", "ResourceType",
        "Location", "Sku", "VCpuCount", "MemoryGB", "LicenseType", "HybridBenefitEnabled",
        "OperatingSystem", "SqlEdition", "SqlServiceTier",
    ]:
        if column not in df.columns:
            df[column] = None

    df["SubscriptionName"] = df["SubscriptionId"].apply(lambda value: subscription_map.get(str(value), str(value) if value else None))
    if "Sku" in df.columns:
        vm_spec_values = df["Sku"].apply(infer_vm_size_specs)
        inferred_cores = vm_spec_values.apply(lambda item: item[0])
        inferred_memory = vm_spec_values.apply(lambda item: item[1])
        df["VCpuCount"] = pd.to_numeric(df["VCpuCount"], errors="coerce").fillna(inferred_cores)
        df["MemoryGB"] = pd.to_numeric(df["MemoryGB"], errors="coerce").fillna(inferred_memory)

    df["LastInventoryDateUtc"] = datetime.now(timezone.utc).isoformat()
    df["HybridBenefitEnabled"] = df["HybridBenefitEnabled"].apply(lambda value: bool(str(value).lower() in {"1", "true", "yes"}))
    return df[[
        "ResourceId", "VmResourceId", "SubscriptionId", "SubscriptionName", "ResourceGroup", "ResourceName", "ResourceType",
        "Location", "Sku", "VCpuCount", "MemoryGB", "LicenseType", "HybridBenefitEnabled",
        "OperatingSystem", "SqlEdition", "SqlServiceTier", "LastInventoryDateUtc",
    ]].copy()


def bulk_upsert_inventory(conn, df: pd.DataFrame) -> int:
    if df.empty:
        return 0

    cur = conn.cursor()
    cur.fast_executemany = True

    cols = [
        "ResourceId", "VmResourceId", "SubscriptionId", "SubscriptionName", "ResourceGroup", "ResourceName", "ResourceType",
        "Location", "Sku", "VCpuCount", "MemoryGB", "LicenseType", "HybridBenefitEnabled",
        "OperatingSystem", "SqlEdition", "SqlServiceTier", "LastInventoryDateUtc",
    ]
    col_list = ", ".join(cols)
    merge_sql = f"""
MERGE {INVENTORY_TABLE} AS target
USING (VALUES ({", ".join("?" for _ in cols)})) AS source ({col_list})
ON target.ResourceId = source.ResourceId
WHEN MATCHED THEN
    UPDATE SET
        SubscriptionId = source.SubscriptionId,
        SubscriptionName = source.SubscriptionName,
        ResourceGroup = source.ResourceGroup,
        VmResourceId = source.VmResourceId,
        ResourceName = source.ResourceName,
        ResourceType = source.ResourceType,
        Location = source.Location,
        Sku = source.Sku,
        VCpuCount = source.VCpuCount,
        MemoryGB = source.MemoryGB,
        LicenseType = source.LicenseType,
        HybridBenefitEnabled = source.HybridBenefitEnabled,
        OperatingSystem = source.OperatingSystem,
        SqlEdition = source.SqlEdition,
        SqlServiceTier = source.SqlServiceTier,
        LastInventoryDateUtc = source.LastInventoryDateUtc
WHEN NOT MATCHED THEN
    INSERT ({col_list}) VALUES (
        source.ResourceId,
        source.VmResourceId,
        source.SubscriptionId,
        source.SubscriptionName,
        source.ResourceGroup,
        source.ResourceName,
        source.ResourceType,
        source.Location,
        source.Sku,
        source.VCpuCount,
        source.MemoryGB,
        source.LicenseType,
        source.HybridBenefitEnabled,
        source.OperatingSystem,
        source.SqlEdition,
        source.SqlServiceTier,
        source.LastInventoryDateUtc
    );
"""

    normalized = df[cols].astype(object).where(pd.notnull(df[cols]), None)
    records = normalized.itertuples(index=False, name=None)
    batch = []
    total = 0
    for rec in records:
        batch.append(rec)
        if len(batch) >= BATCH_SIZE:
            for row in batch:
                cur.execute(merge_sql, row)
            total += len(batch)
            batch = []
    if batch:
        for row in batch:
            cur.execute(merge_sql, row)
        total += len(batch)

    conn.commit()
    return total


def sync_resource_inventory(conn):
    log.info("Iniciando coleta de inventario Azure via Resource Graph.")
    subscription_map = get_resource_graph_subscription_map()
    rows = collect_resource_graph_rows(subscription_map)
    df = normalize_inventory_rows(rows, subscription_map)
    total = bulk_upsert_inventory(conn, df)
    log.info("Inventario Azure sincronizado: %d linha(s).", total)
    return total


# -----------------------------------------------------------------------------
# Modulo Custo por VM: snapshot diario do inventario de VM (Resource Graph)
# Substitui Get-AzVM / Get-AzRecoveryServicesBackupItem do VMInventory.
# -----------------------------------------------------------------------------
VM_SNAPSHOT_QUERIES = {
    "vms": r"""
resources
| where type =~ 'microsoft.compute/virtualmachines'
| project
    id, name, subscriptionId, resourceGroup, location, tags,
    size = tostring(properties.hardwareProfile.vmSize),
    osDiskId = tostring(properties.storageProfile.osDisk.managedDisk.id),
    osDiskName = tostring(properties.storageProfile.osDisk.name),
    dataDisks = properties.storageProfile.dataDisks,
    nics = properties.networkProfile.networkInterfaces
""",
    "disks": r"""
resources
| where type =~ 'microsoft.compute/disks'
| project id, name, diskSizeGB = toint(properties.diskSizeGB)
""",
    "nics": r"""
resources
| where type =~ 'microsoft.network/networkinterfaces'
| project id, ipConfigurations = properties.ipConfigurations
""",
    "backup": r"""
recoveryservicesresources
| where type =~ 'microsoft.recoveryservices/vaults/backupfabrics/protectioncontainers/protecteditems'
| where tostring(properties.backupManagementType) =~ 'AzureIaasVM'
| project
    id, subscriptionId,
    friendlyName = tostring(properties.friendlyName),
    sourceResourceId = tostring(properties.sourceResourceId),
    protectionState = tostring(properties.protectionState)
""",
}


def run_resource_graph_paged(query: str, bearer_token: str, subscriptions: List[str] | None) -> List[dict]:
    rows: List[dict] = []
    skip_token = None
    while True:
        response = invoke_resource_graph_query(query, bearer_token, subscriptions=subscriptions, skip_token=skip_token)
        rows.extend(response.get("data") or [])
        skip_token = response.get("skipToken") or response.get("$skipToken")
        if not skip_token:
            return rows


def get_tag_value(tags, name: str):
    """Leitura de tag sem diferenciar maiusculas (como o Get-TagValue do VMInventory)."""
    if not isinstance(tags, dict):
        return None
    for key, value in tags.items():
        if str(key).lower() == name.lower():
            return None if value is None else str(value)
    return None


def build_vm_snapshot(raw: dict, subscription_map: dict[str, str], vm_subscriptions: List[str]) -> tuple[list, list, list]:
    """
    Converte as respostas do Resource Graph nas linhas de VmInventorySnapshot,
    VmResourceRelation e VmBackupItem. Funcao pura (testavel sem Azure).
    """
    wanted = {name.lower() for name in vm_subscriptions}
    sub_name = lambda sid: subscription_map.get(str(sid), str(sid))  # noqa: E731

    disk_size = {str(d["id"]).lower(): d.get("diskSizeGB") for d in raw.get("disks", [])}
    nic_pips: dict[str, list] = {}
    for nic in raw.get("nics", []):
        pips = []
        for cfg in nic.get("ipConfigurations") or []:
            pip = ((cfg.get("properties") or {}).get("publicIPAddress") or {}).get("id")
            if pip:
                pips.append(str(pip))
        nic_pips[str(nic["id"]).lower()] = pips

    vm_rows, rel_rows = [], []
    for vm in raw.get("vms", []):
        sname = sub_name(vm.get("subscriptionId"))
        if sname.lower() not in wanted:
            continue
        vm_id = str(vm["id"]).lower()
        vm_rows.append({
            "VmResourceId": vm_id,
            "VmName": vm.get("name"),
            "SubscriptionId": vm.get("subscriptionId"),
            "SubscriptionName": sname,
            "ResourceGroup": vm.get("resourceGroup"),
            "Location": vm.get("location"),
            "Size": vm.get("size"),
            "TagApplication": get_tag_value(vm.get("tags"), "Application"),
            "TagEnv": get_tag_value(vm.get("tags"), "Env"),
        })
        disks = []
        if vm.get("osDiskId"):
            disks.append(("OS_DISK", vm["osDiskId"], vm.get("osDiskName")))
        for dd in vm.get("dataDisks") or []:
            did = ((dd or {}).get("managedDisk") or {}).get("id")
            if did:
                disks.append(("DATA_DISK", did, dd.get("name")))
        for relation, did, dname in disks:
            rel_rows.append({
                "VmResourceId": vm_id,
                "ResourceId": str(did).lower(),
                "Relation": relation,
                "ResourceName": dname or str(did).rsplit("/", 1)[-1],
                "DiskSizeGB": disk_size.get(str(did).lower()),
            })
        for nic in vm.get("nics") or []:
            for pip in nic_pips.get(str((nic or {}).get("id", "")).lower(), []):
                rel_rows.append({
                    "VmResourceId": vm_id,
                    "ResourceId": pip.lower(),
                    "Relation": "PUBLIC_IP",
                    "ResourceName": pip.rsplit("/", 1)[-1],
                    "DiskSizeGB": None,
                })

    bk_rows = []
    for item in raw.get("backup", []):
        sname = sub_name(item.get("subscriptionId"))
        if sname.lower() not in wanted:
            continue
        match = re.search(r"/vaults/([^/]+)/", str(item.get("id", "")), flags=re.IGNORECASE)
        if not match:
            continue
        source = item.get("sourceResourceId") or ""
        bk_rows.append({
            "VaultName": match.group(1),
            "VaultSubscriptionName": sname,
            # Mesmo criterio do VMInventory: ultimo segmento do SourceResourceId, senao o nome do item.
            "ProtectedItemName": source.rsplit("/", 1)[-1] if source else item.get("friendlyName"),
            "SourceResourceId": source.lower() or None,
            "ProtectionState": item.get("protectionState"),
        })
    return vm_rows, rel_rows, bk_rows


def write_vm_snapshot(conn, snapshot_date, vm_rows: list, rel_rows: list, bk_rows: list) -> None:
    """Regrava o snapshot do dia numa transacao (reexecucao no mesmo dia substitui)."""
    cur = conn.cursor()
    cur.fast_executemany = True
    for table in ("VmInventorySnapshot", "VmResourceRelation", "VmBackupItem"):
        cur.execute(f"DELETE FROM cost.{table} WHERE SnapshotDate = ?", snapshot_date)
    if vm_rows:
        cur.executemany(
            "INSERT INTO cost.VmInventorySnapshot (SnapshotDate, VmResourceId, VmName, SubscriptionId, SubscriptionName, "
            "ResourceGroup, Location, Size, TagApplication, TagEnv) VALUES (?,?,?,?,?,?,?,?,?,?)",
            [(snapshot_date, r["VmResourceId"], r["VmName"], r["SubscriptionId"], r["SubscriptionName"],
              r["ResourceGroup"], r["Location"], r["Size"], r["TagApplication"], r["TagEnv"]) for r in vm_rows],
        )
    if rel_rows:
        cur.executemany(
            "INSERT INTO cost.VmResourceRelation (SnapshotDate, VmResourceId, ResourceId, Relation, ResourceName, DiskSizeGB) "
            "VALUES (?,?,?,?,?,?)",
            [(snapshot_date, r["VmResourceId"], r["ResourceId"], r["Relation"], r["ResourceName"], r["DiskSizeGB"])
             for r in rel_rows],
        )
    if bk_rows:
        cur.executemany(
            "INSERT INTO cost.VmBackupItem (SnapshotDate, VaultName, VaultSubscriptionName, ProtectedItemName, "
            "SourceResourceId, ProtectionState) VALUES (?,?,?,?,?,?)",
            [(snapshot_date, r["VaultName"], r["VaultSubscriptionName"], r["ProtectedItemName"],
              r["SourceResourceId"], r["ProtectionState"]) for r in bk_rows],
        )
    conn.commit()


def sync_vm_inventory_snapshot(conn) -> int:
    log.info("Iniciando snapshot do inventario de VM (Custo por VM).")
    subscription_map = get_resource_graph_subscription_map()
    missing = [n for n in VM_COST_SUBSCRIPTIONS if n.lower() not in {v.lower() for v in subscription_map.values()}]
    if missing:
        # Sem acesso a uma subscription esperada o snapshot ficaria incompleto: falha em vez de gravar parcial.
        raise RuntimeError(f"Subscriptions de VM sem acesso no Resource Graph: {missing}")
    bearer_token = get_azure_management_token()
    subscriptions = parse_resource_graph_subscriptions() or list(subscription_map.keys()) or None
    if subscriptions is not None:
        scoped = {s.lower() for s in subscriptions}
        out_of_scope = [
            name for sid, name in subscription_map.items()
            if name.lower() in {n.lower() for n in VM_COST_SUBSCRIPTIONS} and sid.lower() not in scoped
        ]
        if out_of_scope:
            raise RuntimeError(
                f"Subscriptions de VM fora de AZURE_RESOURCE_GRAPH_SUBSCRIPTIONS: {out_of_scope}"
            )
    raw = {key: run_resource_graph_paged(q, bearer_token, subscriptions) for key, q in VM_SNAPSHOT_QUERIES.items()}
    vm_rows, rel_rows, bk_rows = build_vm_snapshot(raw, subscription_map, VM_COST_SUBSCRIPTIONS)
    if not vm_rows:
        raise RuntimeError("Resource Graph nao retornou nenhuma VM nas subscriptions configuradas.")
    snapshot_date = datetime.now(timezone.utc).date()
    write_vm_snapshot(conn, snapshot_date, vm_rows, rel_rows, bk_rows)
    log.info(
        "Snapshot de VM %s: vms=%d relacoes=%d itens de backup=%d",
        snapshot_date, len(vm_rows), len(rel_rows), len(bk_rows),
    )
    return len(vm_rows)


def build_retail_prices_url(skip: int = 0) -> str:
    filter_expression = "serviceFamily eq 'Compute' and serviceName eq 'Virtual Machines' and type eq 'Consumption'"
    query_string = urllib.parse.urlencode({
        "$filter": filter_expression,
        "currencyCode": RETAIL_PRICES_CURRENCY,
        "$top": RETAIL_PRICES_PAGE_SIZE,
        "$skip": skip,
    })
    return f"{RETAIL_PRICES_API_URL}?{query_string}"


def fetch_retail_price_rows() -> List[dict]:
    rows: List[dict] = []
    page_count = 0
    skip = 0

    while True:
        page_url = build_retail_prices_url(skip)
        req = urllib.request.Request(page_url, method="GET")
        with urllib.request.urlopen(req, timeout=120) as response:
            payload = json.loads(response.read().decode("utf-8"))

        items = payload.get("Items") or payload.get("items") or []
        if not items:
            break

        rows.extend(items)
        page_count += 1

        if len(items) < RETAIL_PRICES_PAGE_SIZE:
            break

        skip += RETAIL_PRICES_PAGE_SIZE

    log.info("Retail Prices API pages fetched: %d (rows=%d).", page_count, len(rows))
    return rows


def parse_decimal_or_zero(value) -> Decimal:
    if value is None or value == "":
        return Decimal("0")

    try:
        return Decimal(str(value))
    except InvalidOperation:
        return Decimal("0")


def normalize_region_key(value: str | None) -> str:
    if not value:
        return ""

    normalized = "".join(ch for ch in str(value).lower() if ch.isalnum())
    return normalized


def normalize_sku_key(value: str | None) -> str:
    if not value:
        return ""

    normalized = "".join(ch for ch in str(value).lower() if ch.isalnum())
    return normalized


def truncate_text(value, max_len: int):
    if value is None:
        return None

    text = str(value)
    if len(text) <= max_len:
        return text

    return text[:max_len]


def get_inventory_vm_key_filter(conn) -> set[tuple[str, str]]:
    cur = conn.cursor()
    cur.execute(
        f"""
SELECT DISTINCT Location, Sku
FROM {INVENTORY_TABLE}
WHERE ResourceType = 'Microsoft.Compute/virtualMachines'
  AND Location IS NOT NULL
  AND Sku IS NOT NULL
  AND LTRIM(RTRIM(Location)) <> ''
  AND LTRIM(RTRIM(Sku)) <> ''
"""
    )

    allowed: set[tuple[str, str]] = set()
    for location, sku in cur.fetchall():
        region_key = normalize_region_key(location)
        sku_key = normalize_sku_key(sku)
        if region_key and sku_key:
            allowed.add((region_key, sku_key))

    return allowed


def normalize_retail_rows(rows: List[dict], allowed_vm_keys: set[tuple[str, str]] | None = None) -> pd.DataFrame:
    if not rows:
        return pd.DataFrame(columns=[
            "SnapshotDateUtc", "EffectiveStartDate", "CurrencyCode", "ServiceFamily", "ServiceName", "Type",
            "ArmRegionName", "ArmSkuName", "ProductName", "MeterName", "UnitOfMeasure",
            "UnitPrice", "RetailPrice", "IsPrimaryMeterRegion",
        ])

    snapshot_date_utc = datetime.now(timezone.utc).isoformat()
    normalized_rows = []

    for row in rows:
        price_type = str(row.get("type") or "").strip()
        if price_type.lower() != "consumption":
            continue

        arm_region_name = str(row.get("armRegionName") or "").strip()
        arm_sku_name = str(row.get("armSkuName") or "").strip()
        product_name = str(row.get("productName") or "").strip()
        meter_name = str(row.get("meterName") or "").strip()

        if not arm_region_name or not arm_sku_name:
            continue

        if allowed_vm_keys:
            key = (normalize_region_key(arm_region_name), normalize_sku_key(arm_sku_name))
            if key not in allowed_vm_keys:
                continue

        searchable_name = f"{product_name} {meter_name}".lower()
        if "spot" in searchable_name:
            continue

        unit_price = parse_decimal_or_zero(row.get("unitPrice") or row.get("retailPrice"))
        retail_price = parse_decimal_or_zero(row.get("retailPrice") or row.get("unitPrice"))
        if unit_price <= 0 and retail_price <= 0:
            continue

        normalized_rows.append({
            "SnapshotDateUtc": snapshot_date_utc,
            "EffectiveStartDate": row.get("effectiveStartDate"),
            "CurrencyCode": str(row.get("currencyCode") or RETAIL_PRICES_CURRENCY),
            "ServiceFamily": row.get("serviceFamily"),
            "ServiceName": row.get("serviceName"),
            "Type": price_type,
            "ArmRegionName": arm_region_name,
            "ArmSkuName": arm_sku_name,
            "ProductName": product_name,
            "MeterName": meter_name,
            "UnitOfMeasure": row.get("unitOfMeasure"),
            "UnitPrice": float(unit_price),
            "RetailPrice": float(retail_price),
            "IsPrimaryMeterRegion": bool(row.get("isPrimaryMeterRegion") is True),
        })

    df = pd.DataFrame(normalized_rows)
    if df.empty:
        return df

    # Keep payload aligned with SQL column sizes to avoid ODBC truncation errors.
    text_max_lengths = {
        "CurrencyCode": 16,
        "ServiceFamily": 128,
        "ServiceName": 256,
        "Type": 64,
        "ArmRegionName": 128,
        "ArmSkuName": 256,
        "ProductName": 512,
        "MeterName": 512,
        "UnitOfMeasure": 128,
    }
    for col, max_len in text_max_lengths.items():
        if col in df.columns:
            df[col] = df[col].apply(lambda value: truncate_text(value, max_len))

    return df


def bulk_replace_retail_prices(conn, df: pd.DataFrame) -> int:
    if df.empty:
        return 0

    cur = conn.cursor()
    # fast_executemany may infer narrow buffers from early rows and fail with
    # "String data, right truncation" on later wider rows.
    cur.fast_executemany = False

    cur.execute(
        f"DELETE FROM {RETAIL_PRICE_TABLE} WHERE CONVERT(date, SnapshotDateUtc) = CONVERT(date, SYSUTCDATETIME())"
    )

    cols = [
        "SnapshotDateUtc", "EffectiveStartDate", "CurrencyCode", "ServiceFamily", "ServiceName", "Type",
        "ArmRegionName", "ArmSkuName", "ProductName", "MeterName", "UnitOfMeasure",
        "UnitPrice", "RetailPrice", "IsPrimaryMeterRegion",
    ]
    placeholders = ", ".join("?" for _ in cols)
    col_list = ", ".join(cols)
    sql = f"INSERT INTO {RETAIL_PRICE_TABLE} ({col_list}) VALUES ({placeholders})"

    normalized = df[cols].astype(object).where(pd.notnull(df[cols]), None)
    records = normalized.itertuples(index=False, name=None)

    batch = []
    total = 0
    for rec in records:
        batch.append(rec)
        if len(batch) >= BATCH_SIZE:
            cur.executemany(sql, batch)
            total += len(batch)
            batch = []
    if batch:
        cur.executemany(sql, batch)
        total += len(batch)

    conn.commit()
    return total


def sync_retail_prices(conn) -> int:
    if not RETAIL_PRICES_ENABLED:
        log.info("Retail price sync skipped (RETAIL_PRICES_ENABLED=0).")
        return 0

    log.info("Iniciando coleta de Retail Prices API para Virtual Machines (currency=%s).", RETAIL_PRICES_CURRENCY)
    rows = fetch_retail_price_rows()
    allowed_vm_keys = get_inventory_vm_key_filter(conn)
    log.info("Filtro de retail por inventario VM: %d chave(s) region+sku.", len(allowed_vm_keys))
    df = normalize_retail_rows(rows, allowed_vm_keys)
    total = bulk_replace_retail_prices(conn, df)
    log.info("Retail prices sincronizados: %d linha(s).", total)
    return total


# -----------------------------------------------------------------------------
# Commitments (Reservations / Savings Plans) - Modulo 7
# -----------------------------------------------------------------------------
def arm_get_all(url: str, bearer_token: str) -> List[dict]:
    """Percorre um endpoint ARM paginado por nextLink e devolve todos os itens."""
    items: List[dict] = []
    next_url: str | None = url

    while next_url:
        req = urllib.request.Request(
            next_url,
            headers={
                "Authorization": f"Bearer {bearer_token}",
                "Content-Type": "application/json",
            },
            method="GET",
        )
        try:
            with urllib.request.urlopen(req, timeout=120) as response:
                payload = json.loads(response.read().decode("utf-8"))
        except urllib.error.HTTPError as exc:
            body = exc.read().decode("utf-8", errors="ignore")
            raise RuntimeError(f"ARM GET falhou ({exc.code}) em {next_url}: {body}") from exc

        items.extend(payload.get("value") or [])
        next_url = payload.get("nextLink")

    return items


def parse_arm_datetime(value) -> datetime | None:
    if not value or not isinstance(value, str):
        return None

    text = value.strip().replace("Z", "+00:00")
    try:
        parsed = datetime.fromisoformat(text)
    except ValueError:
        try:
            parsed = datetime.fromisoformat(text[:10])
        except ValueError:
            return None

    if parsed.tzinfo is not None:
        parsed = parsed.astimezone(timezone.utc).replace(tzinfo=None)
    return parsed


def extract_utilization(utilization: dict | None) -> dict[int, float | None]:
    """Mapeia utilization.aggregates para {grain_em_dias: valor}."""
    result: dict[int, float | None] = {1: None, 7: None, 30: None}
    for aggregate in (utilization or {}).get("aggregates") or []:
        try:
            grain = int(float(aggregate.get("grain")))
        except (TypeError, ValueError):
            continue
        if grain in result:
            try:
                result[grain] = float(aggregate.get("value"))
            except (TypeError, ValueError):
                result[grain] = None
    return result


def collect_reservation_rows(bearer_token: str, synced_at: datetime) -> List[dict]:
    url = (
        "https://management.azure.com/providers/Microsoft.Capacity/reservations"
        f"?api-version={urllib.parse.quote(RESERVATIONS_API_VERSION)}&refreshSummary=true"
    )
    rows: List[dict] = []

    for item in arm_get_all(url, bearer_token):
        props = item.get("properties") or {}
        arm_id = item.get("id")
        if not arm_id:
            continue

        # name vem como "<reservationOrderId>/<reservationId>"
        composite = str(item.get("name") or "")
        order_id, _, reservation_id = composite.partition("/")
        utilization = extract_utilization(props.get("utilization"))

        rows.append({
            "CommitmentId": reservation_id or composite or arm_id,
            "CommitmentArmId": arm_id,
            "BenefitKind": "Reservation",
            "CommitmentOrderId": order_id or None,
            "CommitmentName": props.get("displayName"),
            "SkuName": (item.get("sku") or {}).get("name"),
            "ReservedResourceType": props.get("reservedResourceType"),
            "RegionId": item.get("location"),
            "RegionName": item.get("location"),
            "Quantity": props.get("quantity"),
            "CommitmentAmount": None,
            "CommitmentGrain": None,
            "CommitmentCurrency": None,
            "Term": props.get("term"),
            "BillingPlan": props.get("billingPlan"),
            "AppliedScopeType": props.get("userFriendlyAppliedScopeType") or props.get("appliedScopeType"),
            "InstanceFlexibility": props.get("instanceFlexibility"),
            "ProvisioningState": props.get("provisioningState"),
            "DisplayProvisioningState": props.get("displayProvisioningState"),
            "Archived": bool(props.get("archived")),
            "PurchaseDateUtc": parse_arm_datetime(props.get("purchaseDateTime") or props.get("purchaseDate")),
            "EffectiveDateUtc": parse_arm_datetime(props.get("effectiveDateTime") or props.get("benefitStartTime")),
            "ExpiryDateUtc": parse_arm_datetime(props.get("expiryDateTime") or props.get("expiryDate")),
            "Renew": bool(props.get("renew")),
            "RenewSourceArmId": props.get("renewSource"),
            "RenewDestinationArmId": props.get("renewDestination"),
            "Utilization1DPercent": utilization[1],
            "Utilization7DPercent": utilization[7],
            "Utilization30DPercent": utilization[30],
            "UtilizationTrend": (props.get("utilization") or {}).get("trend"),
            "LastSyncUtc": synced_at,
        })

    return rows


def collect_savings_plan_rows(bearer_token: str, synced_at: datetime) -> List[dict]:
    url = (
        "https://management.azure.com/providers/Microsoft.BillingBenefits/savingsPlans"
        f"?api-version={urllib.parse.quote(SAVINGS_PLANS_API_VERSION)}"
    )
    rows: List[dict] = []

    for item in arm_get_all(url, bearer_token):
        props = item.get("properties") or {}
        arm_id = item.get("id")
        if not arm_id:
            continue

        composite = str(item.get("name") or "")
        order_id, _, plan_id = composite.partition("/")
        commitment = props.get("commitment") or {}
        utilization = extract_utilization(props.get("utilization"))

        rows.append({
            "CommitmentId": plan_id or composite or arm_id,
            "CommitmentArmId": arm_id,
            "BenefitKind": "SavingsPlan",
            "CommitmentOrderId": order_id or None,
            "CommitmentName": props.get("displayName"),
            "SkuName": (item.get("sku") or {}).get("name"),
            "ReservedResourceType": "Compute",
            "RegionId": item.get("location"),
            "RegionName": item.get("location"),
            "Quantity": None,
            "CommitmentAmount": commitment.get("amount"),
            "CommitmentGrain": commitment.get("grain"),
            "CommitmentCurrency": commitment.get("currencyCode"),
            "Term": props.get("term"),
            "BillingPlan": props.get("billingPlan"),
            "AppliedScopeType": props.get("userFriendlyAppliedScopeType") or props.get("appliedScopeType"),
            "InstanceFlexibility": None,
            "ProvisioningState": props.get("provisioningState"),
            "DisplayProvisioningState": props.get("displayProvisioningState"),
            "Archived": False,
            "PurchaseDateUtc": parse_arm_datetime(props.get("purchaseDateTime")),
            "EffectiveDateUtc": parse_arm_datetime(props.get("effectiveDateTime") or props.get("benefitStartTime")),
            "ExpiryDateUtc": parse_arm_datetime(props.get("expiryDateTime")),
            "Renew": bool(props.get("renew")),
            "RenewSourceArmId": props.get("renewSource"),
            "RenewDestinationArmId": props.get("renewDestination"),
            "Utilization1DPercent": utilization[1],
            "Utilization7DPercent": utilization[7],
            "Utilization30DPercent": utilization[30],
            "UtilizationTrend": (props.get("utilization") or {}).get("trend"),
            "LastSyncUtc": synced_at,
        })

    return rows


COMMITMENT_COLUMNS = [
    "CommitmentId", "CommitmentArmId", "BenefitKind", "CommitmentOrderId", "CommitmentName",
    "SkuName", "ReservedResourceType", "RegionId", "RegionName", "Quantity",
    "CommitmentAmount", "CommitmentGrain", "CommitmentCurrency",
    "Term", "BillingPlan", "AppliedScopeType", "InstanceFlexibility",
    "ProvisioningState", "DisplayProvisioningState", "Archived",
    "PurchaseDateUtc", "EffectiveDateUtc", "ExpiryDateUtc",
    "Renew", "RenewSourceArmId", "RenewDestinationArmId",
    "Utilization1DPercent", "Utilization7DPercent", "Utilization30DPercent", "UtilizationTrend",
    "LastSyncUtc",
]


def bulk_upsert_commitments(conn, rows: List[dict]) -> int:
    if not rows:
        return 0

    cur = conn.cursor()
    col_list = ", ".join(COMMITMENT_COLUMNS)
    update_set = ",\n        ".join(
        f"{col} = source.{col}" for col in COMMITMENT_COLUMNS if col != "CommitmentId"
    )
    insert_values = ", ".join(f"source.{col}" for col in COMMITMENT_COLUMNS)
    merge_sql = f"""
MERGE {COMMITMENT_TABLE} AS target
USING (VALUES ({", ".join("?" for _ in COMMITMENT_COLUMNS)})) AS source ({col_list})
ON target.CommitmentId = source.CommitmentId
WHEN MATCHED THEN
    UPDATE SET
        {update_set}
WHEN NOT MATCHED THEN
    INSERT ({col_list}) VALUES ({insert_values});
"""

    total = 0
    for row in rows:
        cur.execute(merge_sql, tuple(row.get(col) for col in COMMITMENT_COLUMNS))
        total += 1

    conn.commit()
    return total


def sync_commitments(conn) -> int:
    if not COMMITMENTS_ENABLED:
        log.info("Commitment sync skipped (COMMITMENTS_ENABLED=0).")
        return 0

    log.info("Iniciando coleta de Reservations e Savings Plans.")
    bearer_token = get_azure_management_token()
    synced_at = datetime.now(timezone.utc).replace(tzinfo=None)

    rows: List[dict] = []

    # Reservas e savings plans sao recursos tenant-level: exigem Reservations
    # Reader. Sem a role, a coleta e ignorada e o dashboard opera so com FOCUS.
    try:
        reservations = collect_reservation_rows(bearer_token, synced_at)
        log.info("Reservations coletadas: %d.", len(reservations))
        rows.extend(reservations)
    except RuntimeError as ex:
        log.warning("Reservations nao coletadas (verifique a role Reservations Reader): %s", ex)

    try:
        savings_plans = collect_savings_plan_rows(bearer_token, synced_at)
        log.info("Savings Plans coletados: %d.", len(savings_plans))
        rows.extend(savings_plans)
    except RuntimeError as ex:
        log.warning("Savings Plans nao coletados (verifique as permissoes de billing benefits): %s", ex)

    total = bulk_upsert_commitments(conn, rows)
    log.info("Commitments sincronizados: %d linha(s).", total)
    return total


def find_manifests(container_client, directory: str):
    """Retorna todos os manifest.json encontrados no prefixo, ordenados por data."""
    manifests = []
    for blob in container_client.list_blobs(name_starts_with=directory):
        if blob.name.endswith("manifest.json"):
            manifests.append((blob.name, blob.last_modified))

    if not manifests:
        raise FileNotFoundError(
            f"Nenhum manifest.json encontrado em {directory}."
        )

    manifests.sort(key=lambda item: item[1])
    ordered_paths = [name for name, _ in manifests]
    log.info(
        "Encontrado(s) %d manifest(s) em %s.",
        len(ordered_paths),
        directory,
    )
    return ordered_paths


def read_manifest(container_client, manifest_path: str) -> dict:
    data = container_client.download_blob(manifest_path).readall()
    return json.loads(data)


def get_part_paths(manifest: dict):
    """
    Extrai a lista de arquivos (parts) do manifest.
    O layout do manifest FOCUS costuma trazer 'blobs' com 'blobName'.
    """
    parts = []
    blobs = manifest.get("blobs") or manifest.get("partitions") or []
    for b in blobs:
        name = b.get("blobName") or b.get("name")
        if name:
            parts.append(name)
    return parts


def extract_billing_period(manifest: dict, manifest_path: str):
    """
    Deriva o periodo de faturamento (AAAAMM) do manifest FOCUS real.
    O manifest nao traz um campo top-level "billingPeriod"/"dateRange" -- o
    periodo fica em runInfo.startDate (ISO, ex.: "2026-08-01T00:00:00") ou no
    path do blob (ex.: exports/<nome>/20260801-20260831/<runId>/manifest.json).
    """
    start_date = (manifest.get("runInfo") or {}).get("startDate")
    if start_date and len(start_date) >= 7:
        return start_date[:7].replace("-", "")  # "2026-08-01..." -> "202608"

    match = re.search(r"/(\d{8})-\d{8}/", manifest_path)
    if match:
        return match.group(1)[:6]

    return None


# -----------------------------------------------------------------------------
# Leitura e normalizacao
# -----------------------------------------------------------------------------
def parse_export_bytes(raw: bytes, part_path: str) -> pd.DataFrame:
    """
    Descompacta (quando necessario) e faz o parse do arquivo de export FOCUS.
    Os exports reais da Azure Cost Management vem com compressionMode=Gzip
    (extensao .csv.gz / .parquet.gz). pandas.read_csv/read_parquet nao
    detectam gzip automaticamente em um BytesIO sem atributo 'name', entao a
    descompactacao precisa ser feita explicitamente antes do parse.
    """
    path_lower = part_path.lower()
    if path_lower.endswith(".gz"):
        raw = gzip.decompress(raw)
        path_lower = path_lower[:-3]  # remove ".gz" para inspecionar o formato real

    buf = BytesIO(raw)
    if path_lower.endswith(".parquet"):
        df = pd.read_parquet(buf)
    else:
        # CSV do FOCUS: separador virgula, ponto como decimal (locale invariante)
        df = pd.read_csv(buf, dtype=str, keep_default_na=False, na_values=[""])
    return df


def download_part_to_df(container_client, part_path: str) -> pd.DataFrame:
    raw = container_client.download_blob(part_path).readall()
    return parse_export_bytes(raw, part_path)


def normalize_df(df: pd.DataFrame, source_blob: str) -> pd.DataFrame:
    # aplica aliases sem criar colunas duplicadas quando src e dst coexistem
    rename_map = {}
    for src, dst in COLUMN_ALIASES.items():
        if src not in df.columns or not dst:
            continue

        if dst in df.columns:
            # Prioriza valor existente em dst; usa src como fallback quando dst vier vazio.
            df[dst] = df[dst].where(df[dst].notna() & (df[dst] != ""), df[src])
        else:
            rename_map[src] = dst

    if rename_map:
        df = df.rename(columns=rename_map)

    # Remove labels de colunas duplicadas para garantir shape deterministico.
    if df.columns.duplicated().any():
        duplicated = list(dict.fromkeys(df.columns[df.columns.duplicated()].tolist()))
        log.warning("Colunas duplicadas detectadas apos alias; mantendo primeira ocorrencia: %s", duplicated)
        df = df.loc[:, ~df.columns.duplicated(keep="first")]

    # garante todas as colunas do staging
    for col in FOCUS_COLUMNS:
        if col not in df.columns:
            df[col] = None

    # normaliza Tags: se vier como dict (parquet) converte para JSON string
    def _tags_to_json(v):
        if v is None or (isinstance(v, float)):
            return None
        if isinstance(v, (dict, list)):
            return json.dumps(v, ensure_ascii=False)
        return str(v)

    df["Tags"] = df["Tags"].apply(_tags_to_json)

    # mantem apenas colunas do staging + rastreabilidade
    df = df[FOCUS_COLUMNS].copy()
    df["SourceBlobPath"] = source_blob
    return df


def sha256_bytes(data: bytes) -> bytes:
    return hashlib.sha256(data).digest()


# -----------------------------------------------------------------------------
# Carga no staging
# -----------------------------------------------------------------------------
def bulk_insert_staging(conn, df: pd.DataFrame):
    cur = conn.cursor()
    cur.fast_executemany = True

    cols = FOCUS_COLUMNS + ["SourceBlobPath"]
    placeholders = ", ".join("?" for _ in cols)
    col_list = ", ".join(cols)
    sql = f"INSERT INTO {STAGING_TABLE} ({col_list}) VALUES ({placeholders})"

    selected = df[cols]
    if selected.shape[1] != len(cols):
        raise ValueError(
            f"Quantidade de colunas inconsistente para insert: esperado={len(cols)} atual={selected.shape[1]}"
        )

    # converte NaN -> None
    normalized = selected.astype(object).where(pd.notnull(selected), None)
    records = normalized.itertuples(index=False, name=None)
    batch = []
    total = 0
    for rec in records:
        batch.append(rec)
        if len(batch) >= BATCH_SIZE:
            cur.executemany(sql, batch)
            total += len(batch)
            batch = []
    if batch:
        cur.executemany(sql, batch)
        total += len(batch)

    conn.commit()
    return total


def merge_to_fact(conn, source_blob: str):
    cur = conn.cursor()
    cur.execute("EXEC cost.usp_MergeStagingToFact @SourceBlobPath = ?", source_blob)
    conn.commit()


# -----------------------------------------------------------------------------
# Orquestracao
# -----------------------------------------------------------------------------
def parse_args(argv=None):
    parser = argparse.ArgumentParser(description="Coleta FOCUS -> SQL Server (AzureFinOps).")
    parser.add_argument(
        "--recompute",
        metavar="AAAAMM",
        action="append",
        help=(
            "Somente recalcula o Custo por VM do mes informado (pode repetir). "
            "O mes precisa estar consolidado. Nao executa a coleta."
        ),
    )
    args = parser.parse_args(argv)
    for period in args.recompute or []:
        if not re.fullmatch(r"\d{6}", period):
            parser.error(f"--recompute espera AAAAMM, recebido: {period}")
    return args


def run_recompute_only(periods: List[str]) -> None:
    conn = get_sql_connection()
    try:
        counts = vm_cost_allocation.run_vm_cost_allocation(conn, recompute=periods)
    finally:
        conn.close()
    if any(status != vm_cost_allocation.STATUS_PUBLISHED for status in counts):
        log.warning("Recalculo com meses nao publicados: %s", counts)
        sys.exit(2)
    log.info("Recalculo concluido: %s", counts)


def main(argv=None):
    args = parse_args(argv)
    configure_sdk_logging()
    try:
        azure_auth.enforce_production_guards(os.environ, SQL_CONN_STR)
    except azure_auth.CollectorSecurityError as ex:
        log.error("%s", ex)
        sys.exit(4)
    log.info("Ambiente: %s", azure_auth.resolve_environment(os.environ))
    if args.recompute:
        run_recompute_only(args.recompute)
        return

    started_at = datetime.now(timezone.utc)
    log.info("Iniciando coleta de custos Azure (FOCUS).")

    try:
        get_azure_credential()
    except azure_auth.CollectorSecurityError as ex:
        log.error("%s", ex)
        sys.exit(4)
    blob_service = get_blob_service()
    container = blob_service.get_container_client(CONTAINER_NAME)

    manifest_paths = find_manifests(container, EXPORT_DIRECTORY)

    conn = get_sql_connection()
    try:
        manifests_total = len(manifest_paths)
        manifests_with_parts = 0
        manifests_without_parts = 0
        blobs_total = 0
        blobs_done = 0
        blobs_skipped = 0
        blobs_error = 0
        rows_total = 0
        inventory_error = 0
        retail_error = 0
        retail_rows = 0
        commitment_error = 0
        commitment_rows = 0
        vm_cost_error = 0
        errors: List[Tuple[str, str]] = []

        for manifest_path in manifest_paths:
            manifest = read_manifest(container, manifest_path)
            run_id = manifest.get("runInfo", {}).get("runId") or manifest.get("runId")
            billing_period = extract_billing_period(manifest, manifest_path)
            run_meta = extract_run_metadata(manifest)

            parts = get_part_paths(manifest)
            if not parts:
                manifests_without_parts += 1
                log.warning("Manifest sem parts. Ignorando: %s", manifest_path)
                continue

            manifests_with_parts += 1
            blobs_total += len(parts)
            backfill_run_metadata(conn, parts, run_meta)

            log.info(
                "Processando manifest %s (runId=%s, billingPeriod=%s) com %d part(s).",
                manifest_path,
                run_id,
                billing_period,
                len(parts),
            )

            manifest_done = 0
            manifest_skipped = 0
            manifest_error = 0
            manifest_rows = 0

            for part in parts:
                if blob_already_ingested(conn, part):
                    blobs_skipped += 1
                    manifest_skipped += 1
                    log.info("Ignorando (ja ingerido): %s", part)
                    continue

                log.info("Baixando: %s", part)
                raw = container.download_blob(part).readall()
                file_hash = sha256_bytes(raw)

                ingestion_id = log_ingestion_start(
                    conn, part, run_id, billing_period, file_hash, run_meta
                )
                if ingestion_id is None:
                    blobs_skipped += 1
                    manifest_skipped += 1
                    log.info("Ignorando (ja ingerido): %s", part)
                    continue
                try:
                    df = parse_export_bytes(raw, part)
                    df = normalize_df(df, part)
                    rows = bulk_insert_staging(conn, df)
                    rows_total += rows
                    manifest_rows += rows
                    log.info("Staging: %d linhas de %s", rows, part)

                    merge_to_fact(conn, part)
                    log.info("Merge -> CostFact concluido para %s", part)

                    log_ingestion_finish(conn, ingestion_id, rows, "DONE")
                    blobs_done += 1
                    manifest_done += 1
                except Exception as ex:  # noqa: BLE001
                    conn.rollback()
                    err_msg = f"{type(ex).__name__}: {str(ex)}"
                    log.error("Falha no blob: %s | %s", part, err_msg)
                    log_ingestion_finish(conn, ingestion_id, 0, "ERROR", err_msg)
                    blobs_error += 1
                    manifest_error += 1
                    errors.append((part, err_msg))

            log.info(
                "Resumo do manifest: %s | done=%d skipped=%d error=%d rows=%d",
                manifest_path,
                manifest_done,
                manifest_skipped,
                manifest_error,
                manifest_rows,
            )

        try:
            inventory_rows = sync_resource_inventory(conn)
            log.info("Resumo do inventario Azure: rows=%d", inventory_rows)
        except Exception as ex:  # noqa: BLE001
            err_msg = f"{type(ex).__name__}: {str(ex)}"
            log.error("Falha na coleta de inventario Azure: %s", err_msg)
            inventory_error += 1
            errors.append(("AzureResourceGraph", err_msg))

        try:
            retail_rows = sync_retail_prices(conn)
            log.info("Resumo do retail pricing: rows=%d", retail_rows)
        except Exception as ex:  # noqa: BLE001
            err_msg = f"{type(ex).__name__}: {str(ex)}"
            log.error("Falha na coleta de retail pricing: %s", err_msg)
            retail_error += 1
            errors.append(("AzureRetailPriceApi", err_msg))

        try:
            commitment_rows = sync_commitments(conn)
            log.info("Resumo dos commitments: rows=%d", commitment_rows)
        except Exception as ex:  # noqa: BLE001
            err_msg = f"{type(ex).__name__}: {str(ex)}"
            log.error("Falha na coleta de commitments: %s", err_msg)
            commitment_error += 1
            errors.append(("AzureCommitmentApi", err_msg))

        if VM_COST_ENABLED:
            try:
                vm_rows = sync_vm_inventory_snapshot(conn)
                log.info("Resumo do snapshot de VM: vms=%d", vm_rows)
            except Exception as ex:  # noqa: BLE001
                conn.rollback()
                err_msg = f"{type(ex).__name__}: {str(ex)}"
                log.error("Falha no snapshot de inventario de VM: %s", err_msg)
                vm_cost_error += 1
                errors.append(("VmInventorySnapshot", err_msg))

            try:
                counts = vm_cost_allocation.run_vm_cost_allocation(conn)
                if counts.get(vm_cost_allocation.STATUS_INCONSISTENT):
                    vm_cost_error += 1
                    errors.append(("VmCostAllocation", f"Meses inconsistentes: {counts}"))
            except Exception as ex:  # noqa: BLE001
                conn.rollback()
                err_msg = f"{type(ex).__name__}: {str(ex)}"
                log.error("Falha na alocacao de custo por VM: %s", err_msg)
                vm_cost_error += 1
                errors.append(("VmCostAllocation", err_msg))

        duration = datetime.now(timezone.utc) - started_at
        log.info(
            "Resumo da execucao: manifests=%d (com parts=%d, sem parts=%d), blobs=%d (done=%d, skipped=%d, error=%d), inventoryError=%d, retailError=%d, retailRows=%d, commitmentError=%d, commitmentRows=%d, vmCostError=%d, rows=%d, duracao=%s",
            manifests_total,
            manifests_with_parts,
            manifests_without_parts,
            blobs_total,
            blobs_done,
            blobs_skipped,
            blobs_error,
            inventory_error,
            retail_error,
            retail_rows,
            commitment_error,
            commitment_rows,
            vm_cost_error,
            rows_total,
            str(duration).split(".")[0],
        )

        if blobs_error > 0 or inventory_error > 0 or retail_error > 0 or commitment_error > 0 or vm_cost_error > 0:
            log.warning("Erros na execucao (%d):", len(errors))
            for idx, (blob_path, err_msg) in enumerate(errors, start=1):
                log.warning("  %d) %s -> %s", idx, blob_path, err_msg)
            log.warning(
                "Coleta finalizada com erros. blobErrors=%d inventoryErrors=%d retailErrors=%d commitmentErrors=%d vmCostErrors=%d",
                blobs_error,
                inventory_error,
                retail_error,
                commitment_error,
                vm_cost_error,
            )
            sys.exit(2)
        else:
            log.info("Coleta finalizada com sucesso (sem erros).")
    finally:
        conn.close()


if __name__ == "__main__":
    try:
        main()
    except Exception as e:  # noqa: BLE001
        log.exception("Falha geral na coleta.")
        sys.exit(1)
