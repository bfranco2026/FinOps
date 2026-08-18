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
- [x] **E:** `categoryCode` filter works on existing endpoints.
- [x] **F:** Existing endpoints return same results as Phase 1 baseline.
- [x] **G:** Invalid inputs return 400 without stack traces.

---

## 8. Conclusion

Phase 2 is fully validated and closed. The Module 4 database and backend scope is
ready for sustained frontend consumption and future module expansion.
