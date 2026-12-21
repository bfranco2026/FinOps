import { Routes } from '@angular/router';
import { MainDashboardComponent } from './features/dashboard/main-dashboard.component';
import { CategoryDashboardComponent } from './features/dashboard/category-dashboard.component';
import { AdvisorDashboardComponent } from './features/dashboard/advisor-dashboard.component';
import { ReservationsDashboardComponent } from './features/dashboard/reservations-dashboard.component';
import { VmCostDashboardComponent } from './features/dashboard/vm-cost-dashboard.component';

export const routes: Routes = [
	{
		path: '',
		component: MainDashboardComponent,
	},
	{
		path: 'category-dashboard',
		component: CategoryDashboardComponent,
	},
	{
		path: 'advisor-dashboard',
		component: AdvisorDashboardComponent,
	},
	{
		path: 'reservations-dashboard',
		component: ReservationsDashboardComponent,
	},
	{
		path: 'vm-cost-dashboard',
		component: VmCostDashboardComponent,
	},
];
