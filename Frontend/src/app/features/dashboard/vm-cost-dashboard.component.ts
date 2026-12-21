import {
  ChangeDetectionStrategy,
  Component,
  DestroyRef,
  ElementRef,
  HostListener,
  computed,
  effect,
  inject,
  signal,
  untracked,
  viewChild,
  WritableSignal,
} from '@angular/core';
import { formatDate } from '@angular/common';
import { HttpErrorResponse } from '@angular/common/http';
import { Observable, Subscription } from 'rxjs';
import type { ECharts, EChartsCoreOption } from 'echarts';
import { VmCostApiService } from '../../core/services/vm-cost-api.service';
import { FiltersService } from '../../core/services/filters.service';
import {
  CsvDownload,
  SortDirection,
  VmCostAmountKey,
  VmCostCategory,
  VmCostHistoryPoint,
  VmCostPage,
  VmCostPerVmQuery,
  VmCostPeriod,
  VmCostSortKey,
  VmCostSummary,
  VmCostTrendPoint,
} from '../../core/models/vm-cost.models';

interface TextColumn {
  readonly key: Extract<VmCostSortKey, 'vmName' | 'subscriptionName' | 'resourceGroup' | 'application' | 'env' | 'size'>;
  readonly label: string;
}

interface AmountColumn {
  readonly key: VmCostAmountKey;
  readonly label: string;
  /** Present only for the allocation-rule categories (not measured cost per VM). */
  readonly ruleHint: string | null;
  readonly isTotal: boolean;
}

interface TrendFamily {
  readonly label: string;
  readonly pattern: RegExp;
}

interface SelectOption {
  readonly label: string;
  readonly value: string;
}

interface SelectedVm {
  readonly vmResourceId: string;
  readonly vmName: string;
}

type ChartKey = 'category' | 'trend' | 'history';

const PAGE_SIZE = 50;
const SEARCH_DEBOUNCE_MS = 350;
const DIFFERENCE_TOLERANCE = 0.01;
const MONTH_NAMES = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'] as const;

const RULE_HINT_PROTECTED_INSTANCE = 'Custo do vault dividido igualmente entre as VMs protegidas';
const RULE_HINT_BACKUP_STORAGE = 'Proporcional ao GB de disco provisionado da VM';
const RULE_HINT_ASR_LICENSE = 'Dividido igualmente entre as VMs replicadas';
const RULE_HINT_GENERIC = 'Rateio por critério: o total da categoria é exato; a divisão entre as VMs segue uma regra';

const TEXT_COLUMNS: readonly TextColumn[] = [
  { key: 'vmName', label: 'VM' },
  { key: 'subscriptionName', label: 'Subscription' },
  { key: 'resourceGroup', label: 'Resource group' },
  { key: 'application', label: 'Application' },
  { key: 'env', label: 'Env' },
  { key: 'size', label: 'Size' },
];

const AMOUNT_COLUMNS: readonly AmountColumn[] = [
  { key: 'computePayg', label: 'Compute (PAYG)', ruleHint: null, isTotal: false },
  { key: 'reservationAmortized', label: 'Reservation (amortized)', ruleHint: null, isTotal: false },
  { key: 'osLicense', label: 'OS License', ruleHint: null, isTotal: false },
  { key: 'disks', label: 'Disks', ruleHint: null, isTotal: false },
  { key: 'publicIp', label: 'Public IP', ruleHint: null, isTotal: false },
  { key: 'networkVm', label: 'Network (VM)', ruleHint: null, isTotal: false },
  { key: 'backupProtectedInstance', label: 'Backup - protected instance', ruleHint: RULE_HINT_PROTECTED_INSTANCE, isTotal: false },
  { key: 'backupStorage', label: 'Backup - storage', ruleHint: RULE_HINT_BACKUP_STORAGE, isTotal: false },
  { key: 'backupRestorePoints', label: 'Backup - restore points', ruleHint: null, isTotal: false },
  { key: 'asrReplicaDisks', label: 'ASR - replica disks', ruleHint: null, isTotal: false },
  { key: 'asrVaultLicense', label: 'ASR - vault license', ruleHint: RULE_HINT_ASR_LICENSE, isTotal: false },
  { key: 'vmTotal', label: 'VM Total', ruleHint: null, isTotal: true },
  { key: 'totalExclAsr', label: 'Total excl. ASR', ruleHint: null, isTotal: true },
];

/**
 * The trend chart stacks category families instead of 11 separate series so every stack
 * keeps a distinguishable color. The tooltip still lists the exact value of each family.
 */
const TREND_FAMILIES: readonly TrendFamily[] = [
  { label: 'Compute (PAYG)', pattern: /^compute/i },
  { label: 'Reservation (amortized)', pattern: /^reservation/i },
  { label: 'OS License', pattern: /^os\s*licen/i },
  { label: 'Disks', pattern: /^disk/i },
  { label: 'Network (Public IP + VM)', pattern: /^(public\s*ip|network)/i },
  { label: 'Backup', pattern: /^backup/i },
  { label: 'ASR', pattern: /^asr/i },
];
const TREND_OTHER_LABEL = 'Other';

/** Validated categorical slots (light / dark), assigned in fixed order. */
const SERIES_LIGHT = ['#257de0', '#f47230', '#00b894', '#f2a600', '#ee7fac', '#008a17', '#6a4ce2', '#ec4647'] as const;
const SERIES_DARK = ['#338ced', '#e76624', '#00a888', '#d28e05', '#e24d8b', '#0aac23', '#9887ef', '#eb6263'] as const;

const usdFormatter = new Intl.NumberFormat('en-US', {
  style: 'currency',
  currency: 'USD',
  minimumFractionDigits: 2,
  maximumFractionDigits: 2,
});

const percentFormatter = new Intl.NumberFormat('en-US', {
  style: 'percent',
  minimumFractionDigits: 1,
  maximumFractionDigits: 1,
});

@Component({
  selector: 'app-vm-cost-dashboard',
  standalone: true,
  imports: [],
  templateUrl: './vm-cost-dashboard.component.html',
  styleUrl: './vm-cost-dashboard.component.css',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class VmCostDashboardComponent {
  private readonly vmCostApi = inject(VmCostApiService);
  private readonly filters = inject(FiltersService);
  private readonly destroyRef = inject(DestroyRef);

  readonly textColumns = TEXT_COLUMNS;
  readonly amountColumns = AMOUNT_COLUMNS;
  readonly pageSize = PAGE_SIZE;

  // Period selection -----------------------------------------------------------------------
  readonly periods = signal<VmCostPeriod[]>([]);
  readonly periodsLoading = signal(true);
  readonly periodsError = signal<string | null>(null);
  readonly selectedPeriod = signal<string>('');
  readonly showingFallbackNote = signal(false);

  readonly periodOptions = computed<SelectOption[]>(() =>
    this.periods().map((period) => ({ value: period.billingPeriod, label: this.periodLabel(period.billingPeriod) })),
  );

  // Summary ---------------------------------------------------------------------------------
  readonly summary = signal<VmCostSummary | null>(null);
  readonly summaryLoading = signal(false);
  readonly summaryError = signal<string | null>(null);
  readonly summaryExporting = signal(false);
  readonly summaryExportError = signal<string | null>(null);

  readonly differenceOk = computed(() => {
    const totals = this.summary()?.totals;
    return totals ? Math.abs(totals.difference) <= DIFFERENCE_TOLERANCE : true;
  });
  readonly hasAllocationRuleCategory = computed(() =>
    (this.summary()?.categories ?? []).some((category) => category.basis === 'AllocationRule'),
  );
  readonly unallocatedReasonTotal = computed(() =>
    (this.summary()?.unallocatedByReason ?? []).reduce((sum, row) => sum + row.cost, 0),
  );

  // Cost_per_VM table ---------------------------------------------------------------------
  readonly subscriptionFilter = signal<string>(this.filters.subscription() ?? '');
  readonly applicationFilter = signal('');
  readonly envFilter = signal('');
  readonly searchDraft = signal('');
  readonly searchTerm = signal('');
  readonly sortBy = signal<VmCostSortKey>('vmTotal');
  readonly sortDir = signal<SortDirection>('desc');
  readonly skip = signal(0);

  readonly page = signal<VmCostPage | null>(null);
  readonly pageLoading = signal(false);
  readonly pageError = signal<string | null>(null);
  readonly perVmExporting = signal(false);
  readonly perVmExportError = signal<string | null>(null);

  readonly perVmQuery = computed<VmCostPerVmQuery | null>(() => {
    const billingPeriod = this.selectedPeriod();
    if (!billingPeriod) {
      return null;
    }

    return {
      billingPeriod,
      subscriptionName: this.subscriptionFilter() || undefined,
      application: this.applicationFilter() || undefined,
      env: this.envFilter() || undefined,
      search: this.searchTerm() || undefined,
      sortBy: this.sortBy(),
      sortDir: this.sortDir(),
      skip: this.skip(),
      take: PAGE_SIZE,
    };
  });

  readonly subscriptionOptions = computed(() =>
    this.withSelected(this.page()?.filterOptions.subscriptions ?? [], this.subscriptionFilter()),
  );
  readonly applicationOptions = computed(() =>
    this.withSelected(this.page()?.filterOptions.applications ?? [], this.applicationFilter()),
  );
  readonly envOptions = computed(() => this.withSelected(this.page()?.filterOptions.envs ?? [], this.envFilter()));

  readonly hasActiveFilters = computed(
    () => !!(this.subscriptionFilter() || this.applicationFilter() || this.envFilter() || this.searchTerm()),
  );

  readonly pageRange = computed(() => {
    const total = this.page()?.totalCount ?? 0;
    if (total === 0) {
      return { from: 0, to: 0, total };
    }
    const from = this.skip() + 1;
    return { from, to: Math.min(this.skip() + PAGE_SIZE, total), total };
  });
  readonly canGoPrevious = computed(() => this.skip() > 0);
  readonly canGoNext = computed(() => this.skip() + PAGE_SIZE < (this.page()?.totalCount ?? 0));

  // VM history dialog ----------------------------------------------------------------------
  readonly selectedVm = signal<SelectedVm | null>(null);
  readonly history = signal<VmCostHistoryPoint[]>([]);
  readonly historyLoading = signal(false);
  readonly historyError = signal<string | null>(null);

  // Chart hosts --------------------------------------------------------------------------
  private readonly categoryChartRef = viewChild<ElementRef<HTMLDivElement>>('categoryChart');
  private readonly trendChartRef = viewChild<ElementRef<HTMLDivElement>>('trendChart');
  private readonly historyChartRef = viewChild<ElementRef<HTMLDivElement>>('historyChart');
  private readonly historyDialogRef = viewChild<ElementRef<HTMLDialogElement>>('historyDialog');

  private readonly themeVersion = signal(0);
  private echartsLib?: typeof import('echarts');
  private readonly charts = new Map<ChartKey, ECharts>();
  private readonly renderFrames = new Map<ChartKey, number>();

  private summarySubscription?: Subscription;
  private pageSubscription?: Subscription;
  private historySubscription?: Subscription;
  private searchTimer: ReturnType<typeof setTimeout> | null = null;
  private historyTrigger: HTMLElement | null = null;
  private themeObserver?: MutationObserver;

  constructor() {
    this.loadPeriods();
    this.observeTheme();

    effect(() => {
      const billingPeriod = this.selectedPeriod();
      if (billingPeriod) {
        untracked(() => this.loadSummary(billingPeriod));
      }
    });

    effect(() => {
      const query = this.perVmQuery();
      if (query) {
        untracked(() => this.loadPage(query));
      }
    });

    effect(() => {
      const host = this.categoryChartRef()?.nativeElement;
      const summary = this.summary();
      this.themeVersion();
      if (host && summary) {
        untracked(() => this.scheduleRender('category', host, () => this.buildCategoryOption(summary.categories)));
      }
    });

    effect(() => {
      const host = this.trendChartRef()?.nativeElement;
      const summary = this.summary();
      this.themeVersion();
      if (host && summary) {
        untracked(() => this.scheduleRender('trend', host, () => this.buildTrendOption(summary.trend)));
      }
    });

    effect(() => {
      const host = this.historyChartRef()?.nativeElement;
      const points = this.history();
      const vm = this.selectedVm();
      this.themeVersion();
      if (host && vm && points.length > 0) {
        untracked(() => this.scheduleRender('history', host, () => this.buildHistoryOption(points)));
      }
    });

    this.destroyRef.onDestroy(() => this.teardown());
  }

  @HostListener('window:resize')
  onWindowResize(): void {
    this.charts.forEach((chart) => chart.resize());
  }

  // Period ----------------------------------------------------------------------------------
  onPeriodChange(value: string): void {
    this.showingFallbackNote.set(false);
    this.skip.set(0);
    this.selectedPeriod.set(value);
  }

  retryPeriods(): void {
    this.loadPeriods();
  }

  retrySummary(): void {
    const billingPeriod = this.selectedPeriod();
    if (billingPeriod) {
      this.loadSummary(billingPeriod);
    }
  }

  retryPage(): void {
    const query = this.perVmQuery();
    if (query) {
      this.loadPage(query);
    }
  }

  // Table filters -----------------------------------------------------------------------
  onSubscriptionChange(value: string): void {
    this.skip.set(0);
    this.subscriptionFilter.set(value);
  }

  onApplicationChange(value: string): void {
    this.skip.set(0);
    this.applicationFilter.set(value);
  }

  onEnvChange(value: string): void {
    this.skip.set(0);
    this.envFilter.set(value);
  }

  onSearchInput(value: string): void {
    this.searchDraft.set(value);
    this.clearSearchTimer();
    this.searchTimer = setTimeout(() => {
      this.searchTimer = null;
      this.applySearch(value);
    }, SEARCH_DEBOUNCE_MS);
  }

  onSearchSubmit(event: Event): void {
    event.preventDefault();
    this.clearSearchTimer();
    this.applySearch(this.searchDraft());
  }

  clearFilters(): void {
    this.clearSearchTimer();
    this.searchDraft.set('');
    this.searchTerm.set('');
    this.subscriptionFilter.set('');
    this.applicationFilter.set('');
    this.envFilter.set('');
    this.skip.set(0);
  }

  onSort(key: VmCostSortKey): void {
    if (this.sortBy() === key) {
      this.sortDir.set(this.sortDir() === 'asc' ? 'desc' : 'asc');
    } else {
      this.sortBy.set(key);
      this.sortDir.set(this.isAmountKey(key) ? 'desc' : 'asc');
    }
    this.skip.set(0);
  }

  ariaSort(key: VmCostSortKey): 'ascending' | 'descending' | 'none' {
    if (this.sortBy() !== key) {
      return 'none';
    }
    return this.sortDir() === 'asc' ? 'ascending' : 'descending';
  }

  sortIndicator(key: VmCostSortKey): string {
    if (this.sortBy() !== key) {
      return '↕';
    }
    return this.sortDir() === 'asc' ? '▲' : '▼';
  }

  previousPage(): void {
    if (this.canGoPrevious()) {
      this.skip.set(Math.max(0, this.skip() - PAGE_SIZE));
    }
  }

  nextPage(): void {
    if (this.canGoNext()) {
      this.skip.set(this.skip() + PAGE_SIZE);
    }
  }

  // Exports ---------------------------------------------------------------------------
  exportSummaryCsv(): void {
    const billingPeriod = this.selectedPeriod();
    if (!billingPeriod || this.summaryExporting()) {
      return;
    }

    this.runDownload(
      this.vmCostApi.downloadSummaryCsv(billingPeriod),
      this.summaryExporting,
      this.summaryExportError,
    );
  }

  exportPerVmCsv(): void {
    const query = this.perVmQuery();
    if (!query || this.perVmExporting()) {
      return;
    }

    this.runDownload(this.vmCostApi.downloadPerVmCsv(query), this.perVmExporting, this.perVmExportError);
  }

  // VM history -------------------------------------------------------------------------
  openHistory(vmResourceId: string, vmName: string, event: Event): void {
    this.historyTrigger = event.currentTarget instanceof HTMLElement ? event.currentTarget : null;
    this.selectedVm.set({ vmResourceId, vmName });
    this.history.set([]);
    this.historyError.set(null);
    this.historyLoading.set(true);

    const dialog = this.historyDialogRef()?.nativeElement;
    if (dialog && !dialog.open) {
      dialog.showModal();
    }

    this.historySubscription?.unsubscribe();
    this.historySubscription = this.vmCostApi.getVmHistory(vmResourceId).subscribe({
      next: (points) => {
        this.history.set(points);
        this.historyLoading.set(false);
      },
      error: (error: unknown) => {
        this.historyError.set(this.describeError(error, 'Não foi possível carregar o histórico desta VM.'));
        this.historyLoading.set(false);
      },
    });
  }

  closeHistory(): void {
    this.historyDialogRef()?.nativeElement.close();
  }

  /** Handles both the close button and the native Escape key. */
  onHistoryDialogClosed(): void {
    this.historySubscription?.unsubscribe();
    this.disposeChart('history');
    this.selectedVm.set(null);
    this.history.set([]);
    this.historyLoading.set(false);
    this.historyError.set(null);

    const trigger = this.historyTrigger;
    this.historyTrigger = null;
    if (trigger?.isConnected) {
      trigger.focus();
    }
  }

  onHistoryBackdropClick(event: MouseEvent): void {
    if (event.target === this.historyDialogRef()?.nativeElement) {
      this.closeHistory();
    }
  }

  // Formatting helpers ---------------------------------------------------------------
  usd(value: number | null | undefined): string {
    return usdFormatter.format(value ?? 0);
  }

  percent(value: number | null | undefined): string {
    return percentFormatter.format(value ?? 0);
  }

  text(value: string | null | undefined): string {
    return value && value.trim().length > 0 ? value : '—';
  }

  periodLabel(billingPeriod: string): string {
    const year = billingPeriod.slice(0, 4);
    const monthIndex = Number(billingPeriod.slice(4, 6)) - 1;
    const month = MONTH_NAMES[monthIndex];
    return month ? `${month} ${year}` : billingPeriod;
  }

  /** Formats a date-only value (yyyy-MM-dd) without timezone shifting. */
  dateOnly(value: string | null | undefined): string {
    if (!value) {
      return '—';
    }
    const match = /^(\d{4})-(\d{2})-(\d{2})/.exec(value);
    return match ? `${match[3]}/${match[2]}/${match[1]}` : value;
  }

  dateTime(value: string | null | undefined): string {
    if (!value) {
      return '—';
    }
    try {
      return formatDate(value, 'dd/MM/yyyy HH:mm', 'en-US');
    } catch {
      return value;
    }
  }

  snapshotLabel(from: string | null, to: string | null): string {
    if (!from) {
      return '—';
    }
    return to && to !== from ? `${this.dateOnly(from)} a ${this.dateOnly(to)}` : this.dateOnly(from);
  }

  ruleHintForCategory(category: VmCostCategory): string | null {
    if (category.basis !== 'AllocationRule') {
      return null;
    }
    return this.ruleHintByName(category.category);
  }

  basisLabel(category: VmCostCategory): string {
    switch (category.basis) {
      case 'Direct':
        return 'Direto';
      case 'UsageBased':
        return 'Por uso medido';
      case 'AllocationRule':
        return 'Rateio por critério';
    }
  }

  // Data loading ---------------------------------------------------------------------
  private loadPeriods(): void {
    this.periodsLoading.set(true);
    this.periodsError.set(null);

    this.vmCostApi.getPeriods().subscribe({
      next: (periods) => {
        const ordered = [...periods].sort((a, b) => b.billingPeriod.localeCompare(a.billingPeriod));
        this.periods.set(ordered);
        this.periodsLoading.set(false);
        this.selectInitialPeriod(ordered);
      },
      error: (error: unknown) => {
        this.periods.set([]);
        this.periodsError.set(this.describeError(error, 'Não foi possível carregar os meses consolidados.'));
        this.periodsLoading.set(false);
      },
    });
  }

  /**
   * Uses the global month filter only when it points to a published period. The global filter
   * starts at the current month, which is never published, so the fallback is the latest one.
   * The global FiltersService is read only; it is never written from this screen.
   */
  private selectInitialPeriod(periods: VmCostPeriod[]): void {
    if (periods.length === 0) {
      this.selectedPeriod.set('');
      return;
    }

    const globalPeriod = (this.filters.monthKey() ?? '').replace('-', '');
    const match = periods.find((period) => period.billingPeriod === globalPeriod);

    this.showingFallbackNote.set(!match);
    this.selectedPeriod.set(match ? match.billingPeriod : periods[0].billingPeriod);
  }

  private loadSummary(billingPeriod: string): void {
    this.summarySubscription?.unsubscribe();
    this.summaryLoading.set(true);
    this.summaryError.set(null);
    this.summaryExportError.set(null);

    this.summarySubscription = this.vmCostApi.getSummary(billingPeriod).subscribe({
      next: (summary) => {
        this.summary.set(summary);
        this.summaryLoading.set(false);
      },
      error: (error: unknown) => {
        this.summary.set(null);
        this.disposeChart('category');
        this.disposeChart('trend');
        this.summaryError.set(this.describeError(error, 'Não foi possível carregar o resumo do mês.'));
        this.summaryLoading.set(false);
      },
    });
  }

  private loadPage(query: VmCostPerVmQuery): void {
    this.pageSubscription?.unsubscribe();
    this.pageLoading.set(true);
    this.pageError.set(null);
    this.perVmExportError.set(null);

    this.pageSubscription = this.vmCostApi.getPerVm(query).subscribe({
      next: (page) => {
        this.page.set(page);
        this.pageLoading.set(false);
      },
      error: (error: unknown) => {
        this.page.set(null);
        this.pageError.set(this.describeError(error, 'Não foi possível carregar o custo por VM.'));
        this.pageLoading.set(false);
      },
    });
  }

  private runDownload(
    source: Observable<CsvDownload>,
    busy: WritableSignal<boolean>,
    errorTarget: WritableSignal<string | null>,
  ): void {
    busy.set(true);
    errorTarget.set(null);

    source.subscribe({
      next: (download) => {
        this.saveFile(download);
        busy.set(false);
      },
      error: (error: unknown) => {
        errorTarget.set(this.describeError(error, 'Não foi possível exportar o CSV.'));
        busy.set(false);
      },
    });
  }

  private saveFile(download: CsvDownload): void {
    const url = URL.createObjectURL(download.blob);
    const anchor = document.createElement('a');
    anchor.href = url;
    anchor.download = download.fileName;
    anchor.rel = 'noopener';
    document.body.appendChild(anchor);
    anchor.click();
    anchor.remove();
    setTimeout(() => URL.revokeObjectURL(url), 0);
  }

  private describeError(error: unknown, fallback: string): string {
    if (error instanceof HttpErrorResponse && error.status === 404) {
      return 'Mês não publicado: somente meses consolidados podem ser exibidos.';
    }
    return fallback;
  }

  private applySearch(value: string): void {
    const term = value.trim();
    if (term === this.searchTerm()) {
      return;
    }
    this.skip.set(0);
    this.searchTerm.set(term);
  }

  private clearSearchTimer(): void {
    if (this.searchTimer !== null) {
      clearTimeout(this.searchTimer);
      this.searchTimer = null;
    }
  }

  private withSelected(options: string[], selected: string): string[] {
    return selected && !options.includes(selected) ? [selected, ...options] : options;
  }

  private isAmountKey(key: VmCostSortKey): boolean {
    return AMOUNT_COLUMNS.some((column) => column.key === key);
  }

  private ruleHintByName(category: string): string {
    const normalized = category.trim().toLowerCase();
    const column = AMOUNT_COLUMNS.find((candidate) => candidate.label.toLowerCase() === normalized);
    return column?.ruleHint ?? RULE_HINT_GENERIC;
  }

  // Charts -------------------------------------------------------------------------------
  private scheduleRender(key: ChartKey, host: HTMLDivElement, buildOption: () => EChartsCoreOption, attempt = 0): void {
    const pending = this.renderFrames.get(key);
    if (pending !== undefined) {
      cancelAnimationFrame(pending);
    }

    const frame = requestAnimationFrame(() => {
      this.renderFrames.delete(key);
      if (!host.isConnected) {
        return;
      }
      if ((host.clientWidth === 0 || host.clientHeight === 0) && attempt < 30) {
        this.scheduleRender(key, host, buildOption, attempt + 1);
        return;
      }
      void this.renderChart(key, host, buildOption);
    });
    this.renderFrames.set(key, frame);
  }

  private async renderChart(key: ChartKey, host: HTMLDivElement, buildOption: () => EChartsCoreOption): Promise<void> {
    try {
      this.echartsLib ??= await import('echarts');

      let chart = this.charts.get(key);
      if (chart && (chart.isDisposed() || chart.getDom() !== host)) {
        chart.dispose();
        chart = undefined;
      }
      if (!chart) {
        chart = this.echartsLib.getInstanceByDom(host) ?? this.echartsLib.init(host);
        this.charts.set(key, chart);
      }

      chart.setOption(buildOption(), true);
      chart.resize();
    } catch (error: unknown) {
      console.error('VM cost chart render failed', error);
    }
  }

  private disposeChart(key: ChartKey): void {
    const frame = this.renderFrames.get(key);
    if (frame !== undefined) {
      cancelAnimationFrame(frame);
      this.renderFrames.delete(key);
    }
    this.charts.get(key)?.dispose();
    this.charts.delete(key);
  }

  private chartTheme(): { dark: boolean; text: string; muted: string; border: string; panel: string; series: readonly string[] } {
    const root = document.documentElement;
    const styles = getComputedStyle(root);
    const read = (name: string, fallback: string): string => styles.getPropertyValue(name).trim() || fallback;
    const dark = root.getAttribute('data-theme') === 'dark';

    return {
      dark,
      text: read('--color-text-primary', '#1b2242'),
      muted: read('--color-text-muted', '#566388'),
      border: read('--color-border', '#d2d8e8'),
      panel: read('--color-panel', '#ffffff'),
      series: dark ? SERIES_DARK : SERIES_LIGHT,
    };
  }

  private tooltipBase(theme: ReturnType<VmCostDashboardComponent['chartTheme']>): Record<string, unknown> {
    return {
      backgroundColor: theme.panel,
      borderColor: theme.border,
      textStyle: { color: theme.text, fontSize: 12 },
      confine: true,
    };
  }

  private buildCategoryOption(categories: VmCostCategory[]): EChartsCoreOption {
    const theme = this.chartTheme();
    const barColor = theme.series[0];
    const decalColor = theme.dark ? 'rgba(15, 19, 37, 0.55)' : 'rgba(255, 255, 255, 0.75)';

    const data = categories.map((category) => {
      const isRule = category.basis === 'AllocationRule';
      return {
        value: category.cost,
        name: category.category,
        itemStyle: isRule
          ? {
              color: barColor,
              opacity: 0.6,
              borderRadius: [0, 4, 4, 0],
              decal: {
                symbol: 'rect',
                symbolSize: 1,
                dashArrayX: [1, 0],
                dashArrayY: [2, 5],
                rotation: Math.PI / 4,
                color: decalColor,
              },
            }
          : { color: barColor, borderRadius: [0, 4, 4, 0] },
      };
    });

    return {
      aria: { enabled: true },
      animation: false,
      tooltip: {
        ...this.tooltipBase(theme),
        trigger: 'item',
        formatter: (params: unknown) => {
          const index = (params as { dataIndex?: number }).dataIndex ?? -1;
          const category = categories[index];
          if (!category) {
            return '';
          }
          const hint = this.ruleHintForCategory(category);
          const lines = [
            `<strong>${this.escapeHtml(category.category)}</strong>`,
            `${this.usd(category.cost)} · ${this.percent(category.percentOfAllocated)} do alocado`,
            `Base: ${this.basisLabel(category)}`,
          ];
          if (hint) {
            lines.push(`<em>${this.escapeHtml(hint)}</em>`);
          }
          return lines.join('<br/>');
        },
      },
      grid: { left: 8, right: 24, top: 8, bottom: 8, containLabel: true },
      xAxis: {
        type: 'value',
        axisLabel: { color: theme.muted, formatter: (value: number) => this.compactUsd(value) },
        splitLine: { lineStyle: { color: theme.border, opacity: 0.6 } },
      },
      yAxis: {
        type: 'category',
        inverse: true,
        data: categories.map((category) => category.category),
        axisLabel: { color: theme.text, fontSize: 11, width: 170, overflow: 'truncate' },
        axisLine: { lineStyle: { color: theme.border } },
        axisTick: { show: false },
      },
      series: [{ type: 'bar', name: 'Custo', data, barMaxWidth: 18, barCategoryGap: '30%' }],
    };
  }

  private buildTrendOption(trend: VmCostTrendPoint[]): EChartsCoreOption {
    const theme = this.chartTheme();
    const points = [...trend].sort((a, b) => a.billingPeriod.localeCompare(b.billingPeriod));
    const familyValues = points.map((point) => this.groupByFamily(point));
    const hasOther = familyValues.some((values) => (values.get(TREND_OTHER_LABEL) ?? 0) !== 0);
    const families = [...TREND_FAMILIES.map((family) => family.label), ...(hasOther ? [TREND_OTHER_LABEL] : [])];

    const series = families.map((family, index) => ({
      name: family,
      type: 'bar',
      stack: 'total',
      barMaxWidth: 36,
      itemStyle: { color: theme.series[index % theme.series.length], borderColor: theme.panel, borderWidth: 1 },
      emphasis: { focus: 'series' },
      data: familyValues.map((values) => values.get(family) ?? 0),
    }));

    return {
      aria: { enabled: true },
      animation: false,
      tooltip: {
        ...this.tooltipBase(theme),
        trigger: 'axis',
        axisPointer: { type: 'shadow' },
        formatter: (params: unknown) => {
          const items = Array.isArray(params) ? (params as Array<{ dataIndex: number; marker: string; seriesName: string; value: number }>) : [];
          const point = items.length > 0 ? points[items[0].dataIndex] : undefined;
          if (!point) {
            return '';
          }
          const lines = [`<strong>${this.periodLabel(point.billingPeriod)}</strong> · ${this.usd(point.total)}`];
          for (const item of [...items].reverse()) {
            lines.push(`${item.marker} ${this.escapeHtml(item.seriesName)}: ${this.usd(item.value)}`);
          }
          return lines.join('<br/>');
        },
      },
      legend: { bottom: 0, type: 'scroll', textStyle: { color: theme.text, fontSize: 11 }, pageTextStyle: { color: theme.muted } },
      grid: { left: 8, right: 16, top: 16, bottom: 40, containLabel: true },
      xAxis: {
        type: 'category',
        data: points.map((point) => this.periodLabel(point.billingPeriod)),
        axisLabel: { color: theme.muted, fontSize: 11 },
        axisLine: { lineStyle: { color: theme.border } },
        axisTick: { show: false },
      },
      yAxis: {
        type: 'value',
        axisLabel: { color: theme.muted, formatter: (value: number) => this.compactUsd(value) },
        splitLine: { lineStyle: { color: theme.border, opacity: 0.6 } },
      },
      series,
    };
  }

  private buildHistoryOption(points: VmCostHistoryPoint[]): EChartsCoreOption {
    const theme = this.chartTheme();
    const ordered = [...points].sort((a, b) => a.billingPeriod.localeCompare(b.billingPeriod));

    const line = (name: string, color: string, values: number[]) => ({
      name,
      type: 'line',
      data: values,
      symbol: 'circle',
      symbolSize: 8,
      lineStyle: { width: 2, color },
      itemStyle: { color, borderColor: theme.panel, borderWidth: 2 },
    });

    return {
      aria: { enabled: true },
      animation: false,
      tooltip: {
        ...this.tooltipBase(theme),
        trigger: 'axis',
        formatter: (params: unknown) => {
          const items = Array.isArray(params) ? (params as Array<{ dataIndex: number; marker: string; seriesName: string; value: number }>) : [];
          const point = items.length > 0 ? ordered[items[0].dataIndex] : undefined;
          if (!point) {
            return '';
          }
          return [
            `<strong>${this.periodLabel(point.billingPeriod)}</strong>`,
            ...items.map((item) => `${item.marker} ${this.escapeHtml(item.seriesName)}: ${this.usd(item.value)}`),
          ].join('<br/>');
        },
      },
      legend: { bottom: 0, textStyle: { color: theme.text, fontSize: 11 } },
      grid: { left: 8, right: 16, top: 16, bottom: 36, containLabel: true },
      xAxis: {
        type: 'category',
        data: ordered.map((point) => this.periodLabel(point.billingPeriod)),
        axisLabel: { color: theme.muted, fontSize: 11 },
        axisLine: { lineStyle: { color: theme.border } },
        axisTick: { show: false },
      },
      yAxis: {
        type: 'value',
        axisLabel: { color: theme.muted, formatter: (value: number) => this.compactUsd(value) },
        splitLine: { lineStyle: { color: theme.border, opacity: 0.6 } },
      },
      series: [
        line('VM Total', theme.series[0], ordered.map((point) => point.vmTotal)),
        line('Total excl. ASR', theme.series[1], ordered.map((point) => point.totalExclAsr)),
      ],
    };
  }

  private groupByFamily(point: VmCostTrendPoint): Map<string, number> {
    const totals = new Map<string, number>();
    for (const entry of point.categories) {
      const family = TREND_FAMILIES.find((candidate) => candidate.pattern.test(entry.category.trim()));
      const label = family?.label ?? TREND_OTHER_LABEL;
      totals.set(label, (totals.get(label) ?? 0) + entry.cost);
    }
    return totals;
  }

  /** Axis ticks only; every exact value is shown with 2 decimals in tooltips and tables. */
  private compactUsd(value: number): string {
    const abs = Math.abs(value);
    if (abs >= 1_000_000) {
      return `$${(value / 1_000_000).toFixed(1)}M`;
    }
    if (abs >= 1_000) {
      return `$${(value / 1_000).toFixed(abs >= 10_000 ? 0 : 1)}k`;
    }
    return `$${value.toFixed(0)}`;
  }

  private escapeHtml(value: string): string {
    return value
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  private observeTheme(): void {
    if (typeof MutationObserver === 'undefined') {
      return;
    }
    this.themeObserver = new MutationObserver(() => this.themeVersion.update((version) => version + 1));
    this.themeObserver.observe(document.documentElement, { attributes: true, attributeFilter: ['data-theme'] });
  }

  private teardown(): void {
    this.clearSearchTimer();
    this.themeObserver?.disconnect();
    this.summarySubscription?.unsubscribe();
    this.pageSubscription?.unsubscribe();
    this.historySubscription?.unsubscribe();
    this.renderFrames.forEach((frame) => cancelAnimationFrame(frame));
    this.renderFrames.clear();
    this.charts.forEach((chart) => chart.dispose());
    this.charts.clear();
  }
}
