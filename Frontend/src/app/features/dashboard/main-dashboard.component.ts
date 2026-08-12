import {
  AfterViewInit,
  ChangeDetectionStrategy,
  Component,
  DestroyRef,
  ElementRef,
  OnDestroy,
  ViewChild,
  computed,
  effect,
  inject,
  signal,
} from '@angular/core';
import { CommonModule, CurrencyPipe, DatePipe } from '@angular/common';
import { FormBuilder, ReactiveFormsModule } from '@angular/forms';
import { forkJoin } from 'rxjs';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import type { ECharts, EChartsCoreOption } from 'echarts';
import { CostApiService } from '../../core/services/cost-api.service';
import {
  CostQueryParameters,
  DailySubscriptionCost,
  MonthlyTrendPoint,
  TopResourceCost,
  TopVirtualMachineCost,
} from '../../core/models/cost.models';

@Component({
  selector: 'app-main-dashboard',
  standalone: true,
  imports: [CommonModule, ReactiveFormsModule, CurrencyPipe, DatePipe],
  templateUrl: './main-dashboard.component.html',
  styleUrl: './main-dashboard.component.css',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class MainDashboardComponent implements AfterViewInit, OnDestroy {
  @ViewChild('trendChart', { static: false })
  private trendChartRef?: ElementRef<HTMLDivElement>;

  private readonly formBuilder = inject(FormBuilder);
  private readonly costApiService = inject(CostApiService);
  private readonly destroyRef = inject(DestroyRef);

  private echartsLib?: typeof import('echarts');
  private trendChart?: ECharts;
  private readonly monthStartByIndex = new Map<number, string>();
  private themeObserver?: MutationObserver;

  readonly loading = signal(false);
  readonly errorMessage = signal<string | null>(null);
  readonly selectedDrilldownMonth = signal<string | null>(null);

  readonly monthlyTrend = signal<MonthlyTrendPoint[]>([]);
  readonly dailyBySubscription = signal<DailySubscriptionCost[]>([]);
  readonly topResources = signal<TopResourceCost[]>([]);
  readonly topVirtualMachines = signal<TopVirtualMachineCost[]>([]);

  readonly filterForm = this.formBuilder.nonNullable.group({
    startDate: [''],
    endDate: [''],
    subscriptionName: [''],
    billingPeriod: [''],
    resourceType: [''],
  });

  readonly totalBilledCost = computed(() =>
    this.monthlyTrend()
      .filter((item) => !item.isForecast)
      .reduce((sum, item) => sum + item.billedCost, 0),
  );

  readonly totalEffectiveCost = computed(() =>
    this.monthlyTrend()
      .filter((item) => !item.isForecast)
      .reduce((sum, item) => sum + item.effectiveCost, 0),
  );

  readonly nextForecast = computed(() => this.monthlyTrend().find((item) => item.isForecast)?.billedCost ?? 0);

  readonly availableSubscriptions = computed(() => {
    const unique = new Set(
      this.dailyBySubscription()
        .map((item) => item.subscriptionName)
        .filter((value): value is string => Boolean(value)),
    );
    return Array.from(unique).sort((a, b) => a.localeCompare(b));
  });

  readonly topResourceType = computed(() => this.topResources()[0]?.resourceType ?? 'n/a');

  readonly filteredDailyBySubscription = computed(() => {
    const selectedMonth = this.selectedDrilldownMonth();
    const rows = this.dailyBySubscription();

    if (!selectedMonth) {
      return rows;
    }

    return rows.filter((item) => item.usageDate.startsWith(selectedMonth));
  });

  constructor() {
    effect(() => {
      const data = this.monthlyTrend();
      if (data.length > 0) {
        this.renderTrendChart();
      }
    });

    effect(() => {
      this.selectedDrilldownMonth();
      this.renderTrendChart();
    });

    this.loadDashboard();
  }

  ngAfterViewInit(): void {
    this.watchThemeChanges();
    this.renderTrendChart();
  }

  ngOnDestroy(): void {
    this.themeObserver?.disconnect();
    this.trendChart?.dispose();
  }

  applyFilters(): void {
    this.loadDashboard();
  }

  clearFilters(): void {
    this.filterForm.reset({
      startDate: '',
      endDate: '',
      subscriptionName: '',
      billingPeriod: '',
      resourceType: '',
    });
    this.loadDashboard();
  }

  clearDrilldown(): void {
    this.selectedDrilldownMonth.set(null);
  }

  private loadDashboard(): void {
    this.loading.set(true);
    this.errorMessage.set(null);

    const query = this.buildQuery();

    forkJoin({
      monthlyTrend: this.costApiService.getMonthlyTrendAdvancedWithFallback(query),
      dailyBySubscription: this.costApiService.getDailyBySubscription(query),
      topResources: this.costApiService.getTopResources(query, 15),
      topVirtualMachines: this.costApiService.getTopVirtualMachines(query, 10),
    })
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (response) => {
          this.monthlyTrend.set(response.monthlyTrend);
          this.dailyBySubscription.set(response.dailyBySubscription);
          this.topResources.set(response.topResources);
          this.topVirtualMachines.set(response.topVirtualMachines);
          this.selectedDrilldownMonth.set(null);
          this.loading.set(false);
          this.renderTrendChart();
        },
        error: () => {
          this.errorMessage.set('Unable to load dashboard data. Please review API connectivity and retry.');
          this.loading.set(false);
        },
      });
  }

  private buildQuery(): CostQueryParameters {
    const formValue = this.filterForm.getRawValue();

    return {
      startDate: formValue.startDate || undefined,
      endDate: formValue.endDate || undefined,
      subscriptionName: formValue.subscriptionName || undefined,
      billingPeriod: formValue.billingPeriod || undefined,
      resourceType: formValue.resourceType || undefined,
    };
  }

  private async renderTrendChart(): Promise<void> {
    if (!this.trendChartRef?.nativeElement) {
      return;
    }

    if (!this.echartsLib) {
      this.echartsLib = await import('echarts');
    }

    if (!this.trendChart) {
      this.trendChart = this.echartsLib.init(this.trendChartRef.nativeElement);
    }

    const items = this.monthlyTrend();
    if (items.length === 0) {
      this.trendChart.clear();
      return;
    }

    const prefersReducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    const textColor = this.resolveCssVar('--color-text-muted', '#5d6788');
    const splitColor = this.resolveCssVar('--color-border', '#d7deea');
    const primaryColor = this.resolveCssVar('--color-primary', '#182090');
    const natureColor = this.resolveCssVar('--color-nature', '#708880');
    const secondaryColor = this.resolveCssVar('--color-secondary', '#c0a0c8');

    const labels = items.map((item) => item.monthStart);
    const selectedMonth = this.selectedDrilldownMonth();
    const selectedIndex = selectedMonth
      ? items.findIndex((item) => !item.isForecast && item.monthStart.startsWith(selectedMonth))
      : -1;

    const billedSeries = items.map((item, index) => ({
      value: item.billedCost,
      symbolSize: index === selectedIndex ? 10 : 6,
      itemStyle: {
        color: index === selectedIndex ? secondaryColor : primaryColor,
        borderColor: index === selectedIndex ? primaryColor : 'transparent',
        borderWidth: index === selectedIndex ? 2 : 0,
      },
      emphasis: {
        scale: prefersReducedMotion ? 1 : 1.06,
      },
    }));
    const averageSeries = items.map((item) => item.averageBilledCost);

    this.monthStartByIndex.clear();
    labels.forEach((label, index) => {
      this.monthStartByIndex.set(index, label.substring(0, 7));
    });

    const options: EChartsCoreOption = {
      animationDuration: prefersReducedMotion ? 0 : 320,
      animationDurationUpdate: prefersReducedMotion ? 0 : 260,
      animationEasing: 'cubicOut',
      animationEasingUpdate: 'cubicOut',
      graphic: selectedIndex >= 0
        ? [
            {
              type: 'text',
              right: 24,
              top: 6,
              style: {
                text: 'Selected month',
                fill: secondaryColor,
                font: '600 12px Arial',
              },
            },
          ]
        : [],
      tooltip: {
        trigger: 'axis',
      },
      grid: {
        left: 24,
        right: 24,
        top: 24,
        bottom: 24,
        containLabel: true,
      },
      xAxis: {
        type: 'category',
        data: labels,
        axisLabel: {
          color: textColor,
          formatter: (value: string, index: number) => {
            if (index === selectedIndex) {
              return `{selected|${value}}`;
            }

            return `{default|${value}}`;
          },
          rich: {
            default: {
              color: textColor,
              fontWeight: 500,
            },
            selected: {
              color: secondaryColor,
              fontWeight: 700,
              backgroundColor: 'rgba(192, 160, 200, 0.18)',
              padding: [3, 6],
              borderRadius: 6,
            },
          },
        },
      },
      yAxis: {
        type: 'value',
        axisLabel: {
          color: textColor,
        },
        splitLine: {
          lineStyle: {
            color: splitColor,
          },
        },
      },
      legend: {
        top: 0,
      },
      series: [
        {
          name: 'Billed Cost',
          type: 'line',
          smooth: true,
          data: billedSeries,
          lineStyle: {
            width: 3,
            color: primaryColor,
          },
          itemStyle: { color: primaryColor },
          markArea: selectedIndex >= 0
            ? {
                silent: true,
                itemStyle: {
                  color: 'rgba(192, 160, 200, 0.20)',
                },
                data: [
                  [
                    { xAxis: selectedIndex - 0.5 },
                    { xAxis: selectedIndex + 0.5 },
                  ],
                ],
              }
            : undefined,
          markPoint: {
            data: items
              .map((item, index) => ({ item, index }))
              .filter((entry) => entry.item.isForecast)
              .map((entry) => ({
                name: 'Forecast',
                value: entry.item.billedCost,
                xAxis: entry.index,
                yAxis: entry.item.billedCost,
                itemStyle: {
                  color: secondaryColor,
                },
              })),
          },
        },
        {
          name: 'Average',
          type: 'line',
          smooth: false,
          data: averageSeries,
          lineStyle: {
            width: 2,
            type: 'dashed',
            color: natureColor,
          },
          itemStyle: {
            color: natureColor,
          },
        },
      ],
    };

    this.trendChart.off('click');
    this.trendChart.on('click', (params) => {
      const index = typeof params.dataIndex === 'number' ? params.dataIndex : null;
      if (index === null) {
        return;
      }

      const monthStart = this.monthStartByIndex.get(index);
      const point = items[index];
      if (!monthStart || !point || point.isForecast) {
        return;
      }

      this.selectedDrilldownMonth.set(monthStart);
    });

    this.trendChart.setOption(options, true);
    this.trendChart.resize();
  }

  private watchThemeChanges(): void {
    this.themeObserver = new MutationObserver(() => {
      this.renderTrendChart();
    });

    this.themeObserver.observe(document.documentElement, {
      attributes: true,
      attributeFilter: ['data-theme'],
    });
  }

  private resolveCssVar(variableName: string, fallback: string): string {
    const value = getComputedStyle(document.documentElement).getPropertyValue(variableName).trim();
    return value || fallback;
  }
}
