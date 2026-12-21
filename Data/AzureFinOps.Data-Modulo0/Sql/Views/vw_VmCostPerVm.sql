-- View: cost.vw_VmCostPerVm
-- Modulo Custo por VM - uma linha por VM e mes, com as 11 categorias da aba
-- Cost_per_VM do relatorio do VMInventory, mais VmTotal e TotalExclAsr.
--
-- Fonte: cost.VmCostPeriodVm (VMs consideradas no calculo do mes, inclusive
-- as sem custo) + cost.VmCostAllocation (resultado da alocacao).
-- O Status do mes vem de cost.VmCostPeriodSummary; a API so le
-- Status = 'Published'.
--
-- TotalExclAsr = VmTotal - ASR replica disks - ASR vault license
-- (mesma formula da planilha).
--
-- Executed via dynamic SQL so CREATE OR ALTER survives EF idempotent scripts.
EXEC(N'
CREATE OR ALTER VIEW cost.vw_VmCostPerVm AS
WITH alloc AS
(
    SELECT
        a.BillingPeriod,
        a.VmResourceId,
        SUM(CASE WHEN a.Category = ''Compute (PAYG)''              THEN a.Cost ELSE 0 END) AS ComputePayg,
        SUM(CASE WHEN a.Category = ''Reservation (amortized)''     THEN a.Cost ELSE 0 END) AS ReservationAmortized,
        SUM(CASE WHEN a.Category = ''OS License''                  THEN a.Cost ELSE 0 END) AS OsLicense,
        SUM(CASE WHEN a.Category = ''Disks''                       THEN a.Cost ELSE 0 END) AS Disks,
        SUM(CASE WHEN a.Category = ''Public IP''                   THEN a.Cost ELSE 0 END) AS PublicIp,
        SUM(CASE WHEN a.Category = ''Network (VM)''                THEN a.Cost ELSE 0 END) AS NetworkVm,
        SUM(CASE WHEN a.Category = ''Backup - protected instance'' THEN a.Cost ELSE 0 END) AS BackupProtectedInstance,
        SUM(CASE WHEN a.Category = ''Backup - storage''            THEN a.Cost ELSE 0 END) AS BackupStorage,
        SUM(CASE WHEN a.Category = ''Backup - restore points''     THEN a.Cost ELSE 0 END) AS BackupRestorePoints,
        SUM(CASE WHEN a.Category = ''ASR - replica disks''         THEN a.Cost ELSE 0 END) AS AsrReplicaDisks,
        SUM(CASE WHEN a.Category = ''ASR - vault license''         THEN a.Cost ELSE 0 END) AS AsrVaultLicense,
        SUM(a.Cost)                                                                         AS VmTotal
    FROM cost.VmCostAllocation a
    GROUP BY a.BillingPeriod, a.VmResourceId
)
SELECT
    v.BillingPeriod,
    s.Status,
    v.VmResourceId,
    v.VmName,
    v.SubscriptionName,
    v.ResourceGroup,
    v.Application,
    v.Env,
    v.Size,
    ISNULL(al.ComputePayg, 0)             AS ComputePayg,
    ISNULL(al.ReservationAmortized, 0)    AS ReservationAmortized,
    ISNULL(al.OsLicense, 0)               AS OsLicense,
    ISNULL(al.Disks, 0)                   AS Disks,
    ISNULL(al.PublicIp, 0)                AS PublicIp,
    ISNULL(al.NetworkVm, 0)               AS NetworkVm,
    ISNULL(al.BackupProtectedInstance, 0) AS BackupProtectedInstance,
    ISNULL(al.BackupStorage, 0)           AS BackupStorage,
    ISNULL(al.BackupRestorePoints, 0)     AS BackupRestorePoints,
    ISNULL(al.AsrReplicaDisks, 0)         AS AsrReplicaDisks,
    ISNULL(al.AsrVaultLicense, 0)         AS AsrVaultLicense,
    ISNULL(al.VmTotal, 0)                 AS VmTotal,
    ISNULL(al.VmTotal, 0) - ISNULL(al.AsrReplicaDisks, 0) - ISNULL(al.AsrVaultLicense, 0) AS TotalExclAsr
FROM cost.VmCostPeriodVm v
INNER JOIN cost.VmCostPeriodSummary s
    ON s.BillingPeriod = v.BillingPeriod
LEFT JOIN alloc al
    ON al.BillingPeriod = v.BillingPeriod
   AND al.VmResourceId = v.VmResourceId;
');
