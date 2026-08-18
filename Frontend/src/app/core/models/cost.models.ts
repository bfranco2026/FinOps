export interface CostQueryParameters {
  startDate?: string;
  endDate?: string;
  subscriptionName?: string;
  billingPeriod?: string;
  resourceType?: string;
  categoryCode?: string;
}

export interface ResourceCategoryCost {
  categoryCode: string;
  categoryLabel: string;
  billingCurrency?: string | null;
  totalBilledCost: number;
  totalEffectiveCost: number;
  resourceCount: number;
  percentOfTotal: number;
}

export interface MonthlyTrendPoint {
  monthStart: string;
  billedCost: number;
  effectiveCost: number;
  averageBilledCost: number;
  isForecast: boolean;
}

export interface DailySubscriptionCost {
  usageDate: string;
  subscriptionId: string | null;
  subscriptionName: string | null;
  billingCurrency: string | null;
  billedCost: number;
  effectiveCost: number;
}

export interface TopResourceCost {
  resourceId: string | null;
  resourceName: string | null;
  resourceType: string | null;
  subscriptionName: string | null;
  billingCurrency: string | null;
  billedCost: number;
}

export interface TopVirtualMachineCost {
  resourceId: string | null;
  resourceName: string | null;
  resourceGroup: string | null;
  subscriptionName: string | null;
  billingCurrency: string | null;
  billedCost: number;
}

export interface SubscriptionForecastCost {
  billingPeriod: string;
  subscriptionName: string;
  forecastCost: number;
  currency: string | null;
}
