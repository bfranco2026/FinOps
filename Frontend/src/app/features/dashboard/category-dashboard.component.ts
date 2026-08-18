import { AfterViewInit, ChangeDetectionStrategy, Component, ElementRef, ViewChild, inject, signal, effect } from '@angular/core';
import { CommonModule, CurrencyPipe } from '@angular/common';
import type { ECharts, EChartsCoreOption } from 'echarts';
import { CostApiService } from '../../core/services/cost-api.service';
import { TopResourcesListComponent } from './top-resources-list.component';
import { FiltersService } from '../../core/services/filters.service';
import { ResourceCategoryCost, TopResourceCost } from '../../core/models/cost.models';
import { take } from 'rxjs/operators';

@Component({
  selector: 'app-category-dashboard',
  standalone: true,
  imports: [CommonModule, CurrencyPipe, TopResourcesListComponent],
  templateUrl: './category-dashboard.component.html',
  styleUrl: './category-dashboard.component.css',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class CategoryDashboardComponent implements AfterViewInit {
  private readonly costApi = inject(CostApiService);

  readonly selectedYear = signal<number | null>(new Date().getFullYear());
  readonly selectedMonthKey = signal<string | null>(`${new Date().getFullYear()}-${String(new Date().getMonth() + 1).padStart(2,'0')}`);

  readonly filters = inject(FiltersService);

  @ViewChild('categoryChart', { static: false }) categoryChartElement?: ElementRef<HTMLDivElement>;
  private categoryChart?: ECharts;

  readonly categoryTable = signal<ResourceCategoryCost[]>([]);
  readonly topResources = signal<TopResourceCost[]>([]);
  readonly loading = signal(false);
  readonly lastQuery = signal<any | null>(null);

  readonly months = ['jan','feb','mar','apr','may','jun','jul','aug','sep','oct','nov','dec'];

  ngAfterViewInit(): void {
    this.loadData();
    this.renderChart();
    // react to filter changes
    effect(() => {
      // touch signals to track
      this.filters.subscription();
      this.filters.category();
      this.filters.monthKey();
      // reload data when any filter changes
      this.loadData();
    });
  }

  private async renderChart() {
    try {
      const echartsLib = await import('echarts');
      if (!this.categoryChartElement) return;
      this.categoryChart = echartsLib.init(this.categoryChartElement.nativeElement);
      const rows = this.categoryTable();
      const option: EChartsCoreOption = {
        title: { text: 'Cost by Category (monthly)' },
        tooltip: { trigger: 'axis' },
        legend: { data: rows.map((r) => r.categoryLabel) },
        xAxis: { type: 'category', data: this.months },
        yAxis: { type: 'value' },
        series: rows.map((row) => ({ name: row.categoryLabel, type: 'bar', data: Array(12).fill(row.billedCost / 12) })) as any,
      };
      this.categoryChart.setOption(option);
    } catch (e) {
      // ignore for now
    }
  }

  private loadData() {
    const q = this.filters.buildQuery();
    this.lastQuery.set(q);
    this.loading.set(true);

    this.costApi.getByResourceCategory(q).pipe(take(1)).subscribe({
      next: (data) => {
        this.categoryTable.set(data);
        this.renderChart();
        this.loading.set(false);
      },
      error: () => {
        this.loading.set(false);
      },
    });

    this.costApi.getTopResources(q, 15).pipe(take(1)).subscribe({
      next: (items) => this.topResources.set(items),
      error: () => {},
    });
  }
}
