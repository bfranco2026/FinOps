import {
  ChangeDetectionStrategy,
  Component,
  DestroyRef,
  computed,
  effect,
  inject,
  signal,
} from '@angular/core';
import { CommonModule } from '@angular/common';
import { ActivatedRoute, Router } from '@angular/router';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { AdvisorApiService } from '../../core/services/advisor-api.service';
import {
  HybridBenefitDashboard,
  HybridBenefitQueryParameters,
  HybridBenefitResourceRow,
} from '../../core/models/advisor.models';

interface FilterOption {
  label: string;
  value: string;
}

interface MonthOption {
  key: string;
  label: string;
}

@Component({
  selector: 'app-advisor-dashboard',
  standalone: true,
  imports: [CommonModule],
  templateUrl: './advisor-dashboard.component.html',
  styleUrl: './advisor-dashboard.component.css',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class AdvisorDashboardComponent {
  private readonly advisorApi = inject(AdvisorApiService);
  private readonly route = inject(ActivatedRoute);
  private readonly router = inject(Router);
  private readonly destroyRef = inject(DestroyRef);
  private lastAppliedQueryParams = '';
  private requestId = 0;

  readonly dashboard = signal<HybridBenefitDashboard | null>(null);
  readonly loading = signal(true);
  readonly errorMessage = signal<string | null>(null);
  readonly selectedBillingPeriod = signal<string>(this.getCurrentMonthKey());
  readonly selectedSubscription = signal<string>('');
  readonly selectedResourceFamily = signal<string>('all');
  readonly selectedAhbState = signal<string>('all');

  readonly resourceFamilyOptions: FilterOption[] = [
    { label: 'All', value: 'all' },
    { label: 'Windows VM', value: 'Windows VM' },
    { label: 'SQL VM', value: 'SQL VM' },
    { label: 'Azure SQL Database', value: 'Azure SQL Database' },
    { label: 'SQL Managed Instance', value: 'SQL Managed Instance' },
  ];

  readonly ahbStateOptions: FilterOption[] = [
    { label: 'All', value: 'all' },
    { label: 'Enabled', value: 'enabled' },
    { label: 'Disabled', value: 'disabled' },
    { label: 'Eligible', value: 'eligible' },
  ];

  readonly monthOptions: MonthOption[] = this.buildMonthOptions();

  readonly resources = computed(() => this.dashboard()?.resources ?? []);
  readonly subscriptionOptions = computed(() => {
    const subscriptions = this.dashboard()?.subscriptions ?? [];
    return [{ label: 'All', value: 'all' }, ...subscriptions.map((subscription) => ({ label: subscription, value: subscription }))];
  });
  readonly visibleResources = computed(() => this.resources());
  readonly visibleResourceCount = computed(() => this.visibleResources().length);

  constructor() {
    this.hydrateFromQueryParams();

    effect(() => {
      this.selectedBillingPeriod();
      this.selectedSubscription();
      this.selectedResourceFamily();
      this.selectedAhbState();
      void this.loadDashboard();
    });

  }

  onSubscriptionChange(value: string): void {
    this.selectedSubscription.set(value === 'all' ? '' : value);
  }

  onResourceFamilyChange(value: string): void {
    this.selectedResourceFamily.set(value);
  }

  onAhbStateChange(value: string): void {
    this.selectedAhbState.set(value);
  }

  onMonthChange(_value: string): void {
    // billing month filter removed from UI
  }

  trackByResource = (_: number, item: HybridBenefitResourceRow) => item.resourceId;
  trackBySubscription = (_: number, item: FilterOption) => item.value;
  trackByMonth = (_: number, item: MonthOption) => item.key;

  private hydrateFromQueryParams(): void {
    const params = this.route.snapshot.queryParamMap;
    const month = params.get('month');
    const subscription = params.get('sub');
    const family = params.get('family');
    const ahb = params.get('ahb');

    if (month) {
      this.selectedBillingPeriod.set(month);
    }

    if (subscription) {
      this.selectedSubscription.set(subscription);
    }

    if (family) {
      this.selectedResourceFamily.set(family);
    }

    if (ahb) {
      this.selectedAhbState.set(ahb);
    }

    this.lastAppliedQueryParams = JSON.stringify(this.buildRouterQueryParams());
  }

  private async loadDashboard(): Promise<void> {
    const query = this.buildApiQuery();
    const signature = JSON.stringify(query);

    if (signature !== this.lastAppliedQueryParams) {
      this.lastAppliedQueryParams = signature;
      void this.router.navigate([], {
        relativeTo: this.route,
        queryParams: this.buildRouterQueryParams(),
        replaceUrl: true,
      });
    }

    const currentRequestId = ++this.requestId;
    this.loading.set(true);
    this.errorMessage.set(null);

    this.advisorApi.getHybridBenefitDashboard(query).pipe(takeUntilDestroyed(this.destroyRef)).subscribe({
      next: (dashboard) => {
        if (currentRequestId !== this.requestId) {
          return;
        }

        this.dashboard.set(dashboard);
        this.loading.set(false);
      },
      error: () => {
        if (currentRequestId !== this.requestId) {
          return;
        }

        this.dashboard.set(null);
        this.errorMessage.set('Unable to load Azure Hybrid Benefit dashboard data.');
        this.loading.set(false);
      },
    });
  }

  private buildApiQuery(): HybridBenefitQueryParameters {
    return {
      billingPeriod: this.selectedBillingPeriod().replace('-', ''),
      subscriptionName: this.selectedSubscription() || undefined,
      resourceFamily: this.selectedResourceFamily() === 'all' ? undefined : this.selectedResourceFamily(),
      ahbState: this.selectedAhbState() === 'all' ? undefined : this.selectedAhbState(),
    };
  }

  private buildRouterQueryParams(): Record<string, string> {
    const params: Record<string, string> = {
      month: this.selectedBillingPeriod(),
    };

    if (this.selectedSubscription()) {
      params['sub'] = this.selectedSubscription();
    }

    if (this.selectedResourceFamily() !== 'all') {
      params['family'] = this.selectedResourceFamily();
    }

    if (this.selectedAhbState() !== 'all') {
      params['ahb'] = this.selectedAhbState();
    }

    return params;
  }

  private formatMonthLabel(monthKey: string): string {
    const [yearPart, monthPart] = monthKey.split('-');
    const monthIndex = Number(monthPart) - 1;
    const monthNames = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
    return `${monthNames[monthIndex] ?? monthPart} ${yearPart}`;
  }

  private buildMonthOptions(): MonthOption[] {
    const options: MonthOption[] = [];
    const current = new Date();

    for (let index = 0; index < 12; index += 1) {
      const monthDate = new Date(Date.UTC(current.getUTCFullYear(), current.getUTCMonth() - index, 1));
      const year = monthDate.getUTCFullYear();
      const month = String(monthDate.getUTCMonth() + 1).padStart(2, '0');
      const key = `${year}-${month}`;
      options.push({ key, label: this.formatMonthLabel(key) });
    }

    return options;
  }

  private getCurrentMonthKey(): string {
    const now = new Date();
    return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}`;
  }
}