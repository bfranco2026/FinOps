import { AfterViewInit, ChangeDetectionStrategy, Component, ElementRef, ViewChild, inject, signal, effect } from '@angular/core';
import { CommonModule, CurrencyPipe } from '@angular/common';
import type { ECharts, EChartsCoreOption } from 'echarts';
import { CostApiService } from '../../core/services/cost-api.service';
import { TopResourcesListComponent } from './top-resources-list.component';
import { FiltersService } from '../../core/services/filters.service';
import { ResourceCategoryCost, TopResourceCost, CostQueryParameters } from '../../core/models/cost.models';
import { forkJoin, map, take } from 'rxjs';

interface MonthlyCategoryData {
  categoryCode: string;
  categoryLabel: string;
  monthlyValues: { [key: string]: number }; // key: 'jan', 'feb', etc.
  totalBilledCost: number;
}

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

  readonly categoryTable = signal<MonthlyCategoryData[]>([]);
  readonly categoryTotals = signal<{ [key: string]: number }>({});
  readonly topResources = signal<TopResourceCost[]>([]);
  readonly loading = signal(false);
  readonly lastQuery = signal<any | null>(null);

  // Available filter options
  readonly subscriptions = signal<string[]>(['All', 'Production', 'Infrastructure', 'Dev/Test', 'Disaster Recovery']);
  readonly availableCategories = signal<{ code: string; label: string }[]>([]);

  readonly months = ['jan','feb','mar','apr','may','jun','jul','aug','sep','oct','nov','dec'];
  private readonly monthNames: { [key: number]: string } = {
    1: 'jan', 2: 'feb', 3: 'mar', 4: 'apr', 5: 'may', 6: 'jun',
    7: 'jul', 8: 'aug', 9: 'sep', 10: 'oct', 11: 'nov', 12: 'dec'
  };

  constructor() {
    // Setup reactivity at construction time, before ngAfterViewInit
    effect(() => {
      // Touch signals to track dependencies
      this.filters.subscription();
      this.filters.category();
      this.selectedYear();
      // Reload data when any filter changes
      this.loadData();
    });
  }

  ngAfterViewInit(): void {
    this.renderChart();
    // Watch categoryTable changes to update chart
    effect(() => {
      this.categoryTable();
      this.renderChart();
    });
  }

  private async renderChart() {
    try {
      const echartsLib = await import('echarts');
      if (!this.categoryChartElement) return;
      this.categoryChart = echartsLib.init(this.categoryChartElement.nativeElement);
      const rows = this.categoryTable();
      
      if (rows.length === 0) return;
      
      // Create monthly series with actual monthly data
      const series = rows.map((row) => ({ 
        name: row.categoryLabel, 
        type: 'bar', 
        data: this.months.map(month => row.monthlyValues[month] || 0)
      })) as any;

      const option: EChartsCoreOption = {
        title: { text: 'Cost by Category (monthly)' },
        tooltip: { 
          trigger: 'axis',
          formatter: (params: any) => {
            if (Array.isArray(params)) {
              let result = params[0].axisValue + '<br/>';
              params.forEach((p: any) => {
                result += `${p.marker} ${p.seriesName}: $${Number(p.value).toFixed(2)}<br/>`;
              });
              return result;
            }
            return '';
          }
        },
        legend: { data: rows.map((r) => r.categoryLabel), bottom: 0 },
        grid: { bottom: 60, left: 60, right: 20, top: 40 },
        xAxis: { type: 'category', data: this.months },
        yAxis: { type: 'value' },
        series
      };
      this.categoryChart.setOption(option);
    } catch (e) {
      console.error('Chart error:', e);
    }
  }

  private loadData() {
    const year = this.selectedYear() || new Date().getFullYear();
    const q = this.filters.buildQuery();
    
    // Remove billingPeriod from query if it exists, we'll fetch all months
    const queryWithoutMonth = { ...q };
    delete queryWithoutMonth.billingPeriod;
    
    this.lastQuery.set({ year, query: queryWithoutMonth });
    this.loading.set(true);

    // Fetch data for all 12 months in parallel
    const monthlyRequests = this.months.map((_, monthNum) => {
      const billingPeriod = `${year}${String(monthNum + 1).padStart(2, '0')}`;
      const monthQuery = { ...queryWithoutMonth, billingPeriod };
      return this.costApi.getByResourceCategory(monthQuery).pipe(
        map(data => ({ month: this.months[monthNum], data: data as ResourceCategoryCost[] }))
      );
    });

    forkJoin(monthlyRequests).pipe(take(1)).subscribe({
      next: (monthlyResults: Array<{ month: string; data: ResourceCategoryCost[] }>) => {
        // Aggregate results by category
        const categoryMap = new Map<string, MonthlyCategoryData>();
        const monthlyTotals: { [key: string]: number } = {};
        
        // Initialize monthly totals
        this.months.forEach(m => { monthlyTotals[m] = 0; });

        monthlyResults.forEach(({ month, data }) => {
          data.forEach((category: ResourceCategoryCost) => {
            const key = category.categoryCode;
            if (!categoryMap.has(key)) {
              categoryMap.set(key, {
                categoryCode: category.categoryCode,
                categoryLabel: category.categoryLabel,
                monthlyValues: {},
                totalBilledCost: 0
              });
            }
            const existing = categoryMap.get(key)!;
            const value = Number(category.totalBilledCost) || 0;
            existing.monthlyValues[month] = value;
            existing.totalBilledCost += value;
            monthlyTotals[month] += value;
          });
        });

        // Update available categories for filter
        const cats = Array.from(categoryMap.values())
          .map(c => ({ code: c.categoryCode, label: c.categoryLabel }))
          .sort((a, b) => a.label.localeCompare(b.label));
        this.availableCategories.set([{ code: '', label: 'All' }, ...cats]);

        // Convert map to sorted array
        const result = Array.from(categoryMap.values())
          .sort((a, b) => b.totalBilledCost - a.totalBilledCost);
        
        this.categoryTable.set(result);
        this.categoryTotals.set(monthlyTotals);
        this.loading.set(false);
      },
      error: (err: any) => {
        console.error('Error loading category data:', err);
        this.loading.set(false);
      },
    });

    // Load top resources for the current month
    this.costApi.getTopResources(q, 15).pipe(take(1)).subscribe({
      next: (items) => this.topResources.set(items),
      error: (err: any) => console.error('Error loading top resources:', err),
    });
  }

  getMonthTotal(month: string): number {
    return this.categoryTotals()[month] || 0;
  }

  getGrandTotal(): number {
    return this.categoryTable().reduce((sum, row) => sum + row.totalBilledCost, 0);
  }

  getMonthYear(monthIndex: number): string {
    const year = this.selectedYear() || new Date().getFullYear();
    const month = String(monthIndex + 1).padStart(2, '0');
    return `${year}-${month}`;
  }
}
