"""Testes unitarios de vm_cost_allocation (dados sinteticos, sem banco)."""
from datetime import date, datetime, timezone

import pandas as pd
import pytest

import vm_cost_allocation as vca

SUB = "/subscriptions/s1/resourcegroups/rg/providers"
VM1 = f"{SUB}/microsoft.compute/virtualmachines/vm1"
VM2 = f"{SUB}/microsoft.compute/virtualmachines/vm2"
DISK1 = f"{SUB}/microsoft.compute/disks/vm1_osdisk"
VAULT = f"{SUB}/microsoft.recoveryservices/vaults/vault1"


def cost(rid, billed, effective=None, *, cat="Usage", meter="", mcat="Virtual Machines", sub="Production",
         name=None, cdid="", cdname="", qty=0.0):
    return {
        "ChargePeriodStart": "2026-11-01", "SubscriptionName": sub, "ResourceId": rid,
        "ResourceName": name if name is not None else rid.rsplit("/", 1)[-1], "ChargeCategory": cat,
        "BilledCost": billed, "EffectiveCost": billed if effective is None else effective,
        "ConsumedQuantity": qty, "PricingQuantity": qty, "CommitmentDiscountId": cdid,
        "CommitmentDiscountName": cdname, "SkuMeter": meter, "SkuMeterCategory": mcat,
    }


def vms(*rows):
    return pd.DataFrame([{"VmResourceId": r, "VmName": n, "SubscriptionName": "Production", "ResourceGroup": "rg",
                          "Application": "App", "Env": "PROD", "Size": "Standard_B2ms"} for r, n in rows])


REL_EMPTY = pd.DataFrame(columns=["VmResourceId", "ResourceId", "Relation", "ResourceName", "DiskSizeGB"])
BK_EMPTY = pd.DataFrame(columns=["VaultName", "ProtectedItemName", "SourceResourceId"])


def run(costs, vm_df, rel=REL_EMPTY, bk=BK_EMPTY):
    res = vca.allocate(pd.DataFrame(costs), vm_df, rel, bk)
    assert abs(res.difference) <= vca.TOLERANCE, res.difference
    return res


def cat_total(res, vm, cat):
    a = res.allocations
    return a[(a.VmResourceId == vm) & (a.Category == cat)].Cost.sum()


def test_compute_license_network_and_disk():
    rel = pd.DataFrame([{"VmResourceId": VM1, "ResourceId": DISK1, "Relation": "OS_DISK",
                         "ResourceName": "vm1_osdisk", "DiskSizeGB": 128}])
    res = run([
        cost(VM1, 10.0), cost(VM1, 2.0, mcat="Virtual Machines Licenses"),
        cost(VM1, 1.0, mcat="Bandwidth"), cost(DISK1, 3.0, mcat="Storage"),
        cost(f"{SUB}/microsoft.storage/storageaccounts/sa", 5.0, mcat="Storage"),
    ], vms((VM1, "vm1")), rel)
    assert cat_total(res, VM1, "Compute (PAYG)") == 10.0
    assert cat_total(res, VM1, "OS License") == 2.0
    assert cat_total(res, VM1, "Network (VM)") == 1.0
    assert cat_total(res, VM1, "Disks") == 3.0
    assert res.unallocated.Cost.sum() == 5.0
    assert res.unallocated.Reason.tolist() == ["Shared / non-VM service"]


def test_vm_row_with_empty_meter_category_is_not_lost():
    res = run([cost(VM1, 4.0, mcat=None)], vms((VM1, "vm1")))
    assert cat_total(res, VM1, "Compute (PAYG)") == 4.0


def test_reservation_split_by_hours_and_vm_not_in_inventory():
    order = "/providers/microsoft.capacity/reservationorders/o1"
    other = f"{SUB}/microsoft.compute/virtualmachines/gone"
    res = run([
        cost(order, 100.0, 0.0, cat="Purchase", cdid=order, cdname="RI1", mcat=""),
        cost(VM1, 0.0, cdid=f"{order}/reservations/r1", qty=30.0),
        cost(other, 0.0, cdid=f"{order}/reservations/r1", qty=10.0),
    ], vms((VM1, "vm1")))
    assert cat_total(res, VM1, "Reservation (amortized)") == pytest.approx(75.0)
    u = res.unallocated
    assert u[u.Reason == "Reservation share of VM not in inventory"].Cost.sum() == pytest.approx(25.0)


def test_reservation_without_usage_goes_to_unallocated():
    order = "/providers/microsoft.capacity/reservationorders/o2"
    res = run([cost(order, 50.0, 0.0, cat="Purchase", cdid=order, cdname="RI2", mcat="")], vms((VM1, "vm1")))
    assert res.unallocated[res.unallocated.Reason == "Reservation with no usage in month"].Cost.sum() == 50.0


def test_order_with_usage_but_no_purchase_is_reported():
    order = "/providers/microsoft.capacity/reservationorders/o3"
    res = run([cost(VM1, 0.0, cdid=f"{order}/reservations/r", qty=24.0)], vms((VM1, "vm1")))
    assert res.orders_without_purchase == ["o3"]
    assert cat_total(res, VM1, "Reservation (amortized)") == 0


def test_non_reservation_purchase_is_not_lost():
    mp = f"{SUB}/microsoft.saas/resources/x"
    res = run([cost(mp, 30.0, 0.0, cat="Purchase", mcat="")], vms((VM1, "vm1")))
    assert res.unallocated[res.unallocated.Reason == vca.REASON_NON_RESERVATION_PURCHASE].Cost.sum() == 30.0


def test_backup_protected_equal_and_storage_by_disk_gb():
    disk2 = f"{SUB}/microsoft.compute/disks/vm2_osdisk"
    rel = pd.DataFrame([
        {"VmResourceId": VM1, "ResourceId": DISK1, "Relation": "OS_DISK", "ResourceName": "vm1_osdisk", "DiskSizeGB": 100},
        {"VmResourceId": VM2, "ResourceId": disk2, "Relation": "OS_DISK", "ResourceName": "vm2_osdisk", "DiskSizeGB": 300},
    ])
    bk = pd.DataFrame([
        {"VaultName": "vault1", "ProtectedItemName": "vm1", "SourceResourceId": VM1},
        {"VaultName": "vault1", "ProtectedItemName": "vm2", "SourceResourceId": VM2},
        {"VaultName": "vault1", "ProtectedItemName": "vm2", "SourceResourceId": VM2},  # duplicado conta uma vez
    ])
    res = run([
        cost(VAULT, 20.0, meter="Azure VM Protected Instances", mcat="Backup"),
        cost(VAULT, 40.0, meter="LRS Data Stored", mcat="Backup"),
    ], vms((VM1, "vm1"), (VM2, "vm2")), rel, bk)
    assert cat_total(res, VM1, "Backup - protected instance") == pytest.approx(10.0)
    assert cat_total(res, VM2, "Backup - protected instance") == pytest.approx(10.0)
    assert cat_total(res, VM1, "Backup - storage") == pytest.approx(10.0)
    assert cat_total(res, VM2, "Backup - storage") == pytest.approx(30.0)


def test_vault_without_mapped_vm_goes_to_unallocated():
    res = run([cost(VAULT, 7.0, meter="LRS Data Stored", mcat="Backup")], vms((VM1, "vm1")))
    assert res.unallocated.Reason.tolist() == ["Vault with no mapped VMs"]


def test_asr_license_without_replicated_vm_is_not_lost():
    dr_vault = "/subscriptions/dr/resourcegroups/rg/providers/microsoft.recoveryservices/vaults/asr"
    res = run([cost(dr_vault, 25.0, meter="VM Replicated to Azure", mcat="Azure Site Recovery",
                    sub="Disaster Recovery")], vms((VM1, "vm1")))
    assert res.unallocated.Reason.tolist() == [vca.REASON_ASR_LICENSE_NO_VM]
    assert res.unallocated.Cost.sum() == 25.0


def test_asr_replica_disk_and_license_split():
    rel = pd.DataFrame([{"VmResourceId": VM1, "ResourceId": DISK1, "Relation": "OS_DISK",
                         "ResourceName": "vm1_osdisk", "DiskSizeGB": 128}])
    replica = "/subscriptions/dr/resourcegroups/rg/providers/microsoft.compute/disks/vm1_osdisk-ASRReplica"
    dr_vault = "/subscriptions/dr/resourcegroups/rg/providers/microsoft.recoveryservices/vaults/asr"
    res = run([
        cost(replica, 6.0, sub="Disaster Recovery", mcat="Storage", name="vm1_osdisk-ASRReplica"),
        cost(dr_vault, 25.0, meter="VM Replicated to Azure", mcat="Azure Site Recovery", sub="Disaster Recovery"),
    ], vms((VM1, "vm1")), rel)
    assert cat_total(res, VM1, "ASR - replica disks") == 6.0
    assert cat_total(res, VM1, "ASR - vault license") == 25.0


def test_restore_points_by_name_and_ambiguous_name():
    rp = f"{SUB}/microsoft.compute/restorepointcollections/azurebackup_vm1_123"
    rp_dup = f"{SUB}/microsoft.compute/restorepointcollections/azurebackup_dup_456"
    other_dup = "/subscriptions/s2/resourcegroups/rg/providers/microsoft.compute/virtualmachines/dup"
    res = run([cost(rp, 2.0, mcat="Storage"), cost(rp_dup, 3.0, mcat="Storage")],
              vms((VM1, "vm1"), (VM2, "dup"), (other_dup, "dup")))
    assert cat_total(res, VM1, "Backup - restore points") == 2.0
    assert res.unallocated[res.unallocated.Reason == vca.REASON_AMBIGUOUS_VM_NAME].Cost.sum() == 3.0


def test_per_vm_includes_vms_without_cost_and_totals():
    res = run([cost(VM1, 10.0)], vms((VM1, "vm1"), (VM2, "vm2")))
    pv = res.per_vm().set_index("VmName")
    assert pv.loc["vm2", "VM Total"] == 0
    assert pv.loc["vm1", "VM Total"] == 10.0
    assert pv["VM Total"].sum() == pytest.approx(res.allocated_total)


# ----------------------------------------------------------------------------- fechamento
def runs_df(rows):
    return pd.DataFrame(rows, columns=["ExportName", "ManifestRunId", "RunEndDate", "RunSubmittedUtc", "AllPartsDone"])


def good_runs():
    return runs_df([
        ["a", "r1", date(2026, 11, 30), datetime(2026, 12, 3, 11, tzinfo=timezone.utc), True],
        ["b", "r2", date(2026, 11, 30), datetime(2026, 12, 4, 1, tzinfo=timezone.utc), True],
    ])


FACT_OK = pd.DataFrame({"ExportName": ["a", "b"], "ManifestRunId": ["r1", "r2"]})


def test_close_date():
    assert vca.close_date("202611", 6) == date(2026, 12, 6)
    assert vca.close_date("202612", 6) == date(2027, 1, 6)


def test_closure_waits_for_close_day():
    c = vca.evaluate_closure("202611", good_runs(), FACT_OK, date(2026, 12, 5), ["a", "b"], 6)
    assert not c.closed


def test_closure_ok():
    c = vca.evaluate_closure("202611", good_runs(), FACT_OK, date(2026, 12, 6), ["a", "b"], 6)
    assert c.closed, c.message
    assert [r["runId"] for r in c.source_runs] == ["r1", "r2"]


def test_closure_missing_export():
    c = vca.evaluate_closure("202611", good_runs(), FACT_OK, date(2026, 12, 10), ["a", "b", "c"], 6)
    assert not c.closed and "c: nenhum run" in c.message


def test_closure_latest_run_not_covering_month_end():
    r = good_runs()
    r.loc[len(r)] = ["a", "r3", date(2026, 11, 29), datetime(2026, 12, 5, tzinfo=timezone.utc), True]
    c = vca.evaluate_closure("202611", r, FACT_OK, date(2026, 12, 10), ["a", "b"], 6)
    assert not c.closed


def test_closure_run_generated_before_month_end():
    r = runs_df([
        ["a", "r1", date(2026, 11, 30), datetime(2026, 11, 30, 23, tzinfo=timezone.utc), True],
        ["b", "r2", date(2026, 11, 30), datetime(2026, 12, 4, tzinfo=timezone.utc), True],
    ])
    c = vca.evaluate_closure("202611", r, FACT_OK, date(2026, 12, 10), ["a", "b"], 6)
    assert not c.closed and "antes do fim do mes" in c.message


def test_closure_latest_run_failed():
    r = good_runs()
    r.loc[len(r)] = ["b", "r9", date(2026, 11, 30), datetime(2026, 12, 5, tzinfo=timezone.utc), False]
    c = vca.evaluate_closure("202611", r, FACT_OK, date(2026, 12, 10), ["a", "b"], 6)
    assert not c.closed and "nao concluidas" in c.message


def test_closure_fact_with_unknown_or_old_runs():
    fact = pd.DataFrame({"ExportName": ["a", "b", None], "ManifestRunId": ["r1", "r2", None]})
    assert not vca.evaluate_closure("202611", good_runs(), fact, date(2026, 12, 10), ["a", "b"], 6).closed
    fact = pd.DataFrame({"ExportName": ["a", "b", "b"], "ManifestRunId": ["r1", "r2", "old"]})
    assert not vca.evaluate_closure("202611", good_runs(), fact, date(2026, 12, 10), ["a", "b"], 6).closed


# ----------------------------------------------------------------------------- inventario
def snap(dates, vm=VM1, disk_size=128):
    v = pd.DataFrame([{"SnapshotDate": d, "VmResourceId": vm.upper(), "VmName": "vm1", "SubscriptionName": "Production",
                       "ResourceGroup": "rg", "TagApplication": "App", "TagEnv": "PROD", "Size": "B2"} for d in dates])
    r = pd.DataFrame([{"SnapshotDate": d, "VmResourceId": vm, "ResourceId": DISK1, "Relation": "OS_DISK",
                       "ResourceName": "vm1_osdisk", "DiskSizeGB": disk_size} for d in dates])
    b = pd.DataFrame([{"SnapshotDate": d, "VaultName": "vault1", "ProtectedItemName": "vm1", "SourceResourceId": vm}
                      for d in dates])
    return v, r, b


def test_inventory_full_month():
    days = pd.date_range("2026-11-01", "2026-11-30").date
    inv = vca.build_period_inventory("202611", *snap(days))
    assert inv.coverage == vca.COVERAGE_FULL
    assert len(inv.vms) == 1 and inv.vms.VmResourceId.iloc[0] == VM1
    assert len(inv.relations) == 1 and len(inv.backups) == 1


def test_inventory_partial_month_uses_union():
    v1, r1, b1 = snap([date(2026, 11, 3)])
    v2, r2, b2 = snap([date(2026, 11, 20)], vm=VM2)
    inv = vca.build_period_inventory("202611", pd.concat([v1, v2]), pd.concat([r1, r2]), pd.concat([b1, b2]))
    assert inv.coverage == vca.COVERAGE_PARTIAL
    assert set(inv.vms.VmResourceId) == {VM1, VM2}
    assert (inv.snapshot_from, inv.snapshot_to) == (date(2026, 11, 3), date(2026, 11, 20))


def test_inventory_later_snapshot_for_months_before_go_live():
    inv = vca.build_period_inventory("202608", *snap([date(2026, 12, 18), date(2026, 12, 19)]))
    assert inv.coverage == vca.COVERAGE_LATER
    assert inv.snapshot_from == inv.snapshot_to == date(2026, 12, 18)


def test_inventory_none_when_no_snapshot_after_month():
    assert vca.build_period_inventory("202612", *snap([date(2026, 11, 18)])) is None


@pytest.mark.parametrize("value, expected", [
    (0.1 + 0.2, "0.3000000000"),
    (1.2345678901234567e-05, "0.0000123457"),
    (123456.78901234567, "123456.7890123457"),
    (0, "0E-10"),
])
def test_money_fits_decimal_38_10(value, expected):
    """Valores gravados em colunas decimal(38,10) nunca passam de 10 casas (senao o pyodbc recusa)."""
    from decimal import Decimal
    d = vca._money(value)
    assert d == Decimal(expected)
    assert -d.as_tuple().exponent <= 10
