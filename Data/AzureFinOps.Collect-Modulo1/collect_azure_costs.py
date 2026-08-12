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
from typing import List, Tuple

import pandas as pd
import pyodbc
from azure.identity import DefaultAzureCredential
from azure.storage.blob import BlobServiceClient
from dotenv import load_dotenv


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


def log_ingestion_start(conn, blob_path, run_id, billing_period, file_hash):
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
            ingestion_id,
        )
        conn.commit()
        return ingestion_id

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
    records = (
        selected
        .where(pd.notnull(selected), None)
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
    started_at = datetime.now(timezone.utc)
    configure_sdk_logging()
    log.info("Iniciando coleta de custos Azure (FOCUS).")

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
        errors: List[Tuple[str, str]] = []

        for manifest_path in manifest_paths:
            manifest = read_manifest(container, manifest_path)
            run_id = manifest.get("runInfo", {}).get("runId") or manifest.get("runId")
            billing_period = extract_billing_period(manifest, manifest_path)

            parts = get_part_paths(manifest)
            if not parts:
                manifests_without_parts += 1
                log.warning("Manifest sem parts. Ignorando: %s", manifest_path)
                continue

            manifests_with_parts += 1
            blobs_total += len(parts)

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
                    conn, part, run_id, billing_period, file_hash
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

        duration = datetime.now(timezone.utc) - started_at
        log.info(
            "Resumo da execucao: manifests=%d (com parts=%d, sem parts=%d), blobs=%d (done=%d, skipped=%d, error=%d), rows=%d, duracao=%s",
            manifests_total,
            manifests_with_parts,
            manifests_without_parts,
            blobs_total,
            blobs_done,
            blobs_skipped,
            blobs_error,
            rows_total,
            str(duration).split(".")[0],
        )

        if blobs_error > 0:
            log.warning("Erros por blob (%d):", len(errors))
            for idx, (blob_path, err_msg) in enumerate(errors, start=1):
                log.warning("  %d) %s -> %s", idx, blob_path, err_msg)
            log.warning("Coleta finalizada com erros em %d blob(s).", blobs_error)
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
