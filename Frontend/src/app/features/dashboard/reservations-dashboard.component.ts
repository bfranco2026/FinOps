import {
  ChangeDetectionStrategy,
  Component,
  DestroyRef,
  computed,
  effect,
  inject,
  signal,
} from '@angular/core';
import { CommonModule, CurrencyPipe, DecimalPipe } from '@angular/common';
import { ActivatedRoute, Router } from '@angular/router';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { CommitmentApiService } from '../../core/services/commitment-api.service';
import {
  CommitmentDashboard,
  CommitmentListItem,
  CommitmentQueryParameters,
  CommitmentResourceMapRow,
  CoveredResource,
  UncoveredResource,
} from '../../core/models/commitment.models';

interface FilterOption {
  label: string;
  value: string;
}

@Component({
  selector: 'app-reservations-dashboard',
  standalone: true,
  imports: [CommonModule, CurrencyPipe, DecimalPipe],
  templateUrl: './reservations-dashboard.component.html',
  styleUrl: './reservations-dashboard.component.css',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class ReservationsDashboardComponent {
  private readonly commitmentApi = inject(CommitmentApiService);
  private readonly route = inject(ActivatedRoute);
  private readonly router = inject(Router);
  private readonly destroyRef = inject(DestroyRef);
  private lastAppliedQueryParams = '';
  private requestId = 0;

  readonly dashboard = signal<CommitmentDashboard | null>(null);
  readonly loading = signal(true);
  readonly errorMessage = signal<string | null>(null);
  readonly selectedBillingPeriod = signal<string>('');
  readonly selectedSubscription = signal<string>('');
  readonly selectedBenefitKind = signal<string>('all');

  readonly expandedCommitmentArmId = signal<string | null>(null);
  readonly expandedResourceId = signal<string | null>(null);

  readonly benefitKindOptions: FilterOption[] = [
    { label: 'All', value: 'all' },
    { label: 'Reservation', value: 'Reservation' },
    { label: 'Savings Plan', value: 'SavingsPlan' },
  ];

  readonly monthOptions: FilterOption[] = this.buildMonthOptions();

  readonly summary = computed(() => this.dashboard()?.summary ?? null);
  readonly commitments = computed(() => this.dashboard()?.commitments ?? []);
  readonly resourceMap = computed(() => this.dashboard()?.resourceMap ?? []);
  readonly coveredResources = computed(() => this.dashboard()?.coveredResources ?? []);
  readonly underutilized = computed(() => this.dashboard()?.underutilized ?? []);
  readonly expiring = computed(() => this.dashboard()?.expiring ?? []);
  readonly uncoveredResources = computed(() => this.dashboard()?.uncoveredResources ?? []);
  readonly visibleCommitmentCount = computed(() => this.commitments().length);

  readonly subscriptionOptions = computed(() => {
    const subscriptions = this.dashboard()?.subscriptions ?? [];
    return [{ label: 'All', value: 'all' }, ...subscriptions.map((subscription) => ({ label: subscription, value: subscription }))];
  });

  private readonly resourcesByCommitment = computed(() => {
    const grouped = new Map<string, CommitmentResourceMapRow[]>();

    for (const row of this.resourceMap()) {
      const key = row.commitmentArmId.toLowerCase();
      const existing = grouped.get(key);

      if (existing) {
        existing.push(row);
      } else {
        grouped.set(key, [row]);
      }
    }

    return grouped;
  });

  private readonly commitmentsByResource = computed(() => {
    const grouped = new Map<string, CommitmentResourceMapRow[]>();

    for (const row of this.resourceMap()) {
      const key = row.resourceId.toLowerCase();
      const existing = grouped.get(key);

      if (existing) {
        existing.push(row);
      } else {
        grouped.set(key, [row]);
      }
    }

    return grouped;
  });

  constructor() {
    this.hydrateFromQueryParams();

    effect(() => {
      this.selectedBillingPeriod();
      this.selectedSubscription();
      this.selectedBenefitKind();
      void this.loadDashboard();
    });
  }

  onSubscriptionChange(value: string): void {
    this.selectedSubscription.set(value === 'all' ? '' : value);
  }

  onBenefitKindChange(value: string): void {
    this.selectedBenefitKind.set(value);
  }

  onBillingPeriodChange(value: string): void {
    this.selectedBillingPeriod.set(value);
  }

  onCommitmentSelect(commitment: CommitmentListItem): void {
    const current = this.expandedCommitmentArmId();
    this.expandedCommitmentArmId.set(current === commitment.commitmentArmId ? null : commitment.commitmentArmId);
  }

  isExpanded(commitment: CommitmentListItem): boolean {
    return this.expandedCommitmentArmId() === commitment.commitmentArmId;
  }

  resourcesFor(commitment: CommitmentListItem): CommitmentResourceMapRow[] {
    return this.resourcesByCommitment().get(commitment.commitmentArmId.toLowerCase()) ?? [];
  }

  onResourceSelect(resource: CoveredResource): void {
    const current = this.expandedResourceId();
    this.expandedResourceId.set(current === resource.resourceId ? null : resource.resourceId);
  }

  isResourceExpanded(resource: CoveredResource): boolean {
    return this.expandedResourceId() === resource.resourceId;
  }

  commitmentsFor(resource: CoveredResource): CommitmentResourceMapRow[] {
    return this.commitmentsByResource().get(resource.resourceId.toLowerCase()) ?? [];
  }

  utilizationOf(commitment: CommitmentListItem): number {
    return commitment.displayUtilizationPercent;
  }

  utilizationBarWidth(commitment: CommitmentListItem): string {
    return `${Math.min(100, Math.max(0, this.utilizationOf(commitment)))}%`;
  }

  formatPercent(value: number | null): string {
    return value === null ? '—' : `${value}%`;
  }

  trackByCommitment = (_: number, item: CommitmentListItem) => item.commitmentArmId;
  trackByMapRow = (_: number, item: CommitmentResourceMapRow) => `${item.commitmentArmId}|${item.resourceId}`;
  trackByCoveredResource = (_: number, item: CoveredResource) => item.resourceId;
  trackByUncovered = (_: number, item: UncoveredResource) => item.resourceId;
  trackByOption = (_: number, item: FilterOption) => item.value;

  private hydrateFromQueryParams(): void {
    const params = this.route.snapshot.queryParamMap;
    const month = params.get('month');
    const subscription = params.get('sub');
    const kind = params.get('kind');

    if (month) {
      this.selectedBillingPeriod.set(month);
    }

    if (subscription) {
      this.selectedSubscription.set(subscription);
    }

    if (kind) {
      this.selectedBenefitKind.set(kind);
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
    this.expandedCommitmentArmId.set(null);
    this.expandedResourceId.set(null);

    this.commitmentApi.getCommitmentDashboard(query).pipe(takeUntilDestroyed(this.destroyRef)).subscribe({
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
        this.errorMessage.set('Unable to load Azure Reservations dashboard data.');
        this.loading.set(false);
      },
    });
  }

  private buildApiQuery(): CommitmentQueryParameters {
    return {
      billingPeriod: this.selectedBillingPeriod().replace('-', '') || undefined,
      subscriptionName: this.selectedSubscription() || undefined,
      benefitKind: this.selectedBenefitKind() === 'all' ? undefined : this.selectedBenefitKind(),
    };
  }

  private buildRouterQueryParams(): Record<string, string> {
    const params: Record<string, string> = {};

    if (this.selectedBillingPeriod()) {
      params['month'] = this.selectedBillingPeriod();
    }

    if (this.selectedSubscription()) {
      params['sub'] = this.selectedSubscription();
    }

    if (this.selectedBenefitKind() !== 'all') {
      params['kind'] = this.selectedBenefitKind();
    }

    return params;
  }

  private buildMonthOptions(): FilterOption[] {
    const monthNames = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
    const options: FilterOption[] = [{ label: 'Latest available', value: '' }];
    const current = new Date();

    for (let index = 0; index < 12; index += 1) {
      const monthDate = new Date(Date.UTC(current.getUTCFullYear(), current.getUTCMonth() - index, 1));
      const year = monthDate.getUTCFullYear();
      const month = String(monthDate.getUTCMonth() + 1).padStart(2, '0');
      options.push({ label: `${monthNames[monthDate.getUTCMonth()]} ${year}`, value: `${year}-${month}` });
    }

    return options;
  }
}
