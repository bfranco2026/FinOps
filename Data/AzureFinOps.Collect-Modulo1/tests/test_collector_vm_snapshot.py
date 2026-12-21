"""Testes das funcoes do coletor usadas pelo modulo Custo por VM (sem Azure e sem banco)."""
from datetime import date, datetime

import pytest

pytest.importorskip("pyodbc")
pytest.importorskip("azure.identity")
import collect_azure_costs as c  # noqa: E402

SUBS = {"sub-prod": "Production", "sub-dr": "Disaster Recovery"}
VM_ID = "/subscriptions/sub-prod/resourceGroups/RG/providers/Microsoft.Compute/virtualMachines/AZR-APP01"
OS_DISK = "/subscriptions/sub-prod/resourceGroups/RG/providers/Microsoft.Compute/disks/AZR-APP01_OsDisk"
DATA_DISK = "/subscriptions/sub-prod/resourceGroups/RG/providers/Microsoft.Compute/disks/AZR-APP01_Data1"
NIC = "/subscriptions/sub-prod/resourceGroups/RG/providers/Microsoft.Network/networkInterfaces/app01-nic"
PIP = "/subscriptions/sub-prod/resourceGroups/RG/providers/Microsoft.Network/publicIPAddresses/app01-pip"


def raw():
    return {
        "vms": [
            {"id": VM_ID, "name": "AZR-APP01", "subscriptionId": "sub-prod", "resourceGroup": "RG", "location": "eastus",
             "tags": {"application": "ERP", "ENV": "PROD"}, "size": "Standard_D4s_v5",
             "osDiskId": OS_DISK, "osDiskName": "AZR-APP01_OsDisk",
             "dataDisks": [{"name": "AZR-APP01_Data1", "managedDisk": {"id": DATA_DISK}}],
             "nics": [{"id": NIC}]},
            {"id": "/subscriptions/sub-dr/resourceGroups/RG/providers/Microsoft.Compute/virtualMachines/TEST",
             "name": "TEST", "subscriptionId": "sub-dr", "tags": None, "nics": []},
        ],
        "disks": [{"id": OS_DISK, "name": "AZR-APP01_OsDisk", "diskSizeGB": 128},
                  {"id": DATA_DISK, "name": "AZR-APP01_Data1", "diskSizeGB": 512}],
        "nics": [{"id": NIC, "ipConfigurations": [{"properties": {"publicIPAddress": {"id": PIP}}}]}],
        "backup": [
            {"id": "/subscriptions/sub-prod/resourceGroups/RG/providers/Microsoft.RecoveryServices/vaults/VAULT-1/"
                   "backupFabrics/Azure/protectionContainers/c/protectedItems/VM;x;AZR-APP01",
             "subscriptionId": "sub-prod", "friendlyName": "AZR-APP01", "sourceResourceId": VM_ID,
             "protectionState": "ProtectionStopped"},
            {"id": "/subscriptions/sub-prod/resourceGroups/RG/providers/Microsoft.RecoveryServices/vaults/VAULT-1/"
                   "backupFabrics/Azure/protectionContainers/c/protectedItems/VM;x;OLD",
             "subscriptionId": "sub-prod", "friendlyName": "OLD", "sourceResourceId": "", "protectionState": "Protected"},
        ],
    }


def test_build_vm_snapshot():
    vms, rels, bks = c.build_vm_snapshot(raw(), SUBS, ["Production"])
    assert [v["VmName"] for v in vms] == ["AZR-APP01"]          # DR fora das subscriptions de VM
    v = vms[0]
    assert v["VmResourceId"] == VM_ID.lower()
    assert (v["TagApplication"], v["TagEnv"]) == ("ERP", "PROD")  # tag sem diferenciar maiusculas
    by_rel = {(r["Relation"], r["ResourceId"]): r for r in rels}
    assert by_rel[("OS_DISK", OS_DISK.lower())]["DiskSizeGB"] == 128
    assert by_rel[("DATA_DISK", DATA_DISK.lower())]["DiskSizeGB"] == 512
    assert by_rel[("PUBLIC_IP", PIP.lower())]["ResourceName"] == "app01-pip"
    # Backup: todos os estados; nome = ultimo segmento do SourceResourceId, senao friendlyName
    assert [(b["VaultName"], b["ProtectedItemName"], b["ProtectionState"]) for b in bks] == [
        ("VAULT-1", "AZR-APP01", "ProtectionStopped"), ("VAULT-1", "OLD", "Protected")]
    assert bks[0]["SourceResourceId"] == VM_ID.lower()
    assert bks[1]["SourceResourceId"] is None


def test_extract_run_metadata():
    meta = c.extract_run_metadata({
        "exportConfig": {"exportName": "production-focus-cost"},
        "runInfo": {"startDate": "2026-11-01T00:00:00", "endDate": "2026-11-30T00:00:00",
                    "submittedTime": "2026-12-04T03:09:02.8773828Z"},
    })
    assert meta["export_name"] == "production-focus-cost"
    assert meta["run_start"] == date(2026, 11, 1)
    assert meta["run_end"] == date(2026, 11, 30)
    assert meta["run_submitted"] == datetime(2026, 12, 4, 3, 9, 2, 877382)


def test_focus_columns_include_meter_fields():
    assert "SkuMeter" in c.FOCUS_COLUMNS and "x_SkuMeterCategory" in c.FOCUS_COLUMNS
    assert "ConsumedQuantity" in c.FOCUS_COLUMNS


def test_parse_args_recompute():
    assert c.parse_args(["--recompute", "202611", "--recompute", "202610"]).recompute == ["202611", "202610"]
    assert c.parse_args([]).recompute is None
    with pytest.raises(SystemExit):
        c.parse_args(["--recompute", "2026-11"])
