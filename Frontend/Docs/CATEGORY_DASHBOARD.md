# Category Dashboard — Module 4 (Delivered)

## Overview

The Category Dashboard provides monthly and annual cost visibility by technical category,
fully integrated with the project standard stack (Angular + ASP.NET Core + SQL Server).

Delivered scope in Module 4:

- Category table with monthly columns and yearly totals.
- Category trend chart (ECharts) with stable refresh behavior.
- Top 10 resources by category, aligned with Main Cost visual style.
- Shared filters (subscription, category, year, month).
- URL state persistence for filter context.
- Client-side request optimization and in-memory cache.

## Backend Integration

Primary API calls used by the dashboard:

- `GET /api/v1/costs/by-resource-category`
  - Used to build monthly category matrix and totals.
- `GET /api/v1/costs/top-resources`
  - Used to build the Top 10 ranking for the selected month and filter context.

Supported query parameters from the frontend:

- `billingPeriod` (`YYYYMM`)
- `subscriptionName`
- `categoryCode`

## Frontend Data Flow

Main component:

- `src/app/features/dashboard/category-dashboard.component.ts`

Filter state service:

- `src/app/core/services/filters.service.ts`

Query model:

- `src/app/core/models/cost.models.ts` (`CostQueryParameters`)

Flow summary:

1. Filter state is read from URL (`year`, `month`, `sub`, `cat`) and restored on page load.
2. `FiltersService.buildQuery()` composes API query parameters.
3. Yearly category matrix data is loaded when year/subscription changes.
4. Category filter is applied locally over the loaded yearly dataset.
5. Top 10 resources are loaded only when month/subscription/category changes.
6. URL query parameters are synchronized on each filter change.

## Performance Strategy (Implemented)

To reduce latency and duplicated requests:

- In-memory cache for yearly matrix data keyed by `year + subscription`.
- In-memory cache for top resources keyed by `billingPeriod + subscription + category`.
- Split loading strategy to avoid re-fetching all 12 months on every filter action.
- Stale-response guards to avoid outdated requests overriding latest UI state.

Expected behavior:

- Changing category: no full yearly reload; local filter + targeted top-resources refresh.
- Changing month: only top-resources refresh.
- Repeating previous filter combination: served from cache when available.

## Chart Stability Notes

The trend chart uses a safe lifecycle strategy:

- Reuse chart instance when available.
- Scheduled redraw (`requestAnimationFrame`) after table/filter updates.
- Automatic resize handling on viewport change.
- Clear chart when no rows exist.
- Ignore stale async responses to prevent blank/incorrect renders.

## UI/UX Consistency with Main Cost

Category Dashboard is standardized to Main Cost patterns:

- Same content width and spacing strategy.
- Same filter container visual language (toolbar, labels, spacing).
- Same premium ranking style for Top resources cards.
- Selected month highlight in table columns for faster visual reading.

## URL State Persistence

Filter context is persisted in URL query params:

- `year`
- `month` (`YYYY-MM`)
- `sub`
- `cat`

Benefits:

- Refresh-safe dashboard state.
- Shareable links with context.
- Better back/forward browser navigation.

## When API Contracts Change

Update these files together:

1. `src/app/core/models/cost.models.ts`
2. `src/app/core/services/cost-api.service.ts`
3. `src/app/features/dashboard/category-dashboard.component.ts`
4. `src/app/features/dashboard/category-dashboard.component.html`

Run validation:

- `npm run build`

