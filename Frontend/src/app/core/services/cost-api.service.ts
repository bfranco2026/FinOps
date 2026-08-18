import { HttpClient, HttpParams } from '@angular/common/http';
import { Injectable } from '@angular/core';
import { Observable, catchError, of, tap } from 'rxjs';
import {
  CostQueryParameters,
  DailySubscriptionCost,
  MonthlyTrendPoint,
  SubscriptionForecastCost,
  TopResourceCost,
  TopVirtualMachineCost,
  ResourceCategoryCost,
} from '../models/cost.models';

@Injectable({ providedIn: 'root' })
export class CostApiService {
  private readonly basePath = '/api/v1/costs';
  private readonly forecastCachePrefix = 'azure-forecast-by-subscription';
  private readonly remainingYearForecastCachePrefix = 'azure-forecast-remaining-year-by-subscription';

  constructor(private readonly httpClient: HttpClient) {}

  getMonthlyTrend(query: CostQueryParameters): Observable<MonthlyTrendPoint[]> {
    return this.httpClient.get<MonthlyTrendPoint[]>(`${this.basePath}/monthly-trend`, {
      params: this.createParams(query),
    });
  }

  getByResourceCategory(query: CostQueryParameters): Observable<ResourceCategoryCost[]> {
    return this.httpClient.get<ResourceCategoryCost[]>(`${this.basePath}/by-resource-category`, {
      params: this.createParams(query),
    });
  }

  getMonthlyTrendAdvancedWithFallback(query: CostQueryParameters): Observable<MonthlyTrendPoint[]> {
    const params = this.createParams(query);
    return this.httpClient
      .get<MonthlyTrendPoint[]>(`${this.basePath}/monthly-trend-advanced`, { params })
      .pipe(catchError(() => this.httpClient.get<MonthlyTrendPoint[]>(`${this.basePath}/monthly-trend`, { params })));
  }

  getDailyBySubscription(query: CostQueryParameters): Observable<DailySubscriptionCost[]> {
    return this.httpClient.get<DailySubscriptionCost[]>(`${this.basePath}/daily-by-subscription`, {
      params: this.createParams(query),
    });
  }

  getTopResources(query: CostQueryParameters, take = 15, skip = 0): Observable<TopResourceCost[]> {
    let params = this.createParams(query).set('take', String(take));
    if (skip && Number(skip) > 0) {
      params = params.set('skip', String(skip));
    }
    return this.httpClient.get<TopResourceCost[]>(`${this.basePath}/top-resources`, { params });
  }

  getTopVirtualMachines(query: CostQueryParameters, take = 10): Observable<TopVirtualMachineCost[]> {
    const params = this.createParams(query).set('take', String(take));
    return this.httpClient.get<TopVirtualMachineCost[]>(`${this.basePath}/top-vms`, { params });
  }

  getAzureForecastBySubscription(billingPeriod: string): Observable<SubscriptionForecastCost[]> {
    const params = new HttpParams().set('billingPeriod', billingPeriod);
    return this.httpClient.get<SubscriptionForecastCost[]>(`${this.basePath}/azure-forecast-by-subscription`, { params });
  }

  getAzureForecastBySubscriptionCached(
    billingPeriod: string,
    ttlHours = 12,
  ): Observable<SubscriptionForecastCost[]> {
    const cached = this.readForecastCache(billingPeriod, ttlHours);
    if (cached !== null) {
      return of(cached);
    }

    return this.getAzureForecastBySubscription(billingPeriod).pipe(
      tap((data) => this.writeForecastCache(billingPeriod, data)),
    );
  }

  getAzureForecastRemainingYearBySubscription(year: number): Observable<SubscriptionForecastCost[]> {
    const params = new HttpParams().set('year', String(year));
    return this.httpClient.get<SubscriptionForecastCost[]>(`${this.basePath}/azure-forecast-remaining-year-by-subscription`, { params });
  }

  getAzureForecastRemainingYearBySubscriptionCached(
    year: number,
    ttlHours = 12,
  ): Observable<SubscriptionForecastCost[]> {
    const key = String(year);
    const cached = this.readCache(this.remainingYearForecastCachePrefix, key, ttlHours);
    if (cached !== null) {
      return of(cached);
    }

    return this.getAzureForecastRemainingYearBySubscription(year).pipe(
      tap((data) => this.writeCache(this.remainingYearForecastCachePrefix, key, data)),
    );
  }

  private createParams(query: CostQueryParameters): HttpParams {
    let params = new HttpParams();

    if (query.startDate) {
      params = params.set('startDate', query.startDate);
    }

    if (query.endDate) {
      params = params.set('endDate', query.endDate);
    }

    if (query.subscriptionName) {
      params = params.set('subscriptionName', query.subscriptionName);
    }

    if (query.billingPeriod) {
      params = params.set('billingPeriod', query.billingPeriod);
    }

    if (query.resourceType) {
      params = params.set('resourceType', query.resourceType);
    }

    if ((query as any).categoryCode) {
      params = params.set('categoryCode', (query as any).categoryCode);
    }

    return params;
  }

  private buildForecastCacheKey(billingPeriod: string): string {
    return `${this.forecastCachePrefix}:${billingPeriod}`;
  }

  private readForecastCache(billingPeriod: string, ttlHours: number): SubscriptionForecastCost[] | null {
    return this.readCache(this.forecastCachePrefix, billingPeriod, ttlHours);
  }

  private writeForecastCache(billingPeriod: string, payload: SubscriptionForecastCost[]): void {
    this.writeCache(this.forecastCachePrefix, billingPeriod, payload);
  }

  private buildCacheKey(prefix: string, key: string): string {
    return `${prefix}:${key}`;
  }

  private readCache(prefix: string, key: string, ttlHours: number): SubscriptionForecastCost[] | null {
    try {
      const raw = localStorage.getItem(this.buildCacheKey(prefix, key));
      if (!raw) {
        return null;
      }

      const parsed = JSON.parse(raw) as { cachedAt: string; payload: SubscriptionForecastCost[] };
      if (!parsed?.cachedAt || !Array.isArray(parsed.payload)) {
        localStorage.removeItem(key);
        return null;
      }

      const cachedAtMs = new Date(parsed.cachedAt).getTime();
      if (!Number.isFinite(cachedAtMs)) {
        localStorage.removeItem(key);
        return null;
      }

      const ttlMs = Math.max(1, ttlHours) * 60 * 60 * 1000;
      const ageMs = Date.now() - cachedAtMs;
      if (ageMs > ttlMs) {
        localStorage.removeItem(this.buildCacheKey(prefix, key));
        return null;
      }

      return parsed.payload;
    } catch {
      return null;
    }
  }

  private writeCache(prefix: string, key: string, payload: SubscriptionForecastCost[]): void {
    try {
      const value = JSON.stringify({
        cachedAt: new Date().toISOString(),
        payload,
      });

      localStorage.setItem(this.buildCacheKey(prefix, key), value);
    } catch {
      // Ignore quota or serialization errors and keep API flow unaffected.
    }
  }
}
