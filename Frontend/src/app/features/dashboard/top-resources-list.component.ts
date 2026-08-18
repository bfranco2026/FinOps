import { Component, ChangeDetectionStrategy, Input } from '@angular/core';
import { CommonModule, CurrencyPipe } from '@angular/common';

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
    </div>
  `,
  styles: [
    `.top-list table { width:100%; border-collapse:collapse } .top-list th, .top-list td { padding:6px 8px; border:1px solid var(--color-border) }`,
  ],
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class TopResourcesListComponent {
  @Input() categoryCode: string | null = null;
  @Input() take = 15;
  @Input() items: any[] | null = null;

  // if `items` provided, use them; otherwise fall back to sample data
  get displayItems() {
    if (this.items && Array.isArray(this.items)) {
      // normalize expected fields: category, resource, subscription, monthly
      return this.items.slice(0, this.take).map((it) => ({
        category: it.category || it.categoryCode || it.resourceType || 'Unknown',
        resource: it.resourceName || it.resourceId || it.resource || 'Unknown',
        subscription: it.subscriptionName || it.subscription || 'Unknown',
        monthly: it.billedCost ?? it.monthly ?? 0,
      }));
    }

    const base = [
      { category: 'Virtual Machine', resource: 'vm-001', subscription: 'Production', monthly: 15000 },
      { category: 'Storage', resource: 'sabfftest', subscription: 'Infrastructure', monthly: 14000 },
      { category: 'Network', resource: 'fa-borda001', subscription: 'Swmintl', monthly: 13000 },
    ];

    if (!this.categoryCode) return base.slice(0, this.take);
    return base.filter((b) => b.category === (this.categoryCode === 'VirtualMachine' ? 'Virtual Machine' : this.categoryCode)).slice(0, this.take);
  }
}
