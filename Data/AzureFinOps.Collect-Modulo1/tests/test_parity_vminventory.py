"""
Paridade com o VMInventory (build_vm_cost_report.py) usando os dados reais locais.

Roda o script original sobre os exports FOCUS e o inventario do VMInventory,
roda vm_cost_allocation.allocate() sobre os MESMOS dados e compara:
  - total faturado, alocado e nao alocado;
  - cada VM x categoria (tolerancia US$ 0,01);
  - nao alocado por motivo.

Os dados nao ficam no repositorio. O teste e ignorado quando a pasta nao existe.
Variaveis: VMINVENTORY_ROOT (padrao: <repo>/../VMInventory) e VM_PARITY_MONTH (padrao 2026-11).
"""
import glob
import json
import os
import subprocess
import sys

import pandas as pd
import pytest

import vm_cost_allocation as vca

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.environ.get("VMINVENTORY_ROOT", os.path.abspath(os.path.join(HERE, "..", "..", "..", "..", "VMInventory")))
MONTH = os.environ.get("VM_PARITY_MONTH", "2026-11")
EXPORTS = os.path.join(ROOT, "exports Focus")
INV_DIR = os.environ.get("VM_PARITY_INVENTORY_DIR", os.path.join(ROOT, "VMInventory", MONTH))
SCRIPT = os.path.join(ROOT, "build_vm_cost_report.py")

pytestmark = pytest.mark.skipif(
    not (os.path.isdir(EXPORTS) and os.path.isfile(os.path.join(INV_DIR, "VMResources.csv")) and os.path.isfile(SCRIPT)),
    reason=f"Dados do VMInventory nao encontrados em {ROOT}",
)


def load_month_exports(root: str, month: str) -> pd.DataFrame:
    """Mesma selecao do script: ultimo run por export, so os blobs do manifest, linhas do mes."""
    first = f"{month}-01"
    runs = {}
    for mf in glob.glob(os.path.join(root, "**", "manifest.json"), recursive=True):
        m = json.load(open(mf, encoding="utf-8-sig"))
        if str(m["runInfo"].get("startDate", ""))[:10] != first:
            continue
        name = m["exportConfig"].get("exportName") or mf
        sub = str(m["runInfo"].get("submittedTime", ""))
        if name not in runs or sub > runs[name][0]:
            runs[name] = (sub, mf, m)
    files = [os.path.join(os.path.dirname(mf), os.path.basename(b["blobName"]))
             for _, mf, m in runs.values() for b in m["blobs"]]
    a = pd.concat([pd.read_csv(f, low_memory=False) for f in files], ignore_index=True)
    a = a[a.ChargePeriodStart.astype(str).str[:7] == month]
    return a.rename(columns={"SubAccountName": "SubscriptionName", "x_SkuMeterCategory": "SkuMeterCategory"})[vca.COST_COLUMNS]


def load_inventory(inv_dir: str):
    inv = pd.read_csv(os.path.join(inv_dir, "VMResources.csv"), sep=None, engine="python", encoding="utf-8-sig")
    vmrows = inv[inv.Relation == "VM_COMPUTE"]
    vms = pd.DataFrame({
        "VmResourceId": vmrows.VMResourceIdNormalized,
        "VmName": vmrows.VMName,
        "SubscriptionName": vmrows.VMSubscriptionName,
        "ResourceGroup": vmrows.VMResourceGroup,
        "Application": vmrows.VMApplication,
        "Env": vmrows.VMEnv,
        "Size": vmrows.Details.str.extract(r"Size=([^;]+)")[0],
    })
    rr = inv[inv.Relation.isin(["OS_DISK", "DATA_DISK", "PUBLIC_IP"])]
    rel = pd.DataFrame({
        "VmResourceId": rr.VMResourceIdNormalized,
        "ResourceId": rr.ResourceIdNormalized,
        "Relation": rr.Relation,
        "ResourceName": rr.ResourceName,
        "DiskSizeGB": rr.Details.str.extract(r"SizeGB=(\d+)")[0],
    })
    vm = pd.read_csv(os.path.join(inv_dir, "VaultMap.csv"), sep=None, engine="python", encoding="utf-8-sig")
    bk = pd.DataFrame({
        "VaultName": vm["Vault"],
        "ProtectedItemName": vm["Protected item"],
        "SourceResourceId": vm["SourceResourceId"] if "SourceResourceId" in vm.columns else None,
    })
    return vms, rel, bk


@pytest.fixture(scope="module")
def reference(tmp_path_factory):
    out = tmp_path_factory.mktemp("parity") / f"Cost_per_VM_{MONTH}.xlsx"
    subprocess.run(
        [sys.executable, SCRIPT, "--month", MONTH, "--exports", EXPORTS,
         "--inventory", os.path.join(INV_DIR, "VMResources.csv"),
         "--vaults", os.path.join(INV_DIR, "VaultMap.csv"), "--out", str(out)],
        check=True, capture_output=True, text=True,
    )
    per_vm = pd.read_excel(out, sheet_name="Cost_per_VM")
    per_vm = per_vm[per_vm.VM.notna() & (per_vm.VM != "Total")]
    unalloc = pd.read_excel(out, sheet_name="Unallocated")
    unalloc = unalloc[unalloc.Reason.notna()]
    return per_vm, unalloc


@pytest.fixture(scope="module")
def ours():
    costs = load_month_exports(EXPORTS, MONTH)
    vms, rel, bk = load_inventory(INV_DIR)
    return vca.allocate(costs, vms, rel, bk)


def test_reconciles_to_billed(ours):
    assert abs(ours.difference) <= vca.TOLERANCE, ours.difference


def test_per_vm_and_category_match(reference, ours):
    ref, _ = reference
    mine = ours.per_vm()
    mine["key"] = mine.VmName.str.lower()
    ref = ref.assign(key=ref.VM.str.lower())
    assert set(mine.key) == set(ref.key)
    m = ref.set_index("key")[vca.CATS].astype(float).join(mine.set_index("key")[vca.CATS].add_suffix("_ours"))
    diffs = []
    for c in vca.CATS:
        d = (m[c] - m[f"{c}_ours"]).abs()
        for k in d[d > 0.01].index:
            diffs.append((k, c, m.at[k, c], m.at[k, f"{c}_ours"]))
    assert not diffs, diffs[:20]


def test_totals_match(reference, ours):
    ref, unalloc = reference
    ref_alloc = ref[vca.CATS].astype(float).sum().sum()
    assert abs(ref_alloc - ours.allocated_total) <= 0.05
    ref_un = unalloc.USD.astype(float).sum()
    assert abs(ref_un - ours.unallocated_total) <= 0.05


def test_unallocated_by_reason_match(reference, ours):
    _, unalloc = reference
    ref = unalloc.groupby("Reason").USD.sum()
    mine = ours.unallocated.groupby("Reason").Cost.sum()
    joined = pd.concat([ref.rename("ref"), mine.rename("ours")], axis=1).fillna(0)
    bad = joined[(joined.ref - joined.ours).abs() > 0.05]
    assert bad.empty, bad
