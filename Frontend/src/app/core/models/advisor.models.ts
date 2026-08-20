export interface HybridBenefitQueryParameters {
  billingPeriod?: string;
  subscriptionName?: string;
  resourceFamily?: string;
  ahbState?: string;
}

export interface HybridBenefitSummary {
  billingPeriod: string;
  totalResources: number;
  eligibleResources: number;
  hybridBenefitEnabledResources: number;
  coveragePercent: number;
  currentCost: number;
  estimatedCostWithoutAhb: number;
  savings: number;
  annualSavings: number;
  strongCandidateCount: number;
  evaluateCandidateCount: number;
}

export interface HybridBenefitFamilyBreakdown {
  resourceFamily: string;
  resourceCount: number;
  hybridBenefitEnabledCount: number;
  currentCost: number;
  estimatedCostWithoutAhb: number;
  savings: number;
}

export interface HybridBenefitResourceRow {
  resourceId: string;
  resourceName: string | null;
  resourceType: string | null;
  subscriptionName: string | null;
  resourceGroup: string | null;
  location: string | null;
  sku: string | null;
  vCpuCount: number | null;
  memoryGB: number | null;
  licenseType: string | null;
  hybridBenefitEnabled: boolean;
  resourceFamily: string;
  sqlEdition: string | null;
  sqlServiceTier: string | null;
  operatingSystem: string | null;
  currentCost: number;
  estimatedCostWithoutAhb: number;
  savings: number;
  savingsPercent: number;
  annualSavings: number;
  recommendationScore: number;
  recommendationLabel: string;
  lastInventoryDateUtc: string | null;
}

export interface HybridBenefitDashboard {
  summary: HybridBenefitSummary;
  families: HybridBenefitFamilyBreakdown[];
  resources: HybridBenefitResourceRow[];
  topRecommendations: HybridBenefitResourceRow[];
  subscriptions: string[];
}