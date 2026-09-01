export interface CommitmentQueryParameters {
  billingPeriod?: string;
  subscriptionName?: string;
  benefitKind?: string;
}

export interface CommitmentSummary {
  billingPeriod: string;
  totalCommitments: number;
  reservationCount: number;
  savingsPlanCount: number;
  resourcesCovered: number;
  coveragePercent: number;
  committedCost: number;
  onDemandCost: number;
  unusedCost: number;
  savingsVsList: number;
  averageUtilizationPercent: number;
  underutilizedCount: number;
  expiringCount: number;
  billingCurrency: string | null;
}

export interface CommitmentListItem {
  commitmentArmId: string;
  commitmentId: string | null;
  commitmentName: string | null;
  benefitKind: string;
  status: string | null;
  reservedSku: string | null;
  reservedResourceType: string | null;
  regionName: string | null;
  quantity: number | null;
  term: string | null;
  billingPlan: string | null;
  appliedScopeType: string | null;
  instanceFlexibility: string | null;
  renew: boolean;
  expiryDateUtc: string | null;
  daysToExpiry: number | null;
  utilization1DPercent: number | null;
  utilization7DPercent: number | null;
  utilization30DPercent: number | null;
  effectiveUtilizationPercent: number;
  displayUtilizationPercent: number;
  reservedHoursUsed: number;
  reservedHoursAvailable: number;
  usedCost: number;
  unusedCost: number;
  savingsVsList: number;
  resourcesCovered: number;
  billingCurrency: string | null;
}

export interface CommitmentCoverageRow {
  resourceId: string;
  resourceName: string | null;
  resourceType: string | null;
  subscriptionName: string | null;
  resourceGroup: string | null;
  regionName: string | null;
  resourceSku: string | null;
  reservedSku: string | null;
  vCpuCount: number | null;
  memoryGB: number | null;
  coverageType: string;
  effectiveCost: number;
  savingsVsList: number;
  commitmentQuantity: number;
  billedDays: number;
  billingCurrency: string | null;
}

export interface CommitmentCoveragePage {
  commitmentArmId: string;
  commitmentName: string | null;
  billingPeriod: string;
  totalCount: number;
  items: CommitmentCoverageRow[];
}

export interface UncoveredResource {
  resourceId: string;
  resourceName: string | null;
  subscriptionName: string | null;
  resourceGroup: string | null;
  sku: string | null;
  location: string | null;
  vCpuCount: number | null;
  memoryGB: number | null;
  operatingSystem: string | null;
  onDemandCost: number;
  listCost: number;
  billedDays: number;
  billingCurrency: string | null;
}

export interface UncoveredResourcePage {
  billingPeriod: string;
  totalCount: number;
  totalOnDemandCost: number;
  items: UncoveredResource[];
}

export interface CommitmentResourceMapRow {
  commitmentArmId: string;
  commitmentName: string | null;
  benefitKind: string;
  reservedSku: string | null;
  resourceId: string;
  resourceName: string | null;
  resourceGroup: string | null;
  subscriptionName: string | null;
  resourceSku: string | null;
  vCpuCount: number | null;
  coverageType: string;
  reservedHoursUsed: number;
  reservedSharePercent: number;
  resourceSharePercent: number;
}

export interface CoveredResource {
  resourceId: string;
  resourceName: string | null;
  resourceGroup: string | null;
  subscriptionName: string | null;
  resourceSku: string | null;
  vCpuCount: number | null;
  coveredHours: number;
  coveragePercent: number;
  reservationCount: number;
}

export interface CommitmentDashboard {
  summary: CommitmentSummary;
  commitments: CommitmentListItem[];
  resourceMap: CommitmentResourceMapRow[];
  coveredResources: CoveredResource[];
  underutilized: CommitmentListItem[];
  expiring: CommitmentListItem[];
  uncoveredResources: UncoveredResource[];
  subscriptions: string[];
}
