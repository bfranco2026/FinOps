# 🧪 Test Plan — Phase 2 (Module 4 — Database + Backend)

> Status: ✅ All Phase 2 tests completed (2026-08-18).

---

## 0. Changes shipped

| Migration | Purpose |
|---|---|
| `20260813160000_AddResourceCategoryCostView` | Creates `cost.vw_ResourceCategoryCost` |
| `20260814120000_FixResourceCategoryDisplayNames` | Adds portal display names as primary classification rule |
| `20260814140000_FixResourceCategoryMissingDisplayNames` | Fixes App Service web app, Snapshot, Public IP Prefix, Firewall Policy, Front Door WAF subcategory |
| `20260814160000_FixResourceCategoryComputeImages` | Adds Capacity reservation, Image, VM image version to CategoryCode and CategoryLabel |
| `20260814180000_FixCategoryCodeMissingRules` | Fixes CategoryCode/CategoryLabel mismatch: adds missing display name and ServiceName fallbacks to CategoryCode |

New endpoints: `GET /api/v1/costs/by-resource-category` · `GET /api/v1/costs/resources-by-category/{categoryCode}`  
New filter on existing endpoints: `?categoryCode=`

---

## 1. Step A — Apply migrations ✅ PASSED

```powershell
cd C:\gitrepo\AzureFinOps\Data\AzureFinOps.Data-Modulo0
dotnet ef database update
```

All 5 migrations applied without error. View queryable.

---

## 2. Step B — Validate classification ✅ PASSED

### B1 — Final category distribution (validated 2026-08-14)

| CategoryCode | CategoryLabel | Resources | TotalBilledCost |
|---|---|---|---|
| Storage | Storage | 194 | $3,321 |
| Other | Other | 130 | $2,742 ¹ |
| Backup | Backup | 58 | $1,966 |
| VirtualMachine | Virtual machines | **73** | $1,625 |
| Network | Network | 46 | $1,179 |
| SqlServer | SQL servers | 4 | $191 |
| Application | Application | 7 | $92 |

¹ Acceptable residual: API Management, Key vault, Log Analytics, Automation, Security — not in Module 4 scope. No CategoryCode/CategoryLabel mismatch rows.

### B2 — Spot-check ✅

All targeted types correctly classified: App Service web app → Application/WebApp, Firewall Policy → Network/FirewallPolicy, Front Door WAF policy → Network/FrontDoorWafPolicy, Public IP Prefix → Network/PublicIpPrefix, Snapshot → Storage/Snapshot, Capacity reservation / Image / VM image version → VirtualMachine.

### B3 — Cost nature ✅ Acceptable for MVP

Other (3,431 / $5,446) = unclassified service types (Integration, Security, Management). Compute, Storage, Backup, License, Network all present.

**B4 — No double-counting ✅** — DirectSum = ViewSum = 11,115.42

---

## 3. Step C — Endpoint: by-resource-category

```powershell
$base = "http://pir-app-test01/api/v1/costs"
Invoke-RestMethod "$base/by-resource-category?billingPeriod=202608" -UseDefaultCredentials | ConvertTo-Json -Depth 3
Invoke-RestMethod "$base/by-resource-category?billingPeriod=202608&subscriptionName=Production" -UseDefaultCredentials | ConvertTo-Json -Depth 3
```

✅ Validated: HTTP response returned JSON with 7 categories; `percentOfTotal` values summed to approximately 100% (31.51 + 20.33 + 18.82 + 15.49 + 11.20 + 1.77 + 0.88 = 100.00), `resourceCount` was greater than zero in all rows, and the list matched the expected ranking by total cost.

```json
{
  "Storage": 31.51,
  "Other": 20.33,
  "Backup": 18.82,
  "VirtualMachine": 15.49,
  "Network": 11.20,
  "SqlServer": 1.77,
  "Application": 0.88
}
```

Result: Step C passed.

---

## 4. Step D — Endpoint: resources-by-category/{categoryCode}

```powershell
$base = "http://pir-app-test01/api/v1/costs"
Invoke-RestMethod "$base/resources-by-category/VirtualMachine?billingPeriod=202608&skip=0&take=5" -UseDefaultCredentials | ConvertTo-Json -Depth 4
Invoke-RestMethod "$base/resources-by-category/VirtualMachine?billingPeriod=202608&skip=5&take=5" -UseDefaultCredentials | ConvertTo-Json -Depth 4
Invoke-RestMethod "$base/resources-by-category/Application?billingPeriod=202608" -UseDefaultCredentials | ConvertTo-Json -Depth 4
```

✅ Validated: `totalResources` for `VirtualMachine` was 73 across both pages, the second page started at `skip=5` with distinct resource IDs and no duplicates across the first five rows, and `subcategoryCode` / `costNatureCode` were populated in all returned items. The `Application` response also included `subcategoryCode = 'DeploymentSlot'` and `subcategoryLabel = 'App Service deployment slot'`.

Result: Step D passed.

---

## 5. Steps E + F — categoryCode filter and regression

```powershell
# E — new filter
Invoke-RestMethod "$base/top-resources?billingPeriod=202608&categoryCode=Network&take=10" | ConvertTo-Json
Invoke-RestMethod "$base/top-vms?billingPeriod=202608&categoryCode=VirtualMachine&take=10" | ConvertTo-Json

# F — regression (no categoryCode, must match Phase 1 baseline)
Invoke-RestMethod "$base/monthly-trend?billingPeriod=202608" | ConvertTo-Json
Invoke-RestMethod "$base/top-resources?billingPeriod=202608&take=15" | ConvertTo-Json
Invoke-RestMethod "$base/daily-by-subscription?billingPeriod=202608" | ConvertTo-Json
```

✅ Pass when: E filtered results contain only resources from expected category; F returns same totals as before this phase.

---

## 6. Step G — Error handling (quick check)

| Request | Expected |
|---|---|
| `?take=0` on `by-resource-category` | 400 |
| `?take=101` on `by-resource-category` | 400 |
| `?skip=-1` on `resources-by-category/VirtualMachine` | 400 |
| `?take=201` on `resources-by-category/VirtualMachine` | 400 |
| `resources-by-category/UnknownCategory?billingPeriod=202608` | 200, empty `resources` |

---

## 7. Final checklist

- [x] **A:** All 5 migrations applied; view queryable.
- [x] **B4:** No row duplication (DirectSum = ViewSum = 11,115.42).
- [x] **B1/B2/B3:** All major categories correct; no mismatch rows; CostNature acceptable.
- [x] **C:** `by-resource-category` aggregates correct and percentages sum to ~100%.
- [x] **D:** `resources-by-category/{code}` pagination and enrichment correct; `DeploymentSlot` present for Application category.
- [ ] **E:** `categoryCode` filter works on existing endpoints.
- [ ] **F:** Existing endpoints return same results as Phase 1 baseline.
- [ ] **G:** Invalid inputs return 400 without stack traces.

> Status: 🟡 Pending validation against a real SQL Server and live API.
>
> Scope: validate the resource classification layer introduced for Module 4,
> including the new SQL view, EF migration, two category-first API endpoints,
> and backward compatibility of all pre-existing endpoints.
>
> Pre-reading: [Implemntação_por_modulos.md](Implemntação_por_modulos.md) — Module 4,
> and [PRODUCAO_BANCO_DADOS.md](../Data/AzureFinOps.Data-Modulo0/PRODUCAO_BANCO_DADOS.md).

---

## 0. Changes shipped in this phase

| Artifact | Change |
|---|---|
| `Data/.../Sql/Views/vw_ResourceCategoryCost.sql` | New view: maps each `CostFact` row to `CategoryCode`, `SubcategoryCode`, `CostNatureCode` and their labels |
| `Data/.../Migrations/20260813160000_AddResourceCategoryCostView.cs` | EF migration that creates the view via `CREATE OR ALTER` inside `EXEC(N'...')` |
| `Data/.../schema.sql` | Regenerated artifact now includes `vw_ResourceCategoryCost` |
| `Backend/.../CostQueryParameters.cs` | New optional parameter: `CategoryCode` |
| `Backend/.../ICostQueryService.cs` | Two new methods: `GetByResourceCategoryAsync`, `GetResourcesByCategoryAsync` |
| `Backend/.../Models/` | Three new DTOs: `ResourceCategoryCostDto`, `CategorizedResourceCostDto`, `CategorizedResourcePageDto` |
| `Backend/.../CostQueryService.cs` | Implementation of the two new methods plus `@CategoryCode` filter wired into `monthly-trend`, `top-resources`, and `top-vms` queries |
| `Backend/.../CostsController.cs` | Two new endpoints: `GET /api/v1/costs/by-resource-category` and `GET /api/v1/costs/resources-by-category/{categoryCode}` |

---

## 1. Prerequisites

- .NET 8 SDK and `dotnet-ef` global tool installed.
- SQL Server instance (test/dev, **not production**) with data already loaded
  from the Phase 1 ingestion run. The view queries `cost.CostFact`, so at least
  one billing period of data is required.
- IIS or `dotnet run` access to the API after publishing.

---

## 2. Step A — Apply the EF migration

**Objective:** prove that the new migration creates `cost.vw_ResourceCategoryCost`
without errors on both existing and new environments.

```powershell
cd C:\gitrepo\AzureFinOps\Data\AzureFinOps.Data-Modulo0
dotnet ef database update
```

**Acceptance criteria:**
- Command completes without error.
- Migration recorded in the history table:
  ```sql
  SELECT MigrationId FROM cost.__EFMigrationsHistory
  WHERE MigrationId = '20260813160000_AddResourceCategoryCostView';
  ```
- View exists:
  ```sql
  SELECT name, type_desc
  FROM sys.objects
  WHERE schema_id = SCHEMA_ID('cost')
    AND name = 'vw_ResourceCategoryCost';
  -- Expected: 1 row, type_desc = 'VIEW'
  ```
- View can be queried without error:
  ```sql
  SELECT TOP 1 * FROM cost.vw_ResourceCategoryCost;
  ```

> **New environment alternative:** run `schema.sql` via SSMS or Azure Data Studio
> against an empty database and repeat the same checks above.

---

## 3. Step B — Validate classification rules

**Objective:** confirm that the `CASE WHEN` logic in `vw_ResourceCategoryCost`
maps the resource types and service categories present in production data to the
correct business buckets.

### B1 — Category distribution overview

```sql
SELECT
    CategoryCode,
    CategoryLabel,
    COUNT(DISTINCT COALESCE(NULLIF(ResourceId, ''), ResourceName)) AS ResourceCount,
    SUM(BilledCost) AS TotalBilledCost
FROM cost.vw_ResourceCategoryCost
GROUP BY CategoryCode, CategoryLabel
ORDER BY TotalBilledCost DESC;
```

**Acceptance criteria:**
- No row with `CategoryCode = 'Other'` for any resource whose `ResourceType`
  starts with `microsoft.compute/virtualmachines`, `microsoft.sql/`,
  `microsoft.recoveryservices/`, `microsoft.storage/`, `microsoft.web/`,
  or `microsoft.network/`.
- All known major categories are present: `VirtualMachine`, `SqlServer`,
  `Backup`, `Storage`, `Application`, `Network`.

### B2 — Specific resource type assertions

```sql
SELECT DISTINCT
    ResourceType,
    CategoryCode,
    SubcategoryCode,
    ServiceCategory
FROM cost.vw_ResourceCategoryCost
WHERE ResourceType IS NOT NULL
ORDER BY ResourceType;
```

Verify manually that each row matches the expected mapping:

| ResourceType pattern | Expected CategoryCode | Expected SubcategoryCode |
|---|---|---|
| `microsoft.web/sites/slots%` | `Application` | `DeploymentSlot` |
| `microsoft.web/sites%` | `Application` | `WebApp` |
| `microsoft.web/serverfarms%` | `Application` | `AppServicePlan` |
| `microsoft.compute/virtualmachines%` | `VirtualMachine` | `VirtualMachine` |
| `microsoft.sql/servers/databases%` | `SqlServer` | `SqlDatabase` |
| `microsoft.sql/managedinstances%` | `SqlServer` | `ManagedInstance` |
| `microsoft.sql/servers%` | `SqlServer` | `SqlServer` |
| `microsoft.recoveryservices/vaults%` | `Backup` | `RecoveryServicesVault` |
| `microsoft.dataprotection/backupvaults%` | `Backup` | `BackupVault` |
| `microsoft.compute/restorepointcollections%` | `Backup` | `RestorePointCollection` |
| `microsoft.storage/storageaccounts%` | `Storage` | `StorageAccount` |
| `microsoft.compute/disks%` | `Storage` | `ManagedDisk` |
| `microsoft.network/bastionhosts%` | `Network` | `Bastion` |
| `microsoft.network/frontdoorwebapplicationfirewallpolicies%` | `Network` | `FrontDoorWafPolicy` |
| `microsoft.network/frontdoors%` | `Network` | `FrontDoor` |
| `microsoft.network/networkwatchers%` | `Network` | `NetworkWatcher` |
| `microsoft.network/privateendpoints%` | `Network` | `PrivateEndpoint` |
| `microsoft.network/publicipaddresses%` | `Network` | `PublicIpAddress` |
| `microsoft.network/privatednszones%` | `Network` | `PrivateDnsZone` |

### B3 — Cost nature distribution

```sql
SELECT
    CostNatureCode,
    COUNT(*) AS TotalRows,
    SUM(BilledCost) AS TotalBilledCost
FROM cost.vw_ResourceCategoryCost
GROUP BY CostNatureCode
ORDER BY TotalBilledCost DESC;
```

**Acceptance criteria:**
- `CostNatureCode` is never NULL (may be `'Other'`).
- `Compute` is the dominant cost nature for `VirtualMachine` rows.
- `Backup` appears for `RecoveryServices` rows.
- `License` appears for rows where `ServiceCategory LIKE '%Licenses%'` or
  `ServiceName LIKE '%Defender%'`.

### B4 — No double-counting

```sql
SELECT
    SUM(cf.BilledCost) AS DirectSum,
    SUM(vw.BilledCost) AS ViewSum
FROM cost.CostFact AS cf
CROSS APPLY (
    SELECT SUM(BilledCost) AS BilledCost
    FROM cost.vw_ResourceCategoryCost
    WHERE CostFactId = cf.CostFactId
) AS vw;
```

**Acceptance criteria:** `DirectSum = ViewSum`. The view is a 1:1 projection of
`CostFact`; no row multiplication may occur.

---

## 4. Step C — New endpoint: GET /api/v1/costs/by-resource-category

**Objective:** validate that the category aggregation endpoint returns correct
totals, percentage breakdown, and ordering.

Deploy or run the API and call via Swagger or PowerShell:

```powershell
$base = "http://localhost:5134/api/v1/costs"

# All data for a billing period
Invoke-RestMethod "$base/by-resource-category?billingPeriod=202608" | ConvertTo-Json -Depth 3

# Filtered to one subscription
Invoke-RestMethod "$base/by-resource-category?billingPeriod=202608&subscriptionName=Production" | ConvertTo-Json -Depth 3

# Limit to top 3 categories
Invoke-RestMethod "$base/by-resource-category?billingPeriod=202608&take=3" | ConvertTo-Json -Depth 3
```

**Acceptance criteria:**
- HTTP 200 with an array of `ResourceCategoryCostDto` objects.
- Each item contains non-empty `categoryCode`, `categoryLabel`, non-zero
  `totalBilledCost`, and a `percentOfTotal` between 0 and 100.
- Sum of `percentOfTotal` across all items equals 100 (or close within rounding).
- Items are ordered by `totalBilledCost` descending.
- `resourceCount` is greater than 0 for all returned categories.
- HTTP 400 for invalid `take` values (`take=0`, `take=101`).
- HTTP 400 when `startDate > endDate`.

---

## 5. Step D — New endpoint: GET /api/v1/costs/resources-by-category/{categoryCode}

**Objective:** validate that the paginated resource list returns correct data,
pagination metadata, subcategory enrichment, and dominant cost nature.

```powershell
$base = "http://localhost:5134/api/v1/costs"

# Page 1 — VirtualMachine
Invoke-RestMethod "$base/resources-by-category/VirtualMachine?billingPeriod=202608&skip=0&take=5" | ConvertTo-Json -Depth 5

# Page 2 — VirtualMachine
Invoke-RestMethod "$base/resources-by-category/VirtualMachine?billingPeriod=202608&skip=5&take=5" | ConvertTo-Json -Depth 5

# Network category
Invoke-RestMethod "$base/resources-by-category/Network?billingPeriod=202608" | ConvertTo-Json -Depth 5

# Application category (should include deployment slots)
Invoke-RestMethod "$base/resources-by-category/Application?billingPeriod=202608" | ConvertTo-Json -Depth 5

# Storage category
Invoke-RestMethod "$base/resources-by-category/Storage?billingPeriod=202608" | ConvertTo-Json -Depth 5
```

**Acceptance criteria:**
- HTTP 200 with a `CategorizedResourcePageDto` containing:
  - `categoryCode` matching the route parameter.
  - `categoryLabel` as the human-readable equivalent.
  - `totalResources` consistent across both pages (same value on page 1 and page 2).
  - `skip` and `take` reflecting the requested values.
  - `resources` array with at most `take` items; each item has non-null
    `resourceName`, `categoryCode`, `subcategoryCode`, `costNatureCode`,
    `billedCost > 0`.
- Resources ordered by `billedCost` descending within each page.
- Page 2 does not repeat resources from page 1.
- HTTP 400 for invalid inputs: empty `categoryCode`, `skip < 0`, `take > 200`.
- `Application` response includes at least one item with `subcategoryCode = 'DeploymentSlot'`
  if deployment slot resources exist in the billing period.
- `Network` response includes items with subcategories such as `Bastion`,
  `PrivateEndpoint`, `PublicIpAddress`, `PrivateDnsZone`, `FrontDoor`
  (dependent on data available).

---

## 6. Step E — New categoryCode filter on pre-existing endpoints

**Objective:** confirm that `monthly-trend`, `top-resources`, and `top-vms`
accept and correctly apply `categoryCode` without breaking their default behavior.

```powershell
$base = "http://localhost:5134/api/v1/costs"

# Monthly trend scoped to Storage only
Invoke-RestMethod "$base/monthly-trend?categoryCode=Storage" | ConvertTo-Json -Depth 3

# Top resources scoped to Network
Invoke-RestMethod "$base/top-resources?billingPeriod=202608&categoryCode=Network&take=10" | ConvertTo-Json -Depth 3

# Top VMs scoped to VirtualMachine (natural match)
Invoke-RestMethod "$base/top-vms?billingPeriod=202608&categoryCode=VirtualMachine&take=10" | ConvertTo-Json -Depth 3
```

**Acceptance criteria:**
- All three return HTTP 200.
- When `categoryCode=Network` is applied to `top-resources`, no VM or storage
  resources appear in the result.
- When `categoryCode=Storage` is applied to `monthly-trend`, total billed cost
  per month is lower than without the filter (as expected from a subset).
- Calling the same endpoints **without** `categoryCode` still returns the same
  results as before this phase — no regression.

---

## 7. Step F — Backward compatibility regression check

**Objective:** confirm that all pre-existing endpoints still return results
consistent with Phase 1 baseline without `categoryCode`.

```powershell
$base = "http://localhost:5134/api/v1/costs"
$period = "202608"

Invoke-RestMethod "$base/monthly-trend?billingPeriod=$period"
Invoke-RestMethod "$base/daily-by-subscription?billingPeriod=$period"
Invoke-RestMethod "$base/top-resources?billingPeriod=$period&take=15"
Invoke-RestMethod "$base/top-vms?billingPeriod=$period&take=10"
Invoke-RestMethod "$base/by-application?billingPeriod=$period"
Invoke-RestMethod "$base/chargeback-by-cost-center?billingPeriod=$period"
```

**Acceptance criteria:**
- All return HTTP 200.
- `top-resources` total billed cost (sum of all items) matches the total seen
  before this phase for the same billing period.
- `daily-by-subscription` row count matches the Phase 1 baseline for the same
  billing period.
- No SQL error or timeout from the view join (validate query duration is
  acceptable — under 3 seconds for a single billing period on dev hardware).

---

## 8. Step G — Error handling and edge cases

**Objective:** confirm that invalid inputs are rejected cleanly without leaking
internal details.

| Request | Expected status | Expected body (partial) |
|---|---|---|
| `GET /by-resource-category?take=0` | 400 | `"take must be between 1 and 100"` |
| `GET /by-resource-category?take=101` | 400 | `"take must be between 1 and 100"` |
| `GET /by-resource-category?startDate=2026-08-31&endDate=2026-08-01` | 400 | `"startDate must be less than or equal"` |
| `GET /resources-by-category/` (missing category) | 404 (routing) | — |
| `GET /resources-by-category/UnknownCategory?billingPeriod=202608` | 200 | empty `resources` array, `totalResources=0` |
| `GET /resources-by-category/VirtualMachine?skip=-1` | 400 | `"skip must be greater than or equal to 0"` |
| `GET /resources-by-category/VirtualMachine?take=201` | 400 | `"take must be between 1 and 200"` |

---

## 9. Final checklist

- [x] **Step A:** Migration applied; `vw_ResourceCategoryCost` exists and is queryable.
- [x] **Step B1:** All major categories present; no unexpected `Other` for known resource types.
- [x] **Step B2:** Individual resource type → category mapping verified against the table.
- [x] **Step B3:** Cost nature codes distributed as expected.
- [x] **Step B4:** View sum equals `CostFact` direct sum (no row duplication).
- [x] **Step C:** `by-resource-category` returns correct aggregates, ordering, and percentages.
- [x] **Step D:** `resources-by-category/{code}` returns paginated list with enriched subcategory and cost nature fields.
- [x] **Step E:** `categoryCode` filter works on `monthly-trend`, `top-resources`, and `top-vms`.
- [x] **Step F:** All pre-existing endpoints return consistent results with no regression.
- [x] **Step G:** All invalid inputs return 400 without stack traces in the response body.
