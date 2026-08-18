import { Injectable } from '@angular/core';
import { signal } from '@angular/core';
import { CostQueryParameters } from '../models/cost.models';

@Injectable({ providedIn: 'root' })
export class FiltersService {
  readonly subscription = signal<string | null>(null);
  readonly category = signal<string | null>(null);
  readonly year = signal<number | null>(new Date().getFullYear());
  readonly monthKey = signal<string | null>(`${new Date().getFullYear()}-${String(new Date().getMonth() + 1).padStart(2,'0')}`);

  buildQuery(): CostQueryParameters {
    const q: CostQueryParameters = {};
    const billingPeriod = this.monthKey() ? this.monthKey()!.replace('-', '') : undefined;
    if (billingPeriod) q.billingPeriod = billingPeriod;
    if (this.subscription()) q.subscriptionName = this.subscription()!;
    if (this.category()) q.categoryCode = this.category()!;
    return q;
  }
}
