Category Dashboard — Integration notes

How the Category Dashboard fetches real data:

- Filters are managed by `FiltersService` (`src/app/core/services/filters.service.ts`).
- The dashboard calls two endpoints via `CostApiService`:
  - `GET /api/v1/costs/by-resource-category` — called by `getByResourceCategory(query)` to populate the category table.
  - `GET /api/v1/costs/top-resources` — called by `getTopResources(query, take)` to populate the Top resources list.

How to wire API fields:
- The UI builds a `CostQueryParameters` object using `FiltersService.buildQuery()`.
- `categoryCode` is passed as `categoryCode` query parameter (e.g. `?categoryCode=VirtualMachine`).
- `billingPeriod` is sent as `YYYYMM` formed from the selected month.

Extending or changing:
- If backend endpoints have different shapes, update `ResourceCategoryCost` model in `src/app/core/models/cost.models.ts`.
- For paginated Top Resources, modify `TopResourcesListComponent` to request pages from the API instead of accepting `items`.
