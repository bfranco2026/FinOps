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

import os
import re
import sys
import json
import gzip
import hashlib
import logging
from datetime import datetime, timezone
from io import BytesIO

import pandas as pd
import pyodbc
from azure.identity import DefaultAzureCredential
from azure.storage.blob import BlobServiceClient

# -----------------------------------------------------------------------------
# Configuracao (use variaveis de ambiente / .env)
# -----------------------------------------------------------------------------
STORAGE_ACCOUNT_URL = os.getenv("AZURE_STORAGE_ACCOUNT_URL")   # https://<conta>.blob.core.windows.net
CONTAINER_NAME      = os.getenv("AZURE_EXPORT_CONTAINER", "cost-exports")
EXPORT_DIRECTORY    = os.getenv("AZURE_EXPORT_DIRECTORY", "focus")   # pasta do export

SQL_CONN_STR        = os.getenv("SQL_CONNECTION_STRING")       # ODBC connection string
STAGING_TABLE       = "cost.Focus_Staging"

BATCH_SIZE          = int(os.getenv("BATCH_SIZE", "5000"))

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
    "ProviderName", "PublisherName", "InvoiceIssuerName",
    "Tags",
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
)
log = logging.getLogger("collect_azure_costs")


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


def log_ingestion_start(conn, blob_path, run_id, billing_period, file_hash):
    cur = conn.cursor()
    cur.execute(
        """
        INSERT INTO cost.IngestionLog (BlobPath, ManifestRunId, BillingPeriod, FileHash, Status)
        OUTPUT INSERTED.IngestionId
        VALUES (?, ?, ?, ?, 'STARTED')
        """,
        blob_path, run_id, billing_period, file_hash,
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
def get_blob_service() -> BlobServiceClient:
    if not STORAGE_ACCOUNT_URL:
        raise RuntimeError("AZURE_STORAGE_ACCOUNT_URL nao definido.")
    cred = DefaultAzureCredential()
    return BlobServiceClient(account_url=STORAGE_ACCOUNT_URL, credential=cred)


def find_latest_manifest(container_client, directory: str):
    """Retorna o caminho do manifest.json da execucao mais recente."""
    latest = None
    latest_time = None
    for blob in container_client.list_blobs(name_starts_with=directory):
        if blob.name.endswith("manifest.json"):
            mtime = blob.last_modified
            if latest_time is None or mtime > latest_time:
                latest_time = mtime
                latest = blob.name
    if not latest:
        raise FileNotFoundError(
            f"Nenhum manifest.json encontrado em {directory}."
        )
    log.info("Manifest mais recente: %s", latest)
    return latest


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
    # aplica aliases de colunas
    rename_map = {}
    for src, dst in COLUMN_ALIASES.items():
        if src in df.columns and dst:
            rename_map[src] = dst
    if rename_map:
        df = df.rename(columns=rename_map)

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

    # converte NaN -> None
    records = (
        df[cols]
        .where(pd.notnull(df[cols]), None)
        .itertuples(index=False, name=None)
    )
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
def main():
    log.info("Iniciando coleta de custos Azure (FOCUS).")

    blob_service = get_blob_service()
    container = blob_service.get_container_client(CONTAINER_NAME)

    manifest_path = find_latest_manifest(container, EXPORT_DIRECTORY)
    manifest = read_manifest(container, manifest_path)
    run_id = manifest.get("runInfo", {}).get("runId") or manifest.get("runId")
    billing_period = extract_billing_period(manifest, manifest_path)

    parts = get_part_paths(manifest)
    if not parts:
        log.warning("Manifest sem parts. Nada a fazer.")
        return
    log.info("%d arquivo(s) part para ingerir.", len(parts))

    conn = get_sql_connection()
    try:
        for part in parts:
            if blob_already_ingested(conn, part):
                log.info("Ignorando (ja ingerido): %s", part)
                continue

            log.info("Baixando: %s", part)
            raw = container.download_blob(part).readall()
            file_hash = sha256_bytes(raw)

            ingestion_id = log_ingestion_start(
                conn, part, run_id, billing_period, file_hash
            )
            try:
                df = parse_export_bytes(raw, part)
                df = normalize_df(df, part)
                rows = bulk_insert_staging(conn, df)
                log.info("Staging: %d linhas de %s", rows, part)

                merge_to_fact(conn, part)
                log.info("Merge -> CostFact concluido para %s", part)

                log_ingestion_finish(conn, ingestion_id, rows, "DONE")
            except Exception as ex:  # noqa: BLE001
                conn.rollback()
                log.exception("Erro ao processar %s", part)
                log_ingestion_finish(conn, ingestion_id, 0, "ERROR", str(ex))

        log.info("Coleta finalizada com sucesso.")
    finally:
        conn.close()


if __name__ == "__main__":
    try:
        main()
    except Exception as e:  # noqa: BLE001
        log.exception("Falha geral na coleta.")
        sys.exit(1)
