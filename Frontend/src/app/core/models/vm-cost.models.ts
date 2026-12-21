/**
 * DTOs for the "Custo por VM" (cost per VM) dashboard.
 * Mirrors the /api/v1/vm-costs contract. Only consolidated (published) billing periods exist here.
 */

export type InventoryCoverage = 'Full' | 'Partial' | 'LaterSnapshot';

export type VmCostBasis = 'Direct' | 'UsageBased' | 'AllocationRule';

export type SortDirection = 'asc' | 'desc';

export interface VmCostPeriod {
  billingPeriod: string;
  closedOnDate: string;
  computedAtUtc: string;
  inventoryCoverage: InventoryCoverage;
  inventorySnapshotFrom: string | null;
  inventorySnapshotTo: string | null;
}

export interface VmCostSourceRun {
  exportName: string;
  runId: string;
  runSubmittedUtc: string;
}

export interface VmCostTotals {
  allocated: number;
  unallocated: number;
  totalAccounted: number;
  totalBilled: number;
  difference: number;
}

export interface VmCostCategory {
  category: string;
  basis: VmCostBasis;
  cost: number;
  /** Share of the allocated total, 0..1. */
  percentOfAllocated: number;
}

export interface VmCostTopVm {
  vmResourceId: string;
  vmName: string;
  subscriptionName: string;
  vmTotal: number;
}

export interface VmCostUnallocatedReason {
  reason: string;
  cost: number;
}

export interface VmCostTrendCategory {
  category: string;
  cost: number;
}

export interface VmCostTrendPoint {
  billingPeriod: string;
  total: number;
  categories: VmCostTrendCategory[];
}

export interface VmCostSummary extends VmCostPeriod {
  sourceRuns: VmCostSourceRun[];
  vmCount: number;
  totals: VmCostTotals;
  categories: VmCostCategory[];
  topVms: VmCostTopVm[];
  unallocatedByReason: VmCostUnallocatedReason[];
  reservationOrdersWithoutPurchase: string[];
  trend: VmCostTrendPoint[];
}

/** Numeric cost columns of a Cost_per_VM row, in display order. */
export interface VmCostAmounts {
  computePayg: number;
  reservationAmortized: number;
  osLicense: number;
  disks: number;
  publicIp: number;
  networkVm: number;
  backupProtectedInstance: number;
  backupStorage: number;
  backupRestorePoints: number;
  asrReplicaDisks: number;
  asrVaultLicense: number;
  vmTotal: number;
  totalExclAsr: number;
}

export type VmCostAmountKey = keyof VmCostAmounts;

export interface VmCostRow extends VmCostAmounts {
  vmResourceId: string;
  vmName: string;
  subscriptionName: string | null;
  resourceGroup: string | null;
  application: string | null;
  env: string | null;
  size: string | null;
}

export type VmCostSortKey = Exclude<keyof VmCostRow, 'vmResourceId'>;

export interface VmCostFilterOptions {
  subscriptions: string[];
  applications: string[];
  envs: string[];
}

export interface VmCostPage {
  billingPeriod: string;
  totalCount: number;
  items: VmCostRow[];
  totals: VmCostAmounts;
  filterOptions: VmCostFilterOptions;
}

export interface VmCostPerVmQuery {
  billingPeriod: string;
  subscriptionName?: string;
  application?: string;
  env?: string;
  search?: string;
  sortBy?: VmCostSortKey;
  sortDir?: SortDirection;
  skip?: number;
  take?: number;
}

export interface VmCostHistoryPoint {
  billingPeriod: string;
  vmTotal: number;
  totalExclAsr: number;
}

export interface CsvDownload {
  blob: Blob;
  fileName: string;
}
