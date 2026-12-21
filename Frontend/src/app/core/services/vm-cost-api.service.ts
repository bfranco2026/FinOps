import { HttpClient, HttpParams, HttpResponse } from '@angular/common/http';
import { Injectable } from '@angular/core';
import { Observable, map } from 'rxjs';
import {
  CsvDownload,
  VmCostHistoryPoint,
  VmCostPage,
  VmCostPerVmQuery,
  VmCostPeriod,
  VmCostSummary,
} from '../models/vm-cost.models';

/**
 * Client for /api/v1/vm-costs. The API only serves consolidated (published) billing periods;
 * a non-published period answers 404.
 */
@Injectable({ providedIn: 'root' })
export class VmCostApiService {
  private readonly basePath = '/api/v1/vm-costs';

  constructor(private readonly httpClient: HttpClient) {}

  getPeriods(): Observable<VmCostPeriod[]> {
    return this.httpClient.get<VmCostPeriod[]>(`${this.basePath}/periods`);
  }

  getSummary(billingPeriod: string): Observable<VmCostSummary> {
    const params = new HttpParams().set('billingPeriod', billingPeriod);
    return this.httpClient.get<VmCostSummary>(`${this.basePath}/summary`, { params });
  }

  getPerVm(query: VmCostPerVmQuery): Observable<VmCostPage> {
    let params = this.createPerVmFilterParams(query);

    if (query.skip !== undefined) {
      params = params.set('skip', String(query.skip));
    }

    if (query.take !== undefined) {
      params = params.set('take', String(query.take));
    }

    return this.httpClient.get<VmCostPage>(`${this.basePath}/per-vm`, { params });
  }

  getVmHistory(vmResourceId: string): Observable<VmCostHistoryPoint[]> {
    const params = new HttpParams().set('vmResourceId', vmResourceId);
    return this.httpClient.get<VmCostHistoryPoint[]>(`${this.basePath}/vm-history`, { params });
  }

  downloadSummaryCsv(billingPeriod: string): Observable<CsvDownload> {
    const params = new HttpParams().set('billingPeriod', billingPeriod);
    return this.httpClient
      .get(`${this.basePath}/summary/export.csv`, { params, responseType: 'blob', observe: 'response' })
      .pipe(map((response) => this.toDownload(response, `vm-cost-summary-${billingPeriod}.csv`)));
  }

  /** Exports the Cost_per_VM view honoring the current filters and sort (no paging). */
  downloadPerVmCsv(query: VmCostPerVmQuery): Observable<CsvDownload> {
    const params = this.createPerVmFilterParams(query);
    return this.httpClient
      .get(`${this.basePath}/per-vm/export.csv`, { params, responseType: 'blob', observe: 'response' })
      .pipe(map((response) => this.toDownload(response, `vm-cost-per-vm-${query.billingPeriod}.csv`)));
  }

  private createPerVmFilterParams(query: VmCostPerVmQuery): HttpParams {
    let params = new HttpParams().set('billingPeriod', query.billingPeriod);

    if (query.subscriptionName) {
      params = params.set('subscriptionName', query.subscriptionName);
    }

    if (query.application) {
      params = params.set('application', query.application);
    }

    if (query.env) {
      params = params.set('env', query.env);
    }

    if (query.search) {
      params = params.set('search', query.search);
    }

    if (query.sortBy) {
      params = params.set('sortBy', query.sortBy);
    }

    if (query.sortDir) {
      params = params.set('sortDir', query.sortDir);
    }

    return params;
  }

  private toDownload(response: HttpResponse<Blob>, fallbackName: string): CsvDownload {
    const blob = response.body ?? new Blob([], { type: 'text/csv' });
    return { blob, fileName: this.parseFileName(response.headers.get('Content-Disposition')) ?? fallbackName };
  }

  private parseFileName(contentDisposition: string | null): string | null {
    if (!contentDisposition) {
      return null;
    }

    const encoded = /filename\*\s*=\s*(?:UTF-8'')?([^;]+)/i.exec(contentDisposition);
    if (encoded?.[1]) {
      try {
        return this.sanitizeFileName(decodeURIComponent(encoded[1].trim().replace(/^"|"$/g, '')));
      } catch {
        // Fall through to the plain filename parameter.
      }
    }

    const plain = /filename\s*=\s*"?([^";]+)"?/i.exec(contentDisposition);
    return plain?.[1] ? this.sanitizeFileName(plain[1].trim()) : null;
  }

  private sanitizeFileName(name: string): string | null {
    const cleaned = name.replace(/[\\/:*?"<>|]/g, '_').trim();
    return cleaned.length > 0 ? cleaned : null;
  }
}
