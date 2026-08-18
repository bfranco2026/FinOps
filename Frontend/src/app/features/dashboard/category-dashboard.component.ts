import {
  AfterViewInit,
  ChangeDetectionStrategy,
  Component,
  DestroyRef,
  ElementRef,
  HostListener,
  OnDestroy,
  ViewChild,
  computed,
  effect,
  inject,
  signal,
} from '@angular/core';
import { CommonModule, CurrencyPipe } from '@angular/common';
import { ActivatedRoute, Router } from '@angular/router';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import type { ECharts, EChartsCoreOption } from 'echarts';
import { CostApiService } from '../../core/services/cost-api.service';
import { FiltersService } from '../../core/services/filters.service';
import { DailySubscriptionCost, ResourceCategoryCost, TopResourceCost, CostQueryParameters } from '../../core/models/cost.models';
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
  imports: [CommonModule, CurrencyPipe],
  templateUrl: './category-dashboard.component.html',
  styleUrl: './category-dashboard.component.css',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class CategoryDashboardComponent implements AfterViewInit, OnDestroy {
  private readonly costApi = inject(CostApiService);
  private readonly currentYear = new Date().getFullYear();
  private readonly route = inject(ActivatedRoute);
  private readonly router = inject(Router);
  private readonly destroyRef = inject(DestroyRef);
  private isHydratingQueryParams = false;
  private lastAppliedQueryParams = '';
  private chartRenderFrameId: number | null = null;
  private readonly monthlyDataCache = new Map<
    string,
    {
      rows: MonthlyCategoryData[];
      categories: Array<{ code: string; label: string }>;
      subscriptions: string[];
    }
  >();
  private readonly topResourcesCache = new Map<string, TopResourceCost[]>();
  private yearlyDataRequestId = 0;
  private topResourcesRequestId = 0;

  readonly selectedYear = signal<number>(this.currentYear);
  readonly selectedMonthKey = signal<string>(
    `${this.currentYear}-${String(new Date().getMonth() + 1).padStart(2, '0')}`,
  );

  readonly filters = inject(FiltersService);

  @ViewChild('categoryChart', { static: false }) categoryChartElement?: ElementRef<HTMLDivElement>;
  private categoryChart?: ECharts;

  readonly categoryTable = signal<MonthlyCategoryData[]>([]);
  readonly allCategoryRows = signal<MonthlyCategoryData[]>([]);
  readonly categoryTotals = signal<{ [key: string]: number }>({});
  readonly topResources = signal<TopResourceCost[]>([]);
  readonly loading = signal(false);
  readonly lastQuery = signal<{ year: number; query: CostQueryParameters } | null>(null);

  readonly subscriptions = signal<string[]>(['All']);
  readonly availableCategories = signal<{ code: string; label: string }[]>([]);
  readonly yearOptions = Array.from({ length: 5 }, (_, index) => this.currentYear - index);

  readonly selectedSubscription = computed(() => this.filters.subscription() ?? '');
  readonly selectedCategory = computed(() => this.filters.category() ?? '');
  readonly selectedMonthLabel = computed(() => {
    const [yearText, monthText] = this.selectedMonthKey().split('-');
    const monthIndex = Number(monthText);
    const monthName = this.monthNames[monthIndex] ?? monthText;
    return `${monthName.toUpperCase()} ${yearText}`;
  });

  readonly selectedMonthCode = computed(() => {
    const monthText = this.selectedMonthKey().split('-')[1] ?? '';
    const monthNumber = Number(monthText);
    return this.monthNames[monthNumber] ?? '';
  });

  readonly topResourceTotal = computed(() =>
    this.topResources().slice(0, 10).reduce((sum, row) => sum + (Number(row.billedCost) || 0), 0),
  );

  readonly rankedTopResources = computed(() => {
    const rows = this.topResources()
      .slice(0, 10)
      .map((resource) => ({
        ...resource,
        billedCost: Number(resource.billedCost) || 0,
      }));
    const maxValue = Math.max(...rows.map((row) => row.billedCost), 0);
    const total = rows.reduce((sum, row) => sum + row.billedCost, 0);

    return rows.map((resource, index) => {
      const widthPercent = maxValue <= 0 ? 0 : (resource.billedCost / maxValue) * 100;
      const sharePercent = total <= 0 ? 0 : (resource.billedCost / total) * 100;
      return {
        position: index + 1,
        resource,
        widthPercent,
        sharePercent,
      };
    });
  });

  readonly months = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
  private readonly monthNames: { [key: number]: string } = {
    1: 'jan', 2: 'feb', 3: 'mar', 4: 'apr', 5: 'may', 6: 'jun',
    7: 'jul', 8: 'aug', 9: 'sep', 10: 'oct', 11: 'nov', 12: 'dec'
  };

  constructor() {
    this.restoreStateFromQueryParams();

    this.filters.monthKey.set(this.selectedMonthKey());

    effect(() => {
      this.filters.monthKey.set(this.selectedMonthKey());
    });

    effect(() => {
      this.selectedYear();
      this.filters.subscription();
      this.loadYearlyData();
    });

    effect(() => {
      this.allCategoryRows();
      this.filters.category();
      this.applyCategoryFilterToTable();
      this.scheduleChartRender();
    });

    effect(() => {
      this.filters.subscription();
      this.filters.category();
      this.selectedMonthKey();
      this.loadTopResources();
    });

    effect(() => {
      const queryParams = this.buildStateQueryParams();
      const signature = JSON.stringify(queryParams);
      if (this.isHydratingQueryParams || signature === this.lastAppliedQueryParams) {
        return;
      }

      this.lastAppliedQueryParams = signature;
      void this.router.navigate([], {
        relativeTo: this.route,
        queryParams,
        replaceUrl: true,
      });
    });
  }

  ngAfterViewInit(): void {
    effect(() => {
      this.categoryTable();
      this.scheduleChartRender();
    });
  }

  ngOnDestroy(): void {
    if (this.chartRenderFrameId !== null) {
      cancelAnimationFrame(this.chartRenderFrameId);
      this.chartRenderFrameId = null;
    }
    this.categoryChart?.dispose();
  }

  @HostListener('window:resize')
  onWindowResize(): void {
    this.categoryChart?.resize();
  }

  private scheduleChartRender(): void {
    if (this.chartRenderFrameId !== null) {
      cancelAnimationFrame(this.chartRenderFrameId);
    }

    this.chartRenderFrameId = requestAnimationFrame(() => {
      this.chartRenderFrameId = null;
      void this.renderChart();
    });
  }

  private async renderChart(): Promise<void> {
    try {
      const echartsLib = await import('echarts');
      const element = this.categoryChartElement?.nativeElement;
      if (!element) {
        return;
      }

      if (element.clientWidth === 0 || element.clientHeight === 0) {
        this.scheduleChartRender();
        return;
      }

      this.categoryChart = echartsLib.getInstanceByDom(element) ?? echartsLib.init(element);
      const rows = this.categoryTable();

      if (rows.length === 0) {
        this.categoryChart.clear();
        return;
      }

      const series = rows.map((row) => ({
        name: row.categoryLabel,
        type: 'bar',
        data: this.months.map((month) => row.monthlyValues[month] || 0),
      }));

      const option: EChartsCoreOption = {
        color: ['#005a9e', '#198754', '#c7461a', '#6f4a8e', '#0f766e', '#d97706', '#4361ee', '#7f1d1d'],
        tooltip: {
          trigger: 'axis',
          formatter: (params: Array<{ axisValue?: string; marker?: string; seriesName?: string; value?: number }>) => {
            if (Array.isArray(params) && params.length > 0) {
              let result = `${String(params[0].axisValue ?? '')}<br/>`;
              params.forEach((point) => {
                const marker = String(point.marker ?? '');
                const name = String(point.seriesName ?? '');
                const rawValue = Number(point.value ?? 0);
                result += `${marker} ${name}: $${rawValue.toLocaleString(undefined, { maximumFractionDigits: 0 })}<br/>`;
              });
              return result;
            }
            return '';
          },
        },
        legend: { data: rows.map((r) => r.categoryLabel), bottom: 0 },
        grid: { bottom: 60, left: 60, right: 20, top: 40 },
        xAxis: { type: 'category', data: this.months.map((month) => month.toUpperCase()) },
        yAxis: { type: 'value' },
        series,
      };

      this.categoryChart.setOption(option, true);
      this.categoryChart.resize();
    } catch (e) {
      console.error('Chart error:', e);
    }
  }

  private loadYearlyData(): void {
    const year = this.selectedYear();
    const selectedSubscription = this.filters.subscription() ?? '';
    const cacheKey = `${year}|${selectedSubscription}`;

    const cached = this.monthlyDataCache.get(cacheKey);
    if (cached) {
      this.allCategoryRows.set(cached.rows);
      this.availableCategories.set(cached.categories);
      this.subscriptions.set(cached.subscriptions);
      this.normalizeSelectedFilters();
      this.loading.set(false);
      return;
    }

    const queryWithoutMonth: CostQueryParameters = {};
    if (selectedSubscription) {
      queryWithoutMonth.subscriptionName = selectedSubscription;
    }

    this.lastQuery.set({ year, query: queryWithoutMonth });
    this.loading.set(true);
    const requestId = ++this.yearlyDataRequestId;

    const monthlyRequests = this.buildMonthlyCategoryRequests(year, queryWithoutMonth);
    const subscriptionsQuery: CostQueryParameters = {
      startDate: `${year}-01-01`,
      endDate: `${year}-12-31`,
    };

    forkJoin({
      monthlyResults: forkJoin(monthlyRequests),
      subscriptionRows: this.costApi.getDailyBySubscription(subscriptionsQuery),
    })
      .pipe(take(1))
      .subscribe({
        next: ({ monthlyResults, subscriptionRows }) => {
          if (requestId !== this.yearlyDataRequestId) {
            return;
          }

          const tableData = this.aggregateMonthlyCategoryData(monthlyResults);
          const categories = this.createCategoryOptions(tableData.rows);
          const subscriptions = this.createSubscriptionOptions(subscriptionRows);

          this.allCategoryRows.set(tableData.rows);
          this.availableCategories.set(categories);
          this.subscriptions.set(subscriptions);
          this.monthlyDataCache.set(cacheKey, {
            rows: tableData.rows,
            categories,
            subscriptions,
          });

          this.normalizeSelectedFilters();
          this.loading.set(false);
        },
        error: (error: unknown) => {
          if (requestId !== this.yearlyDataRequestId) {
            return;
          }
          console.error('Error loading category dashboard data:', error);
          this.loading.set(false);
        },
      });
  }

  private loadTopResources(): void {
    const query = this.filters.buildQuery();
    const cacheKey = JSON.stringify({
      billingPeriod: query.billingPeriod ?? '',
      subscriptionName: query.subscriptionName ?? '',
      categoryCode: query.categoryCode ?? '',
    });

    const cached = this.topResourcesCache.get(cacheKey);
    if (cached) {
      this.topResources.set(cached);
      return;
    }

    const requestId = ++this.topResourcesRequestId;
    this.costApi.getTopResources(query, 10).pipe(take(1)).subscribe({
      next: (items) => {
        if (requestId !== this.topResourcesRequestId) {
          return;
        }

        const rows = items ?? [];
        this.topResourcesCache.set(cacheKey, rows);
        this.topResources.set(rows);
      },
      error: (error: unknown) => {
        if (requestId !== this.topResourcesRequestId) {
          return;
        }
        console.error('Error loading top resources:', error);
      },
    });
  }

  private buildMonthlyCategoryRequests(
    year: number,
    baseQuery: CostQueryParameters,
  ) {
    return this.months.map((_, monthNum) => {
      const billingPeriod = `${year}${String(monthNum + 1).padStart(2, '0')}`;
      const monthQuery: CostQueryParameters = { ...baseQuery, billingPeriod };
      return this.costApi.getByResourceCategory(monthQuery).pipe(
        map((data) => ({
          month: this.months[monthNum],
          data: data as ResourceCategoryCost[],
        })),
      );
    });
  }

  private aggregateMonthlyCategoryData(
    monthlyResults: Array<{ month: string; data: ResourceCategoryCost[] }>,
  ): { rows: MonthlyCategoryData[]; monthlyTotals: { [key: string]: number } } {
    const categoryMap = new Map<string, MonthlyCategoryData>();
    const monthlyTotals: { [key: string]: number } = {};
    this.months.forEach((month) => {
      monthlyTotals[month] = 0;
    });

    monthlyResults.forEach(({ month, data }) => {
      data.forEach((category) => {
        const key = category.categoryCode;
        if (!categoryMap.has(key)) {
          categoryMap.set(key, {
            categoryCode: category.categoryCode,
            categoryLabel: category.categoryLabel,
            monthlyValues: {},
            totalBilledCost: 0,
          });
        }
        const existing = categoryMap.get(key);
        if (!existing) {
          return;
        }

        const billed = Number(category.totalBilledCost) || 0;
        existing.monthlyValues[month] = billed;
        existing.totalBilledCost += billed;
        monthlyTotals[month] += billed;
      });
    });

    const rows = Array.from(categoryMap.values()).sort((a, b) => b.totalBilledCost - a.totalBilledCost);
    return { rows, monthlyTotals };
  }

  private createCategoryOptions(rows: MonthlyCategoryData[]): Array<{ code: string; label: string }> {
    const categories = rows
      .map((item) => ({ code: item.categoryCode, label: item.categoryLabel }))
      .sort((a, b) => a.label.localeCompare(b.label));
    return [{ code: '', label: 'All' }, ...categories];
  }

  private createSubscriptionOptions(rows: DailySubscriptionCost[]): string[] {
    const names = rows
      .map((row) => row.subscriptionName?.trim() ?? '')
      .filter((name) => name.length > 0);
    const uniqueNames = Array.from(new Set(names)).sort((a, b) => a.localeCompare(b));
    return ['All', ...uniqueNames];
  }

  private normalizeSelectedFilters(): void {
    const selectedCategory = this.filters.category() ?? '';
    const availableCategoryCodes = new Set(this.availableCategories().map((item) => item.code));
    if (selectedCategory && !availableCategoryCodes.has(selectedCategory)) {
      this.filters.category.set(null);
    }

    const selectedSubscription = this.filters.subscription() ?? '';
    const availableSubscriptions = new Set(this.subscriptions().slice(1));
    if (selectedSubscription && !availableSubscriptions.has(selectedSubscription)) {
      this.filters.subscription.set(null);
    }
  }

  private applyCategoryFilterToTable(): void {
    const allRows = this.allCategoryRows();
    const selectedCategory = this.filters.category() ?? '';
    const rows = selectedCategory
      ? allRows.filter((item) => item.categoryCode === selectedCategory)
      : allRows;

    this.categoryTable.set(rows);
    this.categoryTotals.set(this.aggregateTotals(rows));
  }

  private aggregateTotals(rows: MonthlyCategoryData[]): { [key: string]: number } {
    const totals: { [key: string]: number } = {};
    this.months.forEach((month) => {
      totals[month] = 0;
    });

    rows.forEach((row) => {
      this.months.forEach((month) => {
        totals[month] += Number(row.monthlyValues[month] || 0);
      });
    });

    return totals;
  }

  onSubscriptionChange(value: string): void {
    this.filters.subscription.set(value || null);
  }

  onCategoryChange(value: string): void {
    this.filters.category.set(value || null);
  }

  onYearChange(rawValue: string): void {
    const year = Number(rawValue);
    if (!Number.isFinite(year) || year <= 0) {
      return;
    }

    this.selectedYear.set(year);
    const [, monthPart] = this.selectedMonthKey().split('-');
    const month = monthPart?.padStart(2, '0') ?? '01';
    this.selectedMonthKey.set(`${year}-${month}`);
  }

  onMonthChange(value: string): void {
    const monthValue = value?.trim();
    if (!monthValue) {
      return;
    }

    this.selectedMonthKey.set(monthValue);
  }

  private restoreStateFromQueryParams(): void {
    this.route.queryParamMap
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe((queryParamMap) => {
        this.isHydratingQueryParams = true;

        const yearFromQuery = Number(queryParamMap.get('year') ?? '');
        if (Number.isFinite(yearFromQuery) && yearFromQuery > 0) {
          this.selectedYear.set(yearFromQuery);
        }

        const monthFromQuery = queryParamMap.get('month');
        if (monthFromQuery && /^\d{4}-\d{2}$/.test(monthFromQuery)) {
          this.selectedMonthKey.set(monthFromQuery);
        }

        const subscriptionFromQuery = queryParamMap.get('sub');
        this.filters.subscription.set(subscriptionFromQuery ? subscriptionFromQuery : null);

        const categoryFromQuery = queryParamMap.get('cat');
        this.filters.category.set(categoryFromQuery ? categoryFromQuery : null);

        this.lastAppliedQueryParams = JSON.stringify(this.buildStateQueryParams());
        this.isHydratingQueryParams = false;
      });
  }

  private buildStateQueryParams(): Record<string, string | null> {
    return {
      year: String(this.selectedYear()),
      month: this.selectedMonthKey(),
      sub: this.filters.subscription(),
      cat: this.filters.category(),
    };
  }

  getMonthKey(monthIndex: number): string {
    const year = this.selectedYear();
    const month = String(monthIndex + 1).padStart(2, '0');
    return `${year}-${month}`;
  }

  getMonthLabel(monthIndex: number): string {
    return this.months[monthIndex].toUpperCase();
  }

  getMonthTotal(month: string): number {
    return this.categoryTotals()[month] || 0;
  }

  getGrandTotal(): number {
    return this.categoryTable().reduce((sum, row) => sum + row.totalBilledCost, 0);
  }

  trackByCategoryCode(index: number, row: MonthlyCategoryData): string {
    return `${row.categoryCode}-${index}`;
  }

  trackByMonth(index: number): number {
    return index;
  }

  trackByOptionValue(index: number, item: { code: string; label: string }): string {
    return `${item.code}-${index}`;
  }

  trackBySubscription(index: number, subscription: string): string {
    return `${subscription}-${index}`;
  }

  trackByYear(index: number, year: number): number {
    return year + index;
  }

  trackByRank(index: number): number {
    return index;
  }
}
