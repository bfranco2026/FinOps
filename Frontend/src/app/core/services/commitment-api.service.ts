import { HttpClient, HttpParams } from '@angular/common/http';
import { Injectable } from '@angular/core';
import { Observable } from 'rxjs';
import {
  CommitmentCoveragePage,
  CommitmentDashboard,
  CommitmentQueryParameters,
  UncoveredResourcePage,
} from '../models/commitment.models';

@Injectable({ providedIn: 'root' })
export class CommitmentApiService {
  private readonly basePath = '/api/v1/commitments';

  constructor(private readonly httpClient: HttpClient) {}

  getCommitmentDashboard(query: CommitmentQueryParameters): Observable<CommitmentDashboard> {
    return this.httpClient.get<CommitmentDashboard>(this.basePath, {
      params: this.createParams(query),
    });
  }

  getCommitmentResources(
    commitmentArmId: string,
    query: CommitmentQueryParameters,
    skip = 0,
    take = 50,
  ): Observable<CommitmentCoveragePage> {
    const params = this.createParams(query)
      .set('commitmentArmId', commitmentArmId)
      .set('skip', String(skip))
      .set('take', String(take));

    return this.httpClient.get<CommitmentCoveragePage>(`${this.basePath}/resources`, { params });
  }

  getUncoveredResources(
    query: CommitmentQueryParameters,
    skip = 0,
    take = 50,
  ): Observable<UncoveredResourcePage> {
    const params = this.createParams(query).set('skip', String(skip)).set('take', String(take));

    return this.httpClient.get<UncoveredResourcePage>(`${this.basePath}/uncovered-resources`, { params });
  }

  private createParams(query: CommitmentQueryParameters): HttpParams {
    let params = new HttpParams();

    if (query.billingPeriod) {
      params = params.set('billingPeriod', query.billingPeriod);
    }

    if (query.subscriptionName) {
      params = params.set('subscriptionName', query.subscriptionName);
    }

    if (query.benefitKind) {
      params = params.set('benefitKind', query.benefitKind);
    }

    return params;
  }
}
