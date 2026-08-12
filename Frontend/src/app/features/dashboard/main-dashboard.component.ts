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
import { catchError, forkJoin, of } from 'rxjs';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import type { ECharts, EChartsCoreOption } from 'echarts';
import { CostApiService } from '../../core/services/cost-api.service';
import {
  DailySubscriptionCost,
  MonthlyTrendPoint,
  SubscriptionForecastCost,
  TopResourceCost,
  TopVirtualMachineCost,
} from '../../core/models/cost.models';

@Component({
  selector: 'app-main-dashboard',
  standalone: true,
  imports: [CommonModule, CurrencyPipe],
  templateUrl: './main-dashboard.component.html',
  styleUrl: './main-dashboard.component.css',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class MainDashboardComponent implements AfterViewInit, OnDestroy {
  readonly Math = Math;
  readonly brandLogoPath = '/swm-logo.svg';
  readonly forecastCacheTtlHours = 12;

  private annualLineChartRef?: ElementRef<HTMLDivElement>;

  @ViewChild('annualLineChart', { static: false })
  set annualLineChartElement(ref: ElementRef<HTMLDivElement> | undefined) {
    this.annualLineChartRef = ref;
    if (ref) {
      this.scheduleChartRender();
    }
  }

  private monthlySubscriptionChartRef?: ElementRef<HTMLDivElement>;

  @ViewChild('monthlySubscriptionChart', { static: false })
  set monthlySubscriptionChartElement(ref: ElementRef<HTMLDivElement> | undefined) {
    this.monthlySubscriptionChartRef = ref;
    if (ref) {
      this.scheduleChartRender();
    }
  }

  private readonly costApiService = inject(CostApiService);
  private readonly destroyRef = inject(DestroyRef);

  private echartsLib?: typeof import('echarts');
  private annualLineChart?: ECharts;
  private monthlySubscriptionChart?: ECharts;
  private themeObserver?: MutationObserver;
  private renderAttempts = 0;
  private readonly maxRenderAttempts = 6;

  readonly loading = signal(false);
  readonly errorMessage = signal<string | null>(null);
  readonly selectedYear = signal<number | null>(null);
  readonly selectedMonthKey = signal<string | null>(null);
  readonly selectedSubscriptions = signal<string[] | null>(null);

  readonly monthlyTrend = signal<MonthlyTrendPoint[]>([]);
  readonly dailyBySubscription = signal<DailySubscriptionCost[]>([]);
  readonly topResources = signal<TopResourceCost[]>([]);
  readonly topVirtualMachines = signal<TopVirtualMachineCost[]>([]);
  readonly azureForecastBySubscription = signal<SubscriptionForecastCost[]>([]);
  readonly azureRemainingYearForecastBySubscription = signal<SubscriptionForecastCost[]>([]);

  readonly nextForecast = computed(() => this.monthlyTrend().find((item) => item.isForecast)?.billedCost ?? 0);

  readonly selectedMonthLabel = computed(() => {
    const monthKey = this.selectedMonthKey();
    return monthKey ? this.toMonthLabel(monthKey) : 'n/a';
  });

  readonly availableYears = computed(() => {
    const years = new Set<number>();

    for (const row of this.dailyBySubscription()) {
      const parsed = this.parseUsageDate(row.usageDate);
      if (parsed) {
        years.add(parsed.getFullYear());
      }
    }

    for (const row of this.monthlyTrend()) {
      const { year } = this.parseMonthKey(row.monthStart);
      if (year > 0) {
        years.add(year);
      }
    }

    return Array.from(years).sort((a, b) => b - a);
  });

  readonly monthOptions = computed(() => {
    const year = this.selectedYear();
    if (!year) {
      return [] as Array<{ key: string; label: string }>;
    }

    return Array.from({ length: 12 }, (_, index) => {
      const key = `${year}-${String(index + 1).padStart(2, '0')}`;
      return {
        key,
        label: this.toMonthShortLabel(key),
      };
    });
  });

  readonly subscriptionFilterOptions = computed(() =>
    this.monthlySubscriptionTable().rows.map((row) => row.subscriptionName),
  );

  readonly selectedMonthStats = computed(() => {
    const monthKey = this.selectedMonthKey();
    if (!monthKey) {
      return {
        actualBilled: 0,
        forecastRemaining: null as number | null,
        forecastEndOfMonth: null as number | null,
        savings: 0,
        savingsPercent: 0,
        hasPreviousMonth: false,
        changeLabel: 'No data',
      };
    }

    const rows = this.applySubscriptionSelection(this.filteredRowsByMonth(monthKey));
    const previousMonthKey = this.offsetMonthKey(monthKey, -1);
    const previousRows = previousMonthKey
      ? this.applySubscriptionSelection(this.filteredRowsByMonth(previousMonthKey))
      : [];

    const actualBilled = rows.reduce((sum, row) => sum + row.billedCost, 0);
    const forecastRemaining = this.resolveOfficialForecastBilledForMonth(monthKey);
    const forecastEndOfMonth = forecastRemaining === null ? null : actualBilled + forecastRemaining;
    const previousActualBilled = previousRows.reduce((sum, row) => sum + row.billedCost, 0);
    const hasPreviousMonth = previousActualBilled > 0;
    const savings = hasPreviousMonth ? previousActualBilled - actualBilled : 0;
    const savingsPercent = hasPreviousMonth ? (savings / previousActualBilled) * 100 : 0;
    let changeLabel = 'No forecast available for the selected month';
    if (forecastEndOfMonth !== null) {
      const deltaToClose = forecastEndOfMonth - actualBilled;
      changeLabel = deltaToClose >= 0
        ? 'Projected additional spend until month end'
        : 'Forecast below current accumulated cost';
    }

    return {
      actualBilled,
      forecastRemaining,
      forecastEndOfMonth,
      savings,
      savingsPercent,
      hasPreviousMonth,
      changeLabel,
    };
  });

  readonly selectedYearStats = computed(() => {
    const year = this.selectedYear();
    if (!year) {
      return {
        actualBilled: 0,
        forecastYearEnd: null as number | null,
        savings: 0,
        savingsPercent: 0,
        hasPreviousYear: false,
        changeLabel: 'No data',
      };
    }

    const rows = this.applySubscriptionSelection(this.filteredRowsByYear(year));
    const previousRows = this.applySubscriptionSelection(this.filteredRowsByYear(year - 1));

    const actualBilled = rows.reduce((sum, row) => sum + row.billedCost, 0);
    const previousYearActualBilled = previousRows.reduce((sum, row) => sum + row.billedCost, 0);
    const hasPreviousYear = previousYearActualBilled > 0;
    const savings = hasPreviousYear ? previousYearActualBilled - actualBilled : 0;
    const savingsPercent = hasPreviousYear ? (savings / previousYearActualBilled) * 100 : 0;
    const forecastRemainingYear = this.resolveOfficialForecastRemainingYear();
    const forecastYearEnd = year === new Date().getFullYear() && forecastRemainingYear !== null
      ? actualBilled + forecastRemainingYear
      : null;

    let changeLabel = 'No prior year data';
    if (hasPreviousYear) {
      changeLabel = savings >= 0 ? 'Saving vs previous year' : 'Extra spend vs previous year';
    }

    return {
      actualBilled,
      forecastYearEnd,
      savings,
      savingsPercent,
      hasPreviousYear,
      changeLabel,
    };
  });

  readonly monthlySubscriptionTable = computed(() => {
    const year = this.selectedYear();
    if (!year) {
      return { months: [] as string[], rows: [] as Array<{ subscriptionName: string; values: number[]; total: number }> };
    }

    const months = Array.from({ length: 12 }, (_, index) => `${year}-${String(index + 1).padStart(2, '0')}`);
    const bySubscription = new Map<string, number[]>();

    for (const row of this.dailyBySubscription()) {
      const parsed = this.parseUsageDate(row.usageDate);
      if (!parsed || parsed.getFullYear() !== year) {
        continue;
      }

      const monthIndex = parsed.getMonth();
      const subscriptionName = (row.subscriptionName ?? 'Unknown').trim() || 'Unknown';
      if (!bySubscription.has(subscriptionName)) {
        bySubscription.set(subscriptionName, Array(12).fill(0));
      }

      const values = bySubscription.get(subscriptionName);
      if (!values) {
        continue;
      }

      values[monthIndex] += row.billedCost;
    }

    const rows = Array.from(bySubscription.entries())
      .map(([subscriptionName, values]) => ({
        subscriptionName,
        values,
        total: values.reduce((sum, value) => sum + value, 0),
      }))
      .sort((a, b) => b.total - a.total);

    return { months, rows };
  });

  readonly monthlySubscriptionMonthLabels = computed(() =>
    this.monthlySubscriptionTable().months.map((month) => this.toMonthShortLabel(month)),
  );

  readonly monthlySubscriptionChartData = computed(() => {
    const monthKey = this.selectedMonthKey();
    if (!monthKey) {
      return { subscriptions: [] as string[], billed: [] as number[] };
    }

    const totals = new Map<string, number>();
    for (const row of this.applySubscriptionSelection(this.filteredRowsByMonth(monthKey))) {
      const subscriptionName = (row.subscriptionName ?? 'Unknown').trim() || 'Unknown';
      totals.set(subscriptionName, (totals.get(subscriptionName) ?? 0) + row.billedCost);
    }

    const ranked = Array.from(totals.entries())
      .sort((a, b) => b[1] - a[1])
      .slice(0, 12);

    return {
      subscriptions: ranked.map(([name]) => name),
      billed: ranked.map(([, billed]) => billed),
    };
  });

  readonly annualLineChartData = computed(() => {
    const table = this.monthlySubscriptionTable();
    if (table.months.length === 0 || table.rows.length === 0) {
      return {
        monthLabels: [] as string[],
        series: [] as Array<{ name: string; values: number[] }>,
      };
    }

    const selectedSubscriptions = this.selectedSubscriptions();
    const hasSelectionFilter = selectedSubscriptions !== null;
    const visibleRows = hasSelectionFilter
      ? table.rows.filter((row) => selectedSubscriptions.includes(row.subscriptionName))
      : table.rows;

    const topSubscriptions = visibleRows.slice(0, 5);
    const totalValues = table.months.map((_, monthIndex) =>
      visibleRows.reduce((sum, row) => sum + (row.values[monthIndex] ?? 0), 0),
    );

    const series = topSubscriptions.map((row) => ({
      name: row.subscriptionName,
      values: row.values,
    }));

    if (topSubscriptions.length > 0) {
      series.push({
        name: 'Total',
        values: totalValues,
      });
    }

    return {
      monthLabels: table.months.map((month) => this.toMonthShortLabel(month)),
      series,
    };
  });

  readonly topResourceTotal = computed(() =>
    this.topResources().reduce((sum, resource) => sum + resource.billedCost, 0),
  );

  readonly rankedTopResources = computed(() => {
    const total = this.topResourceTotal();
    const maxValue = Math.max(...this.topResources().map((item) => item.billedCost), 0);

    return this.topResources().map((resource, index) => {
      const sharePercent = total > 0 ? (resource.billedCost / total) * 100 : 0;
      const widthPercent = maxValue > 0 ? Math.max(6, (resource.billedCost / maxValue) * 100) : 0;

      return {
        position: index + 1,
        resource,
        sharePercent,
        widthPercent,
      };
    });
  });

  constructor() {
    effect(() => {
      const isLoading = this.loading();
      this.monthlyTrend();
      this.dailyBySubscription();
      this.selectedYear();
      this.selectedMonthKey();

      if (isLoading) {
        return;
      }

      this.scheduleChartRender();
    });

    this.loadDashboard();
  }

  ngAfterViewInit(): void {
    this.watchThemeChanges();
    this.scheduleChartRender();
  }

  ngOnDestroy(): void {
    this.themeObserver?.disconnect();
    this.annualLineChart?.dispose();
    this.monthlySubscriptionChart?.dispose();
  }

  @HostListener('window:resize')
  onWindowResize(): void {
    this.annualLineChart?.resize();
    this.monthlySubscriptionChart?.resize();
  }

  clearDrilldown(): void {
    this.selectedMonthKey.set(this.findLatestMonthForYear(this.selectedYear()));
    this.loadRankingsForSelection();
  }

  onYearChange(yearText: string): void {
    const year = Number(yearText);
    if (!Number.isFinite(year) || year <= 0) {
      return;
    }

    this.selectedYear.set(year);
    this.selectedMonthKey.set(this.findLatestMonthForYear(year));
    this.selectedSubscriptions.set(null);
    this.loadRankingsForSelection();
    this.scheduleChartRender();
  }

  onMonthChange(monthKey: string): void {
    if (!monthKey) {
      return;
    }

    this.selectedMonthKey.set(monthKey);
    this.loadRankingsForSelection();
    this.scheduleChartRender();
  }

  showAllSubscriptions(): void {
    this.selectedSubscriptions.set(null);
    this.scheduleChartRender();
  }

  isSubscriptionVisible(subscriptionName: string): boolean {
    const selected = this.selectedSubscriptions();
    if (selected === null) {
      return true;
    }

    return selected.includes(subscriptionName);
  }

  toggleSubscriptionVisibility(subscriptionName: string): void {
    const selected = this.selectedSubscriptions();
    if (selected === null) {
      this.selectedSubscriptions.set([subscriptionName]);
      this.scheduleChartRender();
      return;
    }

    const exists = selected.includes(subscriptionName);
    const next = exists
      ? selected.filter((name) => name !== subscriptionName)
      : [...selected, subscriptionName];

    this.selectedSubscriptions.set(next.length === 0 ? null : next);
    this.scheduleChartRender();
  }

  clearSubscriptionSelection(): void {
    this.selectedSubscriptions.set(null);
    this.scheduleChartRender();
  }

  private loadDashboard(): void {
    this.loading.set(true);
    this.errorMessage.set(null);

    forkJoin({
      monthlyTrend: this.costApiService.getMonthlyTrendAdvancedWithFallback({}),
      dailyBySubscription: this.costApiService.getDailyBySubscription({}),
    })
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (response) => {
          this.monthlyTrend.set(response.monthlyTrend);
          this.dailyBySubscription.set(response.dailyBySubscription);

          const preferredYear = this.resolvePreferredYear(response.dailyBySubscription, response.monthlyTrend);
          this.selectedYear.set(preferredYear);
          this.selectedMonthKey.set(this.findLatestMonthForYear(preferredYear));

          this.loading.set(false);
          this.scheduleChartRender();
          this.loadRankingsForSelection();
        },
        error: () => {
          this.errorMessage.set('Unable to load dashboard data. Please review API connectivity and retry.');
          this.loading.set(false);
        },
      });
  }

  private scheduleChartRender(): void {
    requestAnimationFrame(() => {
      requestAnimationFrame(() => {
        void this.renderCharts();
      });
    });
  }

  private async renderCharts(): Promise<void> {
    await this.renderAnnualLineChart();
    await this.renderMonthlyChart();
  }

  private async renderAnnualLineChart(): Promise<void> {
    if (!this.annualLineChartRef?.nativeElement) {
      if (this.renderAttempts < this.maxRenderAttempts) {
        this.renderAttempts += 1;
        this.scheduleChartRender();
      }
      return;
    }

    if (!this.echartsLib) {
      this.echartsLib = await import('echarts');
    }

    if (!this.annualLineChart) {
      this.annualLineChart = this.echartsLib.init(this.annualLineChartRef.nativeElement);
    }

    const chartData = this.annualLineChartData();
    if (chartData.monthLabels.length === 0 || chartData.series.length === 0) {
      this.annualLineChart.clear();
      return;
    }

    const textColor = this.resolveCssVar('--color-text-muted', '#5d6788');
    const splitColor = this.resolveCssVar('--color-border', '#d7deea');
    const primaryColor = this.resolveCssVar('--color-primary', '#182090');
    const accentColor = this.resolveCssVar('--color-accent', '#60b0e0');
    const natureColor = this.resolveCssVar('--color-nature', '#708880');
    const secondaryColor = this.resolveCssVar('--color-secondary', '#c0a0c8');
    const palette = [primaryColor, accentColor, natureColor, '#a4572f', '#7f5fb3'];

    const series = chartData.series.map((entry, index) => {
      const isTotal = entry.name === 'Total';
      return {
        name: entry.name,
        type: 'line',
        smooth: !isTotal,
        lineStyle: {
          width: isTotal ? 3.2 : 2,
          color: isTotal ? secondaryColor : palette[index % palette.length],
        },
        itemStyle: {
          color: isTotal ? secondaryColor : palette[index % palette.length],
        },
        symbolSize: isTotal ? 7 : 4,
        data: entry.values,
      };
    }) as NonNullable<EChartsCoreOption['series']>;

    const options: EChartsCoreOption = {
      tooltip: {
        trigger: 'axis',
        valueFormatter: (value: unknown) => this.formatCurrency(Number(value)),
      },
      legend: {
        bottom: 0,
        selectedMode: false,
        textStyle: {
          color: textColor,
        },
      },
      grid: {
        left: 36,
        right: 20,
        top: 24,
        bottom: 52,
        containLabel: true,
      },
      xAxis: {
        type: 'category',
        data: chartData.monthLabels,
        axisLabel: {
          color: textColor,
        },
      },
      yAxis: {
        type: 'value',
        axisLabel: {
          color: textColor,
          formatter: (value: number) => this.formatCurrency(value),
        },
        splitLine: {
          lineStyle: {
            color: splitColor,
          },
        },
      },
      series,
    };

    this.annualLineChart.setOption(options, true);
    this.annualLineChart.off('legendselectchanged');
    this.annualLineChart.resize();
  }

  private async renderMonthlyChart(): Promise<void> {
    if (!this.monthlySubscriptionChartRef?.nativeElement) {
      if (this.renderAttempts < this.maxRenderAttempts) {
        this.renderAttempts += 1;
        this.scheduleChartRender();
      }
      return;
    }

    this.renderAttempts = 0;

    if (!this.echartsLib) {
      this.echartsLib = await import('echarts');
    }

    if (!this.monthlySubscriptionChart) {
      this.monthlySubscriptionChart = this.echartsLib.init(this.monthlySubscriptionChartRef.nativeElement);
    }

    const chartData = this.monthlySubscriptionChartData();
    if (chartData.subscriptions.length === 0) {
      this.monthlySubscriptionChart.clear();
      return;
    }

    const prefersReducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    const textColor = this.resolveCssVar('--color-text-muted', '#5d6788');
    const splitColor = this.resolveCssVar('--color-border', '#d7deea');
    const primaryColor = this.resolveCssVar('--color-primary', '#182090');

    const options: EChartsCoreOption = {
      animationDuration: prefersReducedMotion ? 0 : 260,
      animationDurationUpdate: prefersReducedMotion ? 0 : 220,
      tooltip: {
        trigger: 'axis',
        axisPointer: { type: 'shadow' },
        valueFormatter: (value: unknown) => this.formatCurrency(Number(value)),
      },
      grid: {
        left: 170,
        right: 24,
        top: 10,
        bottom: 18,
        containLabel: true,
      },
      xAxis: {
        type: 'value',
        axisLabel: {
          color: textColor,
          formatter: (value: number) => this.formatCurrency(value),
        },
        splitLine: {
          lineStyle: {
            color: splitColor,
          },
        },
      },
      yAxis: {
        type: 'category',
        data: chartData.subscriptions,
        axisLabel: {
          color: textColor,
          width: 150,
          overflow: 'truncate',
        },
      },
      series: [
        {
          name: 'Billed cost',
          type: 'bar',
          barMaxWidth: 18,
          itemStyle: {
            color: primaryColor,
          },
          data: chartData.billed,
        },
      ],
    };

    this.monthlySubscriptionChart.setOption(options, true);
    this.monthlySubscriptionChart.resize();
  }

  private watchThemeChanges(): void {
    this.themeObserver = new MutationObserver(() => {
      this.scheduleChartRender();
    });

    this.themeObserver.observe(document.documentElement, {
      attributes: true,
      attributeFilter: ['data-theme'],
    });
  }

  private loadRankingsForSelection(): void {
    const query = this.buildRankingQuery();
    const billingPeriod = this.selectedMonthKey()?.replace('-', '');

    forkJoin({
      topResources: this.costApiService.getTopResources(query, 15),
      topVirtualMachines: this.costApiService.getTopVirtualMachines(query, 10),
      azureForecastBySubscription: billingPeriod
        ? this.costApiService.getAzureForecastBySubscriptionCached(billingPeriod, this.forecastCacheTtlHours).pipe(
            catchError(() => of([] as SubscriptionForecastCost[])),
          )
        : of([] as SubscriptionForecastCost[]),
      azureRemainingYearForecastBySubscription: this.selectedYear()
        ? this.costApiService.getAzureForecastRemainingYearBySubscriptionCached(this.selectedYear()!, this.forecastCacheTtlHours).pipe(
            catchError(() => of([] as SubscriptionForecastCost[])),
          )
        : of([] as SubscriptionForecastCost[]),
    })
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (response) => {
          this.topResources.set(response.topResources);
          this.topVirtualMachines.set(response.topVirtualMachines);
          this.azureForecastBySubscription.set(response.azureForecastBySubscription);
          this.azureRemainingYearForecastBySubscription.set(response.azureRemainingYearForecastBySubscription);
        },
        error: () => {
          this.topResources.set([]);
          this.topVirtualMachines.set([]);
          this.azureForecastBySubscription.set([]);
          this.azureRemainingYearForecastBySubscription.set([]);
        },
      });
  }

  private buildRankingQuery(): { billingPeriod?: string } {
    return {
      billingPeriod: this.selectedMonthKey()?.replace('-', '') || undefined,
    };
  }

  private filteredRowsByMonth(monthKey: string): DailySubscriptionCost[] {
    return this.dailyBySubscription().filter((item) => {
      const parsed = this.parseUsageDate(item.usageDate);
      return parsed ? this.toMonthKey(parsed) === monthKey : false;
    });
  }

  private filteredRowsByYear(year: number): DailySubscriptionCost[] {
    return this.dailyBySubscription().filter((item) => {
      const parsed = this.parseUsageDate(item.usageDate);
      return parsed ? parsed.getFullYear() === year : false;
    });
  }

  private applySubscriptionSelection(rows: DailySubscriptionCost[]): DailySubscriptionCost[] {
    const selectedSubscriptions = this.selectedSubscriptions();
    if (selectedSubscriptions === null) {
      return rows;
    }

    if (selectedSubscriptions.length === 0) {
      return [];
    }

    const selectedSet = new Set(selectedSubscriptions);
    return rows.filter((row) => {
      const subscriptionName = (row.subscriptionName ?? 'Unknown').trim() || 'Unknown';
      return selectedSet.has(subscriptionName);
    });
  }

  private offsetMonthKey(monthKey: string, monthOffset: number): string | null {
    const [yearText, monthText] = monthKey.split('-');
    const year = Number(yearText);
    const month = Number(monthText);

    if (!Number.isFinite(year) || !Number.isFinite(month) || month < 1 || month > 12) {
      return null;
    }

    const date = new Date(year, month - 1 + monthOffset, 1);
    return this.toMonthKey(date);
  }

  private resolveYearBilledWithForecast(year: number): number {
    const months = Array.from({ length: 12 }, (_, index) => `${year}-${String(index + 1).padStart(2, '0')}`);
    return months.reduce((sum, monthKey) => {
      const forecastBilled = this.resolveOfficialForecastBilledForMonth(monthKey);
      if (forecastBilled !== null) {
        return sum + forecastBilled;
      }

      const rows = this.applySubscriptionSelection(this.filteredRowsByMonth(monthKey));
      return sum + rows.reduce((innerSum, row) => innerSum + row.billedCost, 0);
    }, 0);
  }

  private resolveOfficialForecastBilledForMonth(monthKey: string): number | null {
    const billingPeriod = monthKey.replace('-', '');
    const entries = this.azureForecastBySubscription().filter((item) => item.billingPeriod === billingPeriod);
    if (entries.length === 0) {
      return null;
    }

    const selectedSubscriptions = this.selectedSubscriptions();
    if (selectedSubscriptions === null) {
      return entries.reduce((sum, item) => sum + item.forecastCost, 0);
    }

    if (selectedSubscriptions.length === 0) {
      return 0;
    }

    const selectedSet = new Set(selectedSubscriptions);
    return entries
      .filter((item) => selectedSet.has(item.subscriptionName))
      .reduce((sum, item) => sum + item.forecastCost, 0);
  }

  private resolveOfficialForecastRemainingYear(): number | null {
    const entries = this.azureRemainingYearForecastBySubscription();
    if (entries.length === 0) {
      return null;
    }

    const selectedSubscriptions = this.selectedSubscriptions();
    if (selectedSubscriptions === null) {
      return entries.reduce((sum, item) => sum + item.forecastCost, 0);
    }

    if (selectedSubscriptions.length === 0) {
      return 0;
    }

    const selectedSet = new Set(selectedSubscriptions);
    return entries
      .filter((item) => selectedSet.has(item.subscriptionName))
      .reduce((sum, item) => sum + item.forecastCost, 0);
  }

  private resolvePreferredYear(
    dailyRows: DailySubscriptionCost[],
    monthlyRows: MonthlyTrendPoint[],
  ): number | null {
    const years = new Set<number>();

    for (const row of dailyRows) {
      const parsed = this.parseUsageDate(row.usageDate);
      if (parsed) {
        years.add(parsed.getFullYear());
      }
    }

    if (years.size > 0) {
      return Array.from(years).sort((a, b) => b - a)[0] ?? null;
    }

    for (const row of monthlyRows) {
      years.add(this.parseMonthKey(row.monthStart).year);
    }

    return Array.from(years).sort((a, b) => b - a)[0] ?? null;
  }

  private findLatestMonthForYear(year: number | null): string | null {
    if (!year) {
      return null;
    }

    const monthKeys = new Set<string>();

    for (const row of this.dailyBySubscription()) {
      const parsed = this.parseUsageDate(row.usageDate);
      if (parsed && parsed.getFullYear() === year) {
        monthKeys.add(this.toMonthKey(parsed));
      }
    }

    if (monthKeys.size > 0) {
      return Array.from(monthKeys).sort((a, b) => b.localeCompare(a))[0] ?? null;
    }

    for (const row of this.monthlyTrend()) {
      const parsed = this.parseMonthKey(row.monthStart);
      if (parsed.year === year && !row.isForecast) {
        monthKeys.add(this.toMonthKey(row.monthStart));
      }
    }

    return Array.from(monthKeys).sort((a, b) => b.localeCompare(a))[0] ?? null;
  }

  private parseUsageDate(value: string): Date | null {
    if (!value) {
      return null;
    }

    const normalized = value.substring(0, 10);
    const date = new Date(`${normalized}T00:00:00`);
    return Number.isNaN(date.getTime()) ? null : date;
  }

  private parseMonthKey(value: string): { year: number; month: number } {
    const [yearText, monthText] = value.substring(0, 7).split('-');
    const year = Number(yearText);
    const month = Number(monthText);

    return {
      year: Number.isFinite(year) ? year : 0,
      month: Number.isFinite(month) ? month : 1,
    };
  }

  private toMonthKey(value: string | Date): string {
    if (typeof value === 'string') {
      return value.substring(0, 7);
    }

    const year = value.getFullYear();
    const month = String(value.getMonth() + 1).padStart(2, '0');
    return `${year}-${month}`;
  }

  private toMonthLabel(monthKey: string): string {
    const [yearText, monthText] = monthKey.split('-');
    const year = Number(yearText);
    const month = Number(monthText);
    return new Intl.DateTimeFormat('en-US', { month: 'long', year: 'numeric' }).format(new Date(year, month - 1, 1));
  }

  private toMonthShortLabel(monthKey: string): string {
    const [yearText, monthText] = monthKey.split('-');
    const year = Number(yearText);
    const month = Number(monthText);
    return new Intl.DateTimeFormat('en-US', { month: 'short' }).format(new Date(year, month - 1, 1));
  }

  private formatCurrency(value: number): string {
    return new Intl.NumberFormat('en-US', {
      style: 'currency',
      currency: 'USD',
      maximumFractionDigits: 0,
    }).format(value);
  }

  private resolveCssVar(variableName: string, fallback: string): string {
    const value = getComputedStyle(document.documentElement).getPropertyValue(variableName).trim();
    return value || fallback;
  }
}