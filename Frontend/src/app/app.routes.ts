import { Routes } from '@angular/router';
import { MainDashboardComponent } from './features/dashboard/main-dashboard.component';
import { CategoryDashboardComponent } from './features/dashboard/category-dashboard.component';

export const routes: Routes = [
	{
		path: '',
		component: MainDashboardComponent,
	},
	{
		path: 'category-dashboard',
		component: CategoryDashboardComponent,
	},
];
