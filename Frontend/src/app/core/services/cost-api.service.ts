import { HttpClient, HttpParams } from '@angular/common/http';
import { Injectable } from '@angular/core';
import { Observable, catchError } from 'rxjs';
import {
  CostQueryParameters,
  DailySubscriptionCost,
  MonthlyTrendPoint,
  TopResourceCost,
  TopVirtualMachineCost,
} from '../models/cost.models';

@Injectable({ providedIn: 'root' })
export class CostApiService {
  private readonly basePath = '/api/v1/costs';

  constructor(private readonly httpClient: HttpClient) {}

  getMonthlyTrend(query: CostQueryParameters): Observable<MonthlyTrendPoint[]> {
    return this.httpClient.get<MonthlyTrendPoint[]>(`${this.basePath}/monthly-trend`, {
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

  getTopResources(query: CostQueryParameters, take = 15): Observable<TopResourceCost[]> {
    const params = this.createParams(query).set('take', String(take));
    return this.httpClient.get<TopResourceCost[]>(`${this.basePath}/top-resources`, { params });
  }

  getTopVirtualMachines(query: CostQueryParameters, take = 10): Observable<TopVirtualMachineCost[]> {
    const params = this.createParams(query).set('take', String(take));
    return this.httpClient.get<TopVirtualMachineCost[]>(`${this.basePath}/top-vms`, { params });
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

    return params;
  }
}
