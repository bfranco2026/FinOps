#!/usr/bin/env python3
# =============================================================================
# vm_cost_allocation.py
# -----------------------------------------------------------------------------
# Modulo Custo por VM (ver FinOps/Docs/Plano_Dashboard_Custo_por_VM.md).
#
# Porta das secoes 1 a 6 de VMInventory/build_vm_cost_report.py: aloca o custo
# FOCUS de um mes CONSOLIDADO por VM, em 11 categorias, e o que sobra vai para
# "Unallocated" com um motivo. Nomes de categoria e textos de motivo sao
# identicos aos do VMInventory, para permitir a comparacao (paridade).
#
# Diretriz: precisao. So meses consolidados sao calculados; nenhum custo pode
# sumir (Allocated + Unallocated = TotalBilled, tolerancia US$ 0,01); um mes
# fora disso fica com Status = 'Inconsistent' e nao e exibido pela API.
#
# Diferencas deliberadas em relacao ao script (todas para nao perder custo):
#   - Licenca ASR ("VM Replicated to Azure") sem VM replicada vai para
#     Unallocated (no script o custo desaparecia).
#   - Compras (Purchase) que nao sao de reserva vao para Unallocated pelo
#     BilledCost (no script eram marcadas como usadas e desapareciam).
#   - Linhas com x_SkuMeterCategory / SkuMeter / ResourceName vazios nao sao
#     descartadas pelos groupby (no script o pandas as descartava).
#   - Itens de backup duplicados no mesmo vault contam uma vez.
#   - Nome de VM ambiguo (duas VMs com o mesmo nome) nao e atribuido por
#     suposicao: o custo casado por nome vai para Unallocated.
#
# O modulo nao depende de Azure SDK: a funcao allocate() e pura (DataFrames
# de entrada e saida) e a camada SQL recebe uma conexao pyodbc pronta.
# =============================================================================

from __future__ import annotations

import calendar
import json
import logging
import os
import re
from dataclasses import dataclass, field
from datetime import date, datetime, timedelta, timezone
from decimal import Decimal
from typing import Iterable, List, Optional

import pandas as pd

log = logging.getLogger("vm_cost_allocation")

# -----------------------------------------------------------------------------
# Constantes (identicas ao build_vm_cost_report.py)
# -----------------------------------------------------------------------------
CATS = [
    "Compute (PAYG)", "Reservation (amortized)", "OS License", "Disks", "Public IP", "Network (VM)",
    "Backup - protected instance", "Backup - storage", "Backup - restore points",
    "ASR - replica disks", "ASR - vault license",
]

REASON_ASR_LICENSE_NO_VM = "ASR license with no replicated VM in inventory"
REASON_AMBIGUOUS_VM_NAME = "Ambiguous VM name"
REASON_NON_RESERVATION_PURCHASE = "Purchase not related to a reservation"

TOLERANCE = 0.01

STATUS_PUBLISHED = "Published"
STATUS_INCONSISTENT = "Inconsistent"

COVERAGE_FULL = "Full"
COVERAGE_PARTIAL = "Partial"
COVERAGE_LATER = "LaterSnapshot"

DEFAULT_EXPORTS = (
    "devtest-focus-cost,disasterrecovery-focus-cost,infrastructure-focus-cost,"
    "production-focus-cost,swmintl-focus-cost"
)


def _env_list(name: str, default: str) -> List[str]:
    return [p.strip() for p in os.getenv(name, default).split(",") if p.strip()]


VM_COST_DR_SUBSCRIPTION = os.getenv("VM_COST_DR_SUBSCRIPTION", "Disaster Recovery")
VM_COST_EXPORTS = _env_list("VM_COST_EXPORTS", DEFAULT_EXPORTS)
VM_COST_CLOSE_DAY = int(os.getenv("VM_COST_CLOSE_DAY", "6"))


# -----------------------------------------------------------------------------
# Resultado
# -----------------------------------------------------------------------------
@dataclass
class AllocationResult:
    vms: pd.DataFrame                    # VmResourceId, VmName, SubscriptionName, ResourceGroup, Application, Env, Size
    allocations: pd.DataFrame            # VmResourceId, Category, ResourceId, ResourceName, Cost, Note
    unallocated: pd.DataFrame            # Reason, SubscriptionName, ResourceType, ResourceName, Cost
    total_billed: float
    orders_without_purchase: List[str] = field(default_factory=list)

    @property
    def allocated_total(self) -> float:
        return float(self.allocations.Cost.sum()) if not self.allocations.empty else 0.0

    @property
    def unallocated_total(self) -> float:
        return float(self.unallocated.Cost.sum()) if not self.unallocated.empty else 0.0

    @property
    def difference(self) -> float:
        return self.allocated_total + self.unallocated_total - self.total_billed

    def per_vm(self) -> pd.DataFrame:
        """Pivot igual a aba Cost_per_VM (uma linha por VM, 11 categorias)."""
        piv = (
            self.allocations.pivot_table(index="VmResourceId", columns="Category", values="Cost", aggfunc="sum")
            if not self.allocations.empty else pd.DataFrame()
        )
        out = self.vms.set_index("VmResourceId").join(piv, how="left")
        for c in CATS:
            if c not in out.columns:
                out[c] = 0.0
        out[CATS] = out[CATS].fillna(0.0)
        out["VM Total"] = out[CATS].sum(axis=1)
        out["Total excl. ASR"] = out["VM Total"] - out["ASR - replica disks"] - out["ASR - vault license"]
        return out.reset_index()


# -----------------------------------------------------------------------------
# Alocacao (funcao pura)
# -----------------------------------------------------------------------------
COST_COLUMNS = [
    "ChargePeriodStart", "SubscriptionName", "ResourceId", "ResourceName", "ChargeCategory",
    "BilledCost", "EffectiveCost", "ConsumedQuantity", "PricingQuantity",
    "CommitmentDiscountId", "CommitmentDiscountName", "SkuMeter", "SkuMeterCategory",
]


def _s(series: pd.Series) -> pd.Series:
    """Texto sem NaN."""
    return series.astype(object).where(series.notna(), "").astype(str)


def allocate(
    costs: pd.DataFrame,
    vms: pd.DataFrame,
    relations: pd.DataFrame,
    backups: pd.DataFrame,
    dr_subscription: str = VM_COST_DR_SUBSCRIPTION,
) -> AllocationResult:
    """
    costs:     linhas FOCUS do mes (COST_COLUMNS). SubscriptionName = SubAccountName.
    vms:       VmResourceId, VmName, SubscriptionName, ResourceGroup, Application, Env, Size
    relations: VmResourceId, ResourceId, Relation (OS_DISK/DATA_DISK/PUBLIC_IP), ResourceName, DiskSizeGB
    backups:   VaultName, ProtectedItemName, SourceResourceId
    """
    a = costs.copy().reset_index(drop=True)
    for c in ("BilledCost", "EffectiveCost", "ConsumedQuantity", "PricingQuantity"):
        a[c] = pd.to_numeric(a[c], errors="coerce").fillna(0.0).astype(float)
    for c in ("SubscriptionName", "ResourceName", "ChargeCategory", "CommitmentDiscountId",
              "CommitmentDiscountName", "SkuMeter", "SkuMeterCategory", "ResourceId"):
        a[c] = _s(a[c])
    a["rid"] = a.ResourceId.str.lower()
    a["rt"] = a.rid.str.extract(r"/providers/([^/]+/[^/]+)")[0].fillna("")
    a["row"] = range(len(a))
    total_billed = float(a.BilledCost.sum())
    usage = a[a.ChargeCategory != "Purchase"]
    purch = a[a.ChargeCategory == "Purchase"].copy()

    vms = vms.copy()
    vms["VmResourceId"] = vms.VmResourceId.str.lower()
    vms = vms.drop_duplicates("VmResourceId", keep="last").reset_index(drop=True)
    vmids = set(vms.VmResourceId)
    name_count = vms.VmName.str.lower().value_counts()
    name2vm = {
        n.lower(): v for n, v in zip(vms.VmName, vms.VmResourceId) if name_count[n.lower()] == 1
    }
    ambiguous_names = set(name_count[name_count > 1].index)
    vmname = dict(zip(vms.VmResourceId, vms.VmName))

    rel = relations.copy()
    if rel.empty:
        rel = pd.DataFrame(columns=["VmResourceId", "ResourceId", "Relation", "ResourceName", "DiskSizeGB"])
    rel["VmResourceId"] = rel.VmResourceId.str.lower()
    rel["ResourceId"] = rel.ResourceId.str.lower()
    rel = rel[rel.VmResourceId.isin(vmids)]

    alloc_rows: list = []
    used: set = set()

    def add(vm, cat, cost, rname, rid, note=""):
        alloc_rows.append([vm, cat, rid, rname, float(cost), note])

    # 1 VM rows (Compute / OS License / Network)
    vr = usage[usage.rid.isin(vmids)]
    for (rid, mc), g in vr.groupby(["rid", "SkuMeterCategory"]):
        cat = "OS License" if "License" in mc else ("Network (VM)" if mc in ("Bandwidth", "Virtual Network") else "Compute (PAYG)")
        add(rid, cat, g.EffectiveCost.sum(), g.ResourceName.iloc[0], rid, mc)
    used |= set(vr.row)

    # 2 disks / public IP
    ded = rel[rel.Relation.isin(["OS_DISK", "DATA_DISK", "PUBLIC_IP"])]
    rid2 = {r.ResourceId: (r.VmResourceId, "Disks" if "DISK" in r.Relation else "Public IP") for r in ded.itertuples()}
    dr_ = usage[usage.rid.isin(rid2)]
    for rid, g in dr_.groupby("rid"):
        k, cat = rid2[rid]
        add(k, cat, g.EffectiveCost.sum(), g.ResourceName.iloc[0], rid)
    used |= set(dr_.row)

    # 3 reservations
    purch["order"] = purch.CommitmentDiscountId.str.lower().str.extract(r"reservationorders/([^/]+)")[0]
    ru = usage[usage.CommitmentDiscountId != ""].copy()
    ru["order"] = ru.CommitmentDiscountId.str.lower().str.extract(r"reservationorders/([^/]+)")[0]
    res_purch = purch[purch.order.notna()]
    P = res_purch.groupby("order").agg(Name=("CommitmentDiscountName", "first"), Cost=("BilledCost", "sum")).reset_index()
    res_unalloc: list = []
    for p in P.itertuples():
        u = ru[ru.order == p.order]
        tot = u.ConsumedQuantity.sum()
        for v in u.groupby(["rid", "ResourceName"]).ConsumedQuantity.sum().reset_index().itertuples():
            c = p.Cost * v.ConsumedQuantity / tot if tot else 0
            if v.rid in vmids:
                add(v.rid, "Reservation (amortized)", c, p.Name, p.order, f"{v.ConsumedQuantity:.1f} h of {tot:.1f} h")
            else:
                res_unalloc.append(["Reservation share of VM not in inventory", "Reservation",
                                    "microsoft.capacity/reservationorders", f"{p.Name} -> {v.ResourceName}", c])
        if tot == 0:
            res_unalloc.append(["Reservation with no usage in month", "Reservation",
                                "microsoft.capacity/reservationorders", p.Name, p.Cost])
    used |= set(res_purch.row)
    orders_no_purchase = sorted(set(ru.order.dropna()) - set(P.order))

    # 4 backup vaults
    bk = backups.copy()
    if bk.empty:
        bk = pd.DataFrame(columns=["VaultName", "ProtectedItemName", "SourceResourceId"])
    bk = bk[bk.VaultName.notna() & (bk.VaultName.astype(str) != "")].copy()
    bk["SourceResourceId"] = _s(bk.SourceResourceId).str.lower()
    bk["ProtectedItemName"] = _s(bk.ProtectedItemName)

    def backup_vm(r) -> Optional[str]:
        if r.SourceResourceId in vmids:
            return r.SourceResourceId
        return name2vm.get(r.ProtectedItemName.lower())

    bk["vm"] = [backup_vm(r) for r in bk.itertuples()]
    gb: dict = {}
    for r in rel[rel.Relation.isin(["OS_DISK", "DATA_DISK"])].itertuples():
        size = pd.to_numeric(r.DiskSizeGB, errors="coerce")
        gb[r.VmResourceId] = gb.get(r.VmResourceId, 0) + (int(size) if pd.notna(size) else 0)
    vrows = usage[usage.rt == "microsoft.recoveryservices/vaults"]
    for (vn, sub), g in vrows.groupby(["ResourceName", "SubscriptionName"]):
        mk = sorted(set(bk[bk.VaultName.str.lower() == vn.lower()].vm.dropna()))
        for meter, gm in g.groupby("SkuMeter"):
            if "Replicated" in meter:
                continue
            if not mk:
                continue
            c = gm.EffectiveCost.sum()
            if "Protected" in meter:
                w = {k: 1 for k in mk}
                cat = "Backup - protected instance"
            else:
                w = {k: max(gb.get(k, 0), 1) for k in mk}
                cat = "Backup - storage"
            s = sum(w.values())
            for k in mk:
                add(k, cat, c * w[k] / s, vn, gm.rid.iloc[0], meter)
        if mk:
            used |= set(g[~g.SkuMeter.str.contains("Replicated")].row)

    rp = usage[usage.rt == "microsoft.compute/restorepointcollections"].copy()
    rp["vmname"] = rp.rid.str.extract(r"restorepointcollections/azurebackup_(.+)_\d+$")[0]
    rp["vm"] = rp.vmname.map(name2vm)
    rpok = rp[rp.vm.notna()]
    for (k, rid), g in rpok.groupby(["vm", "rid"]):
        add(k, "Backup - restore points", g.EffectiveCost.sum(), g.ResourceName.iloc[0], rid)
    used |= set(rpok.row)
    rp_ambiguous = set(rp[rp.vmname.isin(ambiguous_names)].row)

    # 5 ASR
    src = {}
    for r in rel[rel.Relation.isin(["OS_DISK", "DATA_DISK"])].itertuples():
        src[_s(pd.Series([r.ResourceName])).iloc[0].lower()] = r.VmResourceId
    drd = usage[(usage.SubscriptionName == dr_subscription) & (usage.rt == "microsoft.compute/disks")].copy()
    drd["vm"] = drd.ResourceName.str.lower().str.replace(r"-asrreplica$", "", regex=True).map(src)
    for (vm, rn, rid), g in drd[drd.vm.notna()].groupby(["vm", "ResourceName", "rid"]):
        add(vm, "ASR - replica disks", g.EffectiveCost.sum(), rn, rid)
    used |= set(drd[drd.vm.notna()].row)
    asr_vms = sorted(drd[drd.vm.notna()].vm.unique())
    av = usage[usage.SkuMeter.str.contains("Replicated to Azure")]
    if asr_vms and not av.empty:
        asr_cost = av.EffectiveCost.sum()
        for k in asr_vms:
            add(k, "ASR - vault license", asr_cost / len(asr_vms), av.ResourceName.iloc[0], av.rid.iloc[0],
                "Equal split per replicated VM")
        used |= set(av.row)
    asr_license_rows = set(av.row)

    # 6 unallocated
    un = a[~a.row.isin(used)].copy()

    def reason(r):
        rt, n = r.rt, str(r.ResourceName)
        if r.row in rp_ambiguous:
            return REASON_AMBIGUOUS_VM_NAME
        if r.row in asr_license_rows:
            return REASON_ASR_LICENSE_NO_VM
        if r.ChargeCategory == "Purchase":
            return REASON_NON_RESERVATION_PURCHASE
        if rt == "microsoft.compute/disks":
            if r.SubscriptionName == dr_subscription:
                return "ASR test failover disk"
            if n.lower().startswith("ms-asr"):
                return "ASR disk (seed/test)"
            return "Disk not attached to an inventoried VM (orphan?)"
        if rt == "microsoft.compute/virtualmachines":
            return "DR/restore test VM" if r.SubscriptionName == dr_subscription else "VM not in inventory"
        if rt == "microsoft.recoveryservices/vaults":
            return "Vault with no mapped VMs"
        if rt == "microsoft.compute/restorepointcollections":
            return "Restore points of VM not in inventory"
        return "Shared / non-VM service"

    if not un.empty:
        un["Reason"] = un.apply(reason, axis=1)
        # Compras: o custo esta em BilledCost (EffectiveCost = 0 nas linhas Purchase).
        un["Cost"] = un.EffectiveCost.where(un.ChargeCategory != "Purchase", un.BilledCost)
        ung = (
            un.groupby(["Reason", "SubscriptionName", "rt", "ResourceName"])
            .agg(Cost=("Cost", "sum")).reset_index()
            .sort_values(["Reason", "Cost"], ascending=[True, False])
        )
    else:
        ung = pd.DataFrame(columns=["Reason", "SubscriptionName", "rt", "ResourceName", "Cost"])
    if res_unalloc:
        ung = pd.concat([ung, pd.DataFrame(res_unalloc, columns=ung.columns)], ignore_index=True)
    ung = ung[ung.Cost.astype(float).abs() > 0.0001].rename(columns={"rt": "ResourceType"}).reset_index(drop=True)

    allocations = pd.DataFrame(alloc_rows, columns=["VmResourceId", "Category", "ResourceId", "ResourceName", "Cost", "Note"])
    vm_out = vms[["VmResourceId", "VmName", "SubscriptionName", "ResourceGroup", "Application", "Env", "Size"]].copy()
    return AllocationResult(
        vms=vm_out,
        allocations=allocations,
        unallocated=ung,
        total_billed=total_billed,
        orders_without_purchase=orders_no_purchase,
    )


# -----------------------------------------------------------------------------
# Fechamento do mes
# -----------------------------------------------------------------------------
def period_bounds(period: str) -> tuple[date, date]:
    y, m = int(period[:4]), int(period[4:6])
    return date(y, m, 1), date(y, m, calendar.monthrange(y, m)[1])


def close_date(period: str, close_day: int = VM_COST_CLOSE_DAY) -> date:
    """Data a partir da qual o mes pode ser considerado consolidado (dia N do mes seguinte)."""
    _, last = period_bounds(period)
    nxt = last + timedelta(days=1)
    return date(nxt.year, nxt.month, min(close_day, calendar.monthrange(nxt.year, nxt.month)[1]))


@dataclass
class ClosureCheck:
    period: str
    closed: bool
    message: str
    source_runs: list = field(default_factory=list)


def evaluate_closure(period: str, runs: pd.DataFrame, fact_runs: pd.DataFrame, today: date,
                     expected_exports: Iterable[str] = VM_COST_EXPORTS,
                     close_day: int = VM_COST_CLOSE_DAY) -> ClosureCheck:
    """
    runs:      um registro por run do export no IngestionLog para o periodo:
               ExportName, ManifestRunId, RunEndDate (date), RunSubmittedUtc (datetime), AllPartsDone (bool)
    fact_runs: runs que originaram as linhas da CostFact do periodo: ExportName, ManifestRunId
               (ExportName vazio = linha sem IngestionLog correspondente)

    Consolidado quando:
      - hoje >= dia `close_day` do mes seguinte;
      - para cada export esperado, o run mais recente (RunSubmittedUtc) esta completo (todas as
        parts DONE), cobre ate o ultimo dia do mes e foi gerado depois do fim do mes;
      - a CostFact do periodo contem exatamente esses runs (nem mais antigos, nem de fora).
    """
    first, last = period_bounds(period)
    cdate = close_date(period, close_day)
    if today < cdate:
        return ClosureCheck(period, False, f"Aguardando a data de corte {cdate.isoformat()}.")
    problems = []
    latest_runs = []
    month_end = datetime(last.year, last.month, last.day, tzinfo=timezone.utc) + timedelta(days=1)
    for exp in expected_exports:
        r = runs[runs.ExportName == exp]
        if r.empty:
            problems.append(f"{exp}: nenhum run carregado")
            continue
        r = r.sort_values("RunSubmittedUtc").iloc[-1]
        sub = pd.Timestamp(r.RunSubmittedUtc)
        sub = sub.tz_localize("UTC") if sub.tzinfo is None else sub
        end = pd.Timestamp(r.RunEndDate).date() if pd.notna(r.RunEndDate) else None
        if not bool(r.AllPartsDone):
            problems.append(f"{exp}: run mais recente {r.ManifestRunId} com parts nao concluidas")
        elif end != last:
            problems.append(f"{exp}: run mais recente cobre ate {end}, esperado {last}")
        elif sub < month_end:
            problems.append(f"{exp}: run mais recente gerado em {sub.isoformat()}, antes do fim do mes")
        latest_runs.append({"exportName": exp, "runId": r.ManifestRunId,
                            "runSubmittedUtc": sub.isoformat()})
    expected_ids = {x["runId"] for x in latest_runs}
    loaded_ids = set(fact_runs.ManifestRunId.dropna()) if not fact_runs.empty else set()
    if not fact_runs.empty and (fact_runs.ExportName.isna() | (fact_runs.ExportName == "")).any():
        problems.append("CostFact contem linhas sem IngestionLog/ExportName correspondente")
    if loaded_ids - expected_ids:
        problems.append(f"CostFact contem runs que nao sao os mais recentes: {sorted(loaded_ids - expected_ids)}")
    missing = expected_ids - loaded_ids
    if missing and not problems:
        problems.append(f"Runs mais recentes sem linhas na CostFact: {sorted(missing)}")
    if problems:
        return ClosureCheck(period, False, "; ".join(problems), latest_runs)
    return ClosureCheck(period, True, "Consolidado.", latest_runs)


# -----------------------------------------------------------------------------
# Inventario do mes (uniao dos snapshots)
# -----------------------------------------------------------------------------
@dataclass
class PeriodInventory:
    vms: pd.DataFrame
    relations: pd.DataFrame
    backups: pd.DataFrame
    coverage: str
    snapshot_from: Optional[date]
    snapshot_to: Optional[date]


def build_period_inventory(period: str, vm_snap: pd.DataFrame, rel_snap: pd.DataFrame,
                           bk_snap: pd.DataFrame) -> Optional[PeriodInventory]:
    """
    Usa a uniao dos snapshots com SnapshotDate dentro do mes. Sem snapshot no mes,
    usa o snapshot mais antigo posterior ao mes (LaterSnapshot, mesma condicao do
    VMInventory, e sinalizada). Sem nenhum dos dois, retorna None (mes nao calculado).
    """
    first, last = period_bounds(period)
    dates = sorted({pd.Timestamp(d).date() for d in vm_snap.SnapshotDate.unique()}) if not vm_snap.empty else []
    in_month = [d for d in dates if first <= d <= last]
    if in_month:
        chosen = in_month
        coverage = COVERAGE_FULL if len(in_month) == (last - first).days + 1 else COVERAGE_PARTIAL
    else:
        later = [d for d in dates if d > last]
        if not later:
            return None
        chosen = [later[0]]
        coverage = COVERAGE_LATER

    def pick(df: pd.DataFrame) -> pd.DataFrame:
        if df.empty:
            return df
        d = df.SnapshotDate.map(lambda x: pd.Timestamp(x).date())
        return df[d.isin(chosen)].assign(_d=d[d.isin(chosen)])

    v = pick(vm_snap).sort_values("_d")
    v = v.assign(VmResourceId=v.VmResourceId.str.lower()).drop_duplicates("VmResourceId", keep="last")
    vms = v.rename(columns={"TagApplication": "Application", "TagEnv": "Env"})[
        ["VmResourceId", "VmName", "SubscriptionName", "ResourceGroup", "Application", "Env", "Size"]]
    r = pick(rel_snap)
    if not r.empty:
        r = r.sort_values("_d")
        r = r.assign(VmResourceId=r.VmResourceId.str.lower(), ResourceId=r.ResourceId.str.lower())
        r = r.drop_duplicates(["VmResourceId", "ResourceId", "Relation"], keep="last")
        r = r[["VmResourceId", "ResourceId", "Relation", "ResourceName", "DiskSizeGB"]]
    b = pick(bk_snap)
    if not b.empty:
        b = b.sort_values("_d")
        b = b.assign(key=b.VaultName.str.lower() + "|" + _s(b.SourceResourceId).str.lower() + "|" + _s(b.ProtectedItemName).str.lower())
        b = b.drop_duplicates("key", keep="last")[["VaultName", "ProtectedItemName", "SourceResourceId"]]
    return PeriodInventory(vms.reset_index(drop=True), r.reset_index(drop=True) if not r.empty else r,
                           b.reset_index(drop=True) if not b.empty else b, coverage, chosen[0], chosen[-1])


# -----------------------------------------------------------------------------
# Camada SQL
# -----------------------------------------------------------------------------
def _query_df(conn, sql: str, *params) -> pd.DataFrame:
    cur = conn.cursor()
    cur.execute(sql, *params)
    cols = [c[0] for c in cur.description]
    rows = [tuple(r) for r in cur.fetchall()]
    df = pd.DataFrame.from_records(rows, columns=cols)
    for c in df.columns:
        if len(df) and isinstance(df[c].dropna().iloc[0] if df[c].notna().any() else None, Decimal):
            df[c] = df[c].astype(float)
    return df


def candidate_periods(conn, today: date) -> List[str]:
    """Meses com carga FOCUS cuja data de corte ja passou."""
    df = _query_df(conn, "SELECT DISTINCT BillingPeriod FROM cost.IngestionLog WHERE Status = 'DONE' AND BillingPeriod IS NOT NULL")
    return sorted(p for p in df.BillingPeriod.astype(str) if re.fullmatch(r"\d{6}", p) and close_date(p) <= today)


def check_closure(conn, period: str, today: date) -> ClosureCheck:
    runs = _query_df(conn, """
        SELECT ExportName, ManifestRunId,
               MAX(RunEndDate) AS RunEndDate, MAX(RunSubmittedUtc) AS RunSubmittedUtc,
               CAST(MIN(CASE WHEN Status = 'DONE' THEN 1 ELSE 0 END) AS bit) AS AllPartsDone
        FROM cost.IngestionLog
        WHERE BillingPeriod = ? AND ExportName IS NOT NULL
        GROUP BY ExportName, ManifestRunId
    """, period)
    fact_runs = _query_df(conn, """
        SELECT DISTINCT il.ExportName, il.ManifestRunId
        FROM (SELECT DISTINCT SourceBlobPath FROM cost.CostFact WHERE BillingPeriod = ?) cf
        LEFT JOIN cost.IngestionLog il ON il.BlobPath = cf.SourceBlobPath
    """, period)
    if runs.empty:
        runs = pd.DataFrame(columns=["ExportName", "ManifestRunId", "RunEndDate", "RunSubmittedUtc", "AllPartsDone"])
    return evaluate_closure(period, runs, fact_runs, today)


def missing_vm_cost_columns(conn, period: str) -> int:
    """Blobs da CostFact do periodo carregados sem as colunas do modulo (precisam de recarga)."""
    df = _query_df(conn, """
        SELECT COUNT(*) AS n
        FROM (SELECT DISTINCT SourceBlobPath FROM cost.CostFact WHERE BillingPeriod = ?) cf
        LEFT JOIN cost.IngestionLog il ON il.BlobPath = cf.SourceBlobPath
        WHERE ISNULL(il.HasVmCostColumns, 0) = 0
    """, period)
    return int(df.n.iloc[0])


def load_costs(conn, period: str) -> pd.DataFrame:
    first, last = period_bounds(period)
    return _query_df(conn, """
        SELECT ChargePeriodStart, SubscriptionName, ResourceId, ResourceName, ChargeCategory,
               BilledCost, EffectiveCost, ConsumedQuantity, PricingQuantity,
               CommitmentDiscountId, CommitmentDiscountName, SkuMeter, SkuMeterCategory
        FROM cost.CostFact
        WHERE BillingPeriod = ? AND ChargePeriodStart BETWEEN ? AND ?
    """, period, first, last)


def load_inventory(conn, period: str) -> Optional[PeriodInventory]:
    first, last = period_bounds(period)
    # Snapshots do mes; se nao houver, o primeiro posterior ao mes.
    snap_dates = _query_df(conn, """
        SELECT DISTINCT SnapshotDate FROM cost.VmInventorySnapshot
        WHERE SnapshotDate BETWEEN ? AND ?
        UNION
        SELECT MIN(SnapshotDate) FROM cost.VmInventorySnapshot WHERE SnapshotDate > ?
    """, first, last, last)
    dates = [d for d in snap_dates.SnapshotDate if pd.notna(d)]
    if not dates:
        return None
    lo, hi = min(dates), max(dates)
    vm = _query_df(conn, "SELECT * FROM cost.VmInventorySnapshot WHERE SnapshotDate BETWEEN ? AND ?", lo, hi)
    rel = _query_df(conn, "SELECT * FROM cost.VmResourceRelation WHERE SnapshotDate BETWEEN ? AND ?", lo, hi)
    bk = _query_df(conn, "SELECT * FROM cost.VmBackupItem WHERE SnapshotDate BETWEEN ? AND ?", lo, hi)
    return build_period_inventory(period, vm, rel, bk)


def periods_needing_compute(conn, periods: List[str]) -> List[str]:
    """Meses sem resultado, ou com carga FOCUS concluida depois do ultimo calculo."""
    if not periods:
        return []
    df = _query_df(conn, """
        SELECT s.BillingPeriod, s.ComputedAtUtc,
               (SELECT MAX(il.FinishedAtUtc) FROM cost.IngestionLog il
                WHERE il.BillingPeriod = s.BillingPeriod AND il.Status = 'DONE') AS LastIngestUtc
        FROM cost.VmCostPeriodSummary s
    """)
    done = {}
    for r in df.itertuples():
        done[str(r.BillingPeriod)] = (r.ComputedAtUtc, r.LastIngestUtc)
    out = []
    for p in periods:
        if p not in done:
            out.append(p)
            continue
        computed, last_ingest = done[p]
        if last_ingest is not None and pd.notna(last_ingest) and last_ingest > computed:
            out.append(p)
    return out


def _none(v):
    if v is None:
        return None
    try:
        if pd.isna(v):
            return None
    except (TypeError, ValueError):
        pass
    return v


_MONEY_SCALE = Decimal("1e-10")


def _money(v) -> Decimal:
    """Valor para as colunas decimal(38,10). Com fast_executemany o pyodbc recusa um Decimal com mais de 10 casas
    ("Converting decimal loses precision") em vez de arredondar, e repr() de um float pode ter ate 17 digitos."""
    return Decimal(repr(float(v))).quantize(_MONEY_SCALE)


def write_result(conn, period: str, status: str, message: Optional[str], closure: ClosureCheck,
                 inv: Optional[PeriodInventory], res: Optional[AllocationResult]) -> None:
    """Regrava o periodo inteiro numa transacao."""
    cur = conn.cursor()
    cur.fast_executemany = True
    for t in ("VmCostAllocation", "VmCostUnallocated", "VmCostPeriodVm", "VmCostPeriodSummary"):
        cur.execute(f"DELETE FROM cost.{t} WHERE BillingPeriod = ?", period)
    if res is not None:
        if not res.vms.empty:
            cur.executemany(
                "INSERT INTO cost.VmCostPeriodVm (BillingPeriod, VmResourceId, VmName, SubscriptionName, ResourceGroup, Application, Env, Size) VALUES (?,?,?,?,?,?,?,?)",
                [(period, r.VmResourceId, r.VmName, _none(r.SubscriptionName), _none(r.ResourceGroup),
                  _none(r.Application), _none(r.Env), _none(r.Size)) for r in res.vms.itertuples()])
        if not res.allocations.empty:
            cur.executemany(
                "INSERT INTO cost.VmCostAllocation (BillingPeriod, VmResourceId, Category, ResourceId, ResourceName, Cost, Note) VALUES (?,?,?,?,?,?,?)",
                [(period, r.VmResourceId, r.Category, _none(r.ResourceId), _none(r.ResourceName)[:512] if _none(r.ResourceName) else None,
                  _money(r.Cost), _none(r.Note)) for r in res.allocations.itertuples()])
        if not res.unallocated.empty:
            cur.executemany(
                "INSERT INTO cost.VmCostUnallocated (BillingPeriod, Reason, SubscriptionName, ResourceType, ResourceName, Cost) VALUES (?,?,?,?,?,?)",
                [(period, r.Reason, _none(r.SubscriptionName), _none(r.ResourceType), _none(r.ResourceName),
                  _money(r.Cost)) for r in res.unallocated.itertuples()])
    cur.execute("""
        INSERT INTO cost.VmCostPeriodSummary
            (BillingPeriod, Status, TotalBilled, Allocated, Unallocated, Difference, VmCount,
             ClosedOnDate, ComputedAtUtc, SourceRunsJson, InventoryCoverage, InventorySnapshotFrom,
             InventorySnapshotTo, ReservationOrdersWithoutPurchaseJson, StatusMessage)
        VALUES (?,?,?,?,?,?,?,?,SYSUTCDATETIME(),?,?,?,?,?,?)
    """,
        period, status,
        _money(res.total_billed) if res else _money(0),
        _money(res.allocated_total) if res else _money(0),
        _money(res.unallocated_total) if res else _money(0),
        _money(res.difference) if res else _money(0),
        len(res.vms) if res else 0,
        close_date(period),
        json.dumps(closure.source_runs),
        inv.coverage if inv else COVERAGE_LATER,
        inv.snapshot_from if inv else None,
        inv.snapshot_to if inv else None,
        json.dumps(res.orders_without_purchase) if res else "[]",
        message[:2000] if message else None,
    )
    conn.commit()


def compute_period(conn, period: str, today: date) -> str:
    """Calcula e grava um mes. Retorna o Status gravado, ou 'NotClosed'/'NoInventory'."""
    closure = check_closure(conn, period, today)
    if not closure.closed:
        log.warning("Custo por VM %s: mes nao consolidado: %s", period, closure.message)
        return "NotClosed"
    missing = missing_vm_cost_columns(conn, period)
    if missing:
        msg = (f"{missing} blob(s) da CostFact carregados sem ConsumedQuantity/SkuMeter. "
               "Executar a recarga do periodo (PRODUCAO_COLETA.md secao 10.3).")
        write_result(conn, period, STATUS_INCONSISTENT, msg, closure, None, None)
        log.error("Custo por VM %s: %s", period, msg)
        return STATUS_INCONSISTENT
    inv = load_inventory(conn, period)
    if inv is None:
        log.warning("Custo por VM %s: nenhum snapshot de inventario disponivel.", period)
        return "NoInventory"
    costs = load_costs(conn, period)
    res = allocate(costs, inv.vms, inv.relations, inv.backups)
    diff = res.difference
    if abs(diff) > TOLERANCE:
        msg = f"Allocated + Unallocated - TotalBilled = {diff:.6f} (tolerancia {TOLERANCE})."
        write_result(conn, period, STATUS_INCONSISTENT, msg, closure, inv, res)
        log.error("Custo por VM %s: %s", period, msg)
        return STATUS_INCONSISTENT
    write_result(conn, period, STATUS_PUBLISHED, None, closure, inv, res)
    log.info(
        "Custo por VM %s publicado: billed=%.2f allocated=%.2f unallocated=%.2f diff=%.6f vms=%d coverage=%s",
        period, res.total_billed, res.allocated_total, res.unallocated_total, diff, len(res.vms), inv.coverage,
    )
    return STATUS_PUBLISHED


def run_vm_cost_allocation(conn, today: Optional[date] = None, recompute: Optional[List[str]] = None) -> dict:
    """
    Ponto de entrada do coletor. Sem `recompute`, calcula os meses consolidados ainda
    nao calculados ou com carga nova. Com `recompute`, recalcula so os meses pedidos
    (que tambem precisam estar consolidados).
    Retorna a contagem por status.
    """
    today = today or datetime.now(timezone.utc).date()
    if recompute:
        periods = recompute
    else:
        periods = periods_needing_compute(conn, candidate_periods(conn, today))
    counts: dict = {}
    for p in periods:
        st = compute_period(conn, p, today)
        counts[st] = counts.get(st, 0) + 1
    log.info("Custo por VM: meses avaliados=%d %s", len(periods), counts)
    return counts
