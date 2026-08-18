import { Component, ChangeDetectionStrategy, Input, OnInit, OnDestroy, signal, inject } from '@angular/core';
import { CommonModule, CurrencyPipe } from '@angular/common';
import { CostApiService } from '../../core/services/cost-api.service';
import { FiltersService } from '../../core/services/filters.service';
import { Subscription } from 'rxjs';

@Component({
  selector: 'app-top-resources-list',
  standalone: true,
  imports: [CommonModule, CurrencyPipe],
  template: `
    <div class="top-list">
      <table>
        <thead>
          <tr><th>Category</th><th>Resource</th><th>Subscription</th><th>Monthly Cost</th></tr>
        </thead>
        <tbody>
          <tr *ngFor="let r of displayItems">
            <td>{{ r.category }}</td>
            <td>{{ r.resource }}</td>
            <td>{{ r.subscription }}</td>
            <td style="text-align:right">{{ r.monthly | currency:'USD':'symbol':'1.0-0' }}</td>
          </tr>
        </tbody>
      </table>
      <div class="pagination" style="display:flex; gap:8px; align-items:center; justify-content:flex-end; margin-top:8px">
        <button class="btn-secondary" (click)="prev()" [disabled]="page() === 0 || loading()">Prev</button>
        <div style="font-size:0.9rem; color:var(--color-text-muted)">Page {{ page() + 1 }}</div>
        <button class="btn-secondary" (click)="next()" [disabled]="loading() || (items ? true : apiItems().length < take)">Next</button>
      </div>
    </div>
  `,
  styles: [
    `.top-list table { width:100%; border-collapse:collapse } .top-list th, .top-list td { padding:6px 8px; border:1px solid var(--color-border) }`,
  ],
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class TopResourcesListComponent implements OnInit, OnDestroy {
  @Input() categoryCode: string | null = null;
  @Input() take = 15;
  @Input() items: any[] | null = null;

  private readonly costApi = inject(CostApiService);
  private readonly filters = inject(FiltersService);
  private subscription = new Subscription();

  readonly page = signal(0);
  readonly loading = signal(false);
  readonly apiItems = signal<any[]>([]);

  // services injected via `inject()` above

  ngOnInit(): void {
    if (!this.items) {
      this.loadPage(0);
    }
  }

  ngOnDestroy(): void {
    this.subscription.unsubscribe();
  }

  private loadPage(pageIndex: number) {
    const pageSize = this.take;
    const skip = pageIndex * pageSize;
    this.loading.set(true);
    try {
      const q = this.filters.buildQuery();
      // include category from input if present
      if (this.categoryCode) (q as any).categoryCode = this.categoryCode;
      const sub = this.costApi.getTopResources(q, pageSize, skip).subscribe({
        next: (data) => {
          this.apiItems.set(data ?? []);
          this.page.set(pageIndex);
          this.loading.set(false);
        },
        error: () => this.loading.set(false),
      });
      this.subscription.add(sub);
    } catch {
      this.loading.set(false);
    }
  }

  // if items provided, normalize and return them; otherwise use apiItems
  get displayItems() {
    const source = this.items && Array.isArray(this.items) ? this.items : this.apiItems();
    return (source ?? []).slice(0, this.take).map((it) => ({
      category: it.category || it.categoryCode || it.resourceType || 'Unknown',
      resource: it.resourceName || it.resourceId || it.resource || 'Unknown',
      subscription: it.subscriptionName || it.subscription || 'Unknown',
      monthly: it.billedCost ?? it.monthly ?? 0,
    }));
  }

  prev() {
    const p = this.page();
    if (p > 0) this.loadPage(p - 1);
  }

  next() {
    this.loadPage(this.page() + 1);
  }
}
