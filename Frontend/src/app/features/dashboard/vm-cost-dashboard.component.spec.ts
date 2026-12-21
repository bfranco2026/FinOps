import { TestBed } from '@angular/core/testing';
import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { VmCostDashboardComponent } from './vm-cost-dashboard.component';
import { FiltersService } from '../../core/services/filters.service';
import { VmCostPeriod } from '../../core/models/vm-cost.models';

const period = (billingPeriod: string): VmCostPeriod => ({
  billingPeriod,
  closedOnDate: '2026-12-06',
  computedAtUtc: '2026-12-06T10:00:00Z',
  inventoryCoverage: 'Full',
  inventorySnapshotFrom: null,
  inventorySnapshotTo: null,
});

describe('VmCostDashboardComponent', () => {
  let http: HttpTestingController;

  beforeEach(() => {
    TestBed.configureTestingModule({
      imports: [VmCostDashboardComponent],
      providers: [provideHttpClient(), provideHttpClientTesting()],
    });
    http = TestBed.inject(HttpTestingController);
  });

  it('falls back to the latest published period when the global month is not published', () => {
    const fixture = TestBed.createComponent(VmCostDashboardComponent);
    const component = fixture.componentInstance;

    http.expectOne('/api/v1/vm-costs/periods').flush([period('202611'), period('202610')]);

    expect(component.selectedPeriod()).toBe('202611');
    expect(component.showingFallbackNote()).toBe(true);
  });

  it('uses the global month when it is published, without writing to the global filters', () => {
    const filters = TestBed.inject(FiltersService);
    filters.monthKey.set('2026-10');
    filters.subscription.set('Production');

    const fixture = TestBed.createComponent(VmCostDashboardComponent);
    const component = fixture.componentInstance;

    http.expectOne('/api/v1/vm-costs/periods').flush([period('202611'), period('202610')]);

    expect(component.selectedPeriod()).toBe('202610');
    expect(component.showingFallbackNote()).toBe(false);
    expect(component.subscriptionFilter()).toBe('Production');
    expect(filters.monthKey()).toBe('2026-10');
  });

  it('shows the empty state when no period is published', async () => {
    const fixture = TestBed.createComponent(VmCostDashboardComponent);
    http.expectOne('/api/v1/vm-costs/periods').flush([]);
    await fixture.whenStable();

    expect((fixture.nativeElement as HTMLElement).textContent).toContain('Nenhum mês consolidado disponível ainda.');
  });

  it('reports a non-published period (404) as such', async () => {
    const fixture = TestBed.createComponent(VmCostDashboardComponent);
    const component = fixture.componentInstance;
    http.expectOne('/api/v1/vm-costs/periods').flush([period('202611')]);
    await fixture.whenStable();

    http
      .expectOne((request) => request.url === '/api/v1/vm-costs/summary')
      .flush(null, { status: 404, statusText: 'Not Found' });

    expect(component.summaryError()).toContain('Mês não publicado');
  });

  it('formats currency in en-US with two decimals and periods as MMM yyyy', () => {
    const component = TestBed.createComponent(VmCostDashboardComponent).componentInstance;
    expect(component.usd(24297.8749)).toBe('$24,297.87');
    expect(component.periodLabel('202611')).toBe('Nov 2026');
    expect(component.dateOnly('2026-12-06')).toBe('06/12/2026');
  });
});
