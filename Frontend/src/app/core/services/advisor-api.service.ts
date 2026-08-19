import { HttpClient, HttpParams } from '@angular/common/http';
import { Injectable } from '@angular/core';
import { Observable } from 'rxjs';
import { HybridBenefitDashboard, HybridBenefitQueryParameters } from '../models/advisor.models';

@Injectable({ providedIn: 'root' })
export class AdvisorApiService {
  private readonly basePath = '/api/v1/advisors';

  constructor(private readonly httpClient: HttpClient) {}

  getHybridBenefitDashboard(query: HybridBenefitQueryParameters): Observable<HybridBenefitDashboard> {
    return this.httpClient.get<HybridBenefitDashboard>(`${this.basePath}/hybrid-benefit`, {
      params: this.createParams(query),
    });
  }

  private createParams(query: HybridBenefitQueryParameters): HttpParams {
    let params = new HttpParams();

    if (query.billingPeriod) {
      params = params.set('billingPeriod', query.billingPeriod);
    }

    if (query.subscriptionName) {
      params = params.set('subscriptionName', query.subscriptionName);
    }

    if (query.resourceFamily) {
      params = params.set('resourceFamily', query.resourceFamily);
    }

    if (query.ahbState) {
      params = params.set('ahbState', query.ahbState);
    }

    return params;
  }
}