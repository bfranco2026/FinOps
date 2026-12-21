# Plano: dashboard "Custo por VM" (VMInventory → FinOps)

## Contexto

Hoje o custo mensal por VM sai do **VMInventory**, um processo manual (PowerShell + Python) executado depois do dia 5, que gera `Reports\Cost_per_VM_<yyyy-MM>.xlsx`:

1. [Run-MonthlyVMCost.ps1](../../VMInventory/Run-MonthlyVMCost.ps1) lista as VMs (`Get-AzVM`) e monta o mapa VM x vault (`Get-AzRecoveryServicesBackupItem`).
2. [Get-AzureVMFocusInventory.ps1](../../VMInventory/Get-AzureVMFocusInventory.ps1) gera o `VMResources.csv`, que liga cada VM a seus discos (com SizeGB), NIC, IP público etc.
3. [build_vm_cost_report.py](../../VMInventory/build_vm_cost_report.py) lê os exports FOCUS locais, aloca o custo de cada VM em 11 categorias e grava o Excel.

O FinOps **já ingere os mesmos exports** no SQL: `saprodlogseastus/exports/<sub>-focus-cost`, FOCUS 1.2, `MonthToDate`, `OverwritePreviousReport` (confirmado nos `manifest.json`). Trazer essa alocação para o FinOps transforma o relatório mensal em um dashboard que:

- mostra **qualquer mês consolidado** sem rodar nada e sem guardar arquivos localmente;
- exporta para **CSV** as duas visões que importam: **Summary** e **Cost_per_VM**.

### Diretriz principal: precisão

> O dashboard mostra **somente meses consolidados**. Ele não exibe o mês corrente, não exibe valores parciais e não usa estimativas para fechar números. Todo valor exibido tem que vir de cobrança real do export FOCUS e tem que bater com o total faturado.

Consequências diretas:
- O mês corrente (MTD) **não aparece** na tela nem nos CSVs. Também não há rateio "por dias decorridos" da compra de reserva.
- Um mês só fica disponível depois que é **declarado consolidado** por um critério objetivo (seção 3.2.3). Antes disso, a API não o retorna.
- Nenhum centavo pode sumir. Todo custo do mês está alocado a uma VM ou aparece em Unallocated com um motivo. A **Diferença tem que ser 0** (tolerância de arredondamento: US$ 0,01). Se não for, o mês fica marcado como **inconsistente** e não é publicado.
- Os critérios de rateio que já existem no VMInventory continuam valendo (por exemplo, backup storage proporcional ao GB provisionado). Mas a tela e o CSV dizem **explicitamente** que são critérios de rateio, e não custo medido. Ver a seção 1.1.

**Escopo (decidido):**
- O dashboard reproduz as abas **Summary** e **Cost_per_VM**, e as duas podem ser exportadas em CSV.
- As outras abas (Resource_Detail, Reservations, Backup_Vaults, ASR, Unallocated e Methodology) **não** viram telas. A lógica delas continua sendo calculada, porque alimenta as colunas da Cost_per_VM e o "Unallocated" do Summary.
- O VMInventory **continua** sendo executado manualmente, como referência para comparar os números (paridade).

---

> **Status (21/12/2026):** implementado no branch `feature/vm-cost-dashboard` (banco, coletor, API e frontend). Pendente em produção: aplicar a migration, executar a Fase 0 com o app registration e a recarga da Fase 1. Regras: [Metodologia_Custo_por_VM.md](Metodologia_Custo_por_VM.md).

## 1. O que o VMInventory calcula (regras a preservar)

| Categoria (coluna da Cost_per_VM) | Regra em `build_vm_cost_report.py` | Dados FOCUS usados | Natureza |
|---|---|---|---|
| Compute (PAYG), OS License, Network (VM) | Linhas com `ResourceId` = ID da VM. A categoria vem de `x_SkuMeterCategory`: `License` → OS License; `Bandwidth`/`Virtual Network` → Network | `EffectiveCost`, `x_SkuMeterCategory` | Custo direto |
| Disks, Public IP | Linhas cujo `ResourceId` é um disco ou IP ligado à VM no inventário | `EffectiveCost` | Custo direto |
| Reservation (amortized) | Compra da ordem no mês (`ChargeCategory = Purchase`, `BilledCost`) × horas da VM ÷ horas cobertas pela ordem | `CommitmentDiscountId`, `ConsumedQuantity`, `ChargeCategory` | Rateio por uso medido |
| Backup - protected instance | Meter "Protected…" do vault dividido igualmente entre as VMs mapeadas ao vault | `SkuMeter`, mapa VM x vault | **Rateio (critério)** |
| Backup - storage | Demais meters do vault, proporcionais ao GB de disco provisionado da VM | `SkuMeter`, SizeGB dos discos | **Rateio (critério)** |
| Backup - restore points | `restorepointcollections/azurebackup_<vm>_<id>` | `ResourceId` | Custo direto |
| ASR - replica disks | Disco `<disco origem>-ASRReplica` na subscription "Disaster Recovery" | `ResourceName`, `SubAccountName` | Custo direto |
| ASR - vault license | Meter "VM Replicated to Azure" dividido igualmente entre as VMs com réplica | `SkuMeter`, `ConsumedQuantity` | **Rateio (critério)** |
| **Unallocated** | Tudo o que sobra, com um motivo (órfão, VM fora do inventário, teste de DR, serviço compartilhado…) | — | — |

O **Summary** mostra: total alocado, total não alocado, total contabilizado, `BilledCost` total e a **Diferença**; a quebra por categoria; e o Top 10 de VMs.

### 1.1 Rateio x custo medido

Três categorias não são custo medido por VM, porque o export não traz o custo por VM: Backup - protected instance, Backup - storage e ASR - vault license. Para elas:
- **Mantém-se** a regra do VMInventory, para que o total do vault continue 100% atribuído e a paridade seja possível.
- A tela marca essas colunas com um ícone "rateio" e um tooltip com a regra. O CSV do Summary traz a coluna `Basis` (`Direct` / `Usage-based` / `Allocation rule`) na quebra por categoria.
- A soma por categoria é exata (é o custo real do vault). O que é critério é só a **divisão entre as VMs**.

### 1.2 Fatos verificados nos exports (nov/2026)

- As linhas de uso cobertas por reserva têm **`EffectiveCost = 0`** (`x_AmortizationClass = "Amortized Charge"`). Ou seja, os exports **não trazem a amortização**. Por isso, a regra "compra × participação de horas" do VMInventory é obrigatória no FinOps. Somar `EffectiveCost` não basta.
- As compras de reserva vêm como `Purchase`/`Recurring` **só no export `swmintl-focus-cost`**: 27 linhas, US$ 2.918,78 em nov. Total faturado no mês: `BilledCost` US$ 24.297,87; `EffectiveCost` US$ 21.379,09. A diferença é exatamente o valor das compras.
- As compras são cobradas **na data de aniversário de cada ordem**, não no dia 1. Em nov houve 18 ordens no dia 01, 4 no dia 06 e 5 no dia 29. Esse é o motivo principal para não exibir o mês corrente: a compra de parte das ordens só aparece no fim do mês.
- Todas as compras têm `SubAccountId` preenchido, então o DELETE de overwrite do `usp_MergeStagingToFact` as cobre.
- A deduplicação atual por `RowHash` descarta 61 linhas em nov (US$ 24,00 de Microsoft Copilot Studio), iguais em todos os campos do hash. **Decisão: o RowHash não é alterado neste módulo**, para não mudar os números dos dashboards existentes. O efeito no dashboard novo é só no total faturado (não é custo de VM) e fica documentado como divergência conhecida em relação ao VMInventory. Corrigir o hash é uma decisão separada, que afeta todos os dashboards.
- Nos manifests de nov, a última execução de cada export foi entre 03/12 e 04/12, sempre com `endDate = 2026-11-30`.

---

## 2. Lacunas no FinOps

| Item | Situação hoje | O que falta |
|---|---|---|
| Ingestão dos exports | ✔ Os mesmos exports, com overwrite MonthToDate ([usp_MergeStagingToFact.sql](../Data/AzureFinOps.Data-Modulo0/Sql/Programmability/usp_MergeStagingToFact.sql)) | — (RowHash mantido; ver 1.2) |
| `ConsumedQuantity` | No staging, mas **não chega** ao `cost.CostFact` | Levar para a fato |
| `SkuMeter`, `x_SkuMeterCategory` | **Não estão** no `FOCUS_COLUMNS` do coletor nem no staging/fato | Adicionar nos dois |
| Fechamento do mês | `IngestionLog` não guarda o nome do export nem o `endDate`/`submittedTime` do run | Novas colunas para decidir quando o mês está consolidado |
| Inventário de VMs | `cost.AzureInventory` tem a VM (SKU, licença), mas **sem tags Application/Env** e **sem relações** VM ↔ disco/IP | Nova tabela de relações, com histórico |
| Mapa VM x vault | Não existe | Coletar via Resource Graph |
| Motor de alocação | Não existe | Novo módulo no coletor |
| API e tela | Só o "Top VMs" bruto ([CostsController.cs:173](../Backend/AzureFinOps.Api/Controllers/CostsController.cs#L173)) | Novo controller e novo dashboard |
| Testes automatizados | **Não existe** estrutura de testes (nem pytest, nem projeto de testes .NET) | Criar as duas |
| Parâmetros de linha de comando do coletor | O coletor não usa `argparse` | Criar para `--recompute` |

---

## 3. Desenho da solução

```
Coletor (Task diária, já existente)
  1. FOCUS → staging → CostFact            (+ ConsumedQuantity, SkuMeter, SkuMeterCategory)
                                            IngestionLog + ExportName, RunStartDate, RunEndDate, RunSubmittedUtc
  2. Resource Graph → AzureInventory        (já existe)
  3. Resource Graph → VmInventorySnapshot / VmResourceRelation / VmBackupItem   (NOVO, snapshot diário)
  4. vm_cost_allocation.py                  (NOVO)
       a. decide quais meses estão consolidados (3.2.3)
       b. calcula só esses meses, e só se o mês ainda não foi calculado
          ou se chegou um run mais novo do export depois do último cálculo
       c. grava VmCostAllocation / VmCostUnallocated / VmCostPeriodSummary
       d. publica o mês apenas se Difference = 0 (±0,01)
API  /api/v1/vm-costs/*  ── lê só meses com Status = 'Published' (consulta rápida, sem cálculo na requisição)
Angular  /vm-cost-dashboard  ── Summary + Cost_per_VM + export CSV
```

### 3.1 Banco (migration nova em `AzureFinOps.Data-Modulo0`)

1. **FOCUS:**
   - `cost.Focus_Staging` ganha `SkuMeter` e `x_SkuMeterCategory` (`nvarchar(256)` e `nvarchar(128)`; os maiores valores medidos em nov foram 109 e 28 caracteres).
   - `cost.CostFact` ganha `ConsumedQuantity decimal(38,10)`, `SkuMeter` e `SkuMeterCategory`.
   - [usp_MergeStagingToFact.sql](../Data/AzureFinOps.Data-Modulo0/Sql/Programmability/usp_MergeStagingToFact.sql) passa a gravar as novas colunas.
   - **O `RowHash` não muda** (decisão: não alterar os números dos dashboards existentes). As colunas novas não entram no hash.
   - As linhas já carregadas não têm as colunas novas, porque o MERGE só insere. Elas são preenchidas pela recarga da Fase 1, que regrava as mesmas linhas com os mesmos valores.
2. **Controle de runs** (para o fechamento):
   - `cost.IngestionLog` ganha `ExportName`, `RunStartDate`, `RunEndDate` e `RunSubmittedUtc` (vindos de `exportConfig.exportName` e de `runInfo` do manifest), mais `HasVmCostColumns` (1 = blob carregado já com as colunas novas). Blobs já ingeridos recebem os metadados do run sem recarga; `HasVmCostColumns` só vira 1 com a recarga.
3. **Inventário de VM com histórico** (snapshot diário; a chave inclui `SnapshotDate`):
   - `cost.VmInventorySnapshot`: SnapshotDate, VmResourceId (lower), VmName, SubscriptionId/Name, ResourceGroup, Location, Size, TagApplication, TagEnv.
   - `cost.VmResourceRelation`: SnapshotDate, VmResourceId, ResourceId (lower), Relation (`OS_DISK`, `DATA_DISK`, `PUBLIC_IP`), ResourceName, DiskSizeGB.
   - `cost.VmBackupItem`: SnapshotDate, VaultName, VaultSubscription, ProtectedItemName, SourceResourceId (VM, lower), ProtectionState.
   - Retenção: os snapshots ficam guardados (são pequenos), para que cada mês use o inventário **daquele mês**.
4. **Resultado da alocação** (substituído por mês a cada cálculo):
   - `cost.VmCostAllocation`: BillingPeriod, VmResourceId, Category, ResourceId, ResourceName, Cost, Note.
   - `cost.VmCostUnallocated`: BillingPeriod, Reason, SubscriptionName, ResourceType, ResourceName, Cost.
   - `cost.VmCostPeriodSummary`:
     - Valores: BillingPeriod, TotalBilled, Allocated, Unallocated, Difference.
     - Fechamento: Status (`Published` / `Inconsistent`), StatusMessage, ClosedOnDate, ComputedAtUtc, SourceRunsJson (export, runId, submittedTime de cada um), InventoryCoverage, InventorySnapshotFrom/To (ver 3.2.4).
     - Alertas: ReservationOrdersWithoutPurchaseJson (lista).
   - `cost.VmCostPeriodVm`: VMs consideradas no mês (inclusive sem custo), com nome, subscription, RG, Application, Env e Size usados na tela.
5. **View `cost.vw_VmCostPerVm`**: pivota a `VmCostAllocation` nas 11 colunas, mais `VmTotal` e `TotalExclAsr`. Nome, subscription, RG, Application, Env e Size vêm de `VmCostPeriodVm`. É a base da tela e do CSV.
6. **Permissões:** acrescentar os GRANTs ao usuário do coletor (ver o [Plano_Modernizacao_Seguranca.md](Plano_Modernizacao_Seguranca.md), Fase 2):
   - `INSERT` nas tabelas de snapshot;
   - `INSERT, DELETE` nas tabelas de resultado (o mês é regravado inteiro a cada cálculo);
   - `UPDATE` na `VmCostPeriodSummary`.

### 3.2 Coletor ([collect_azure_costs.py](../Data/AzureFinOps.Collect-Modulo1/collect_azure_costs.py))

#### 3.2.1 FOCUS e inventário

- Acrescentar `SkuMeter` e `x_SkuMeterCategory` em `FOCUS_COLUMNS` (linha 79). Gravar `ExportName`, `RunStartDate`, `RunEndDate` e `RunSubmittedUtc` no `IngestionLog`.
- Nova função `sync_vm_inventory_snapshot(conn)`, no padrão de `sync_resource_inventory`, reutilizando `invoke_resource_graph_query` e `parse_resource_graph_subscriptions`. O Resource Graph substitui os cmdlets `Az.*` e o login interativo do VMInventory:
  - **VMs:** `resources | where type =~ 'microsoft.compute/virtualmachines'` → nome, size, tags `Application` e `Env`, `osDisk.managedDisk.id` e `dataDisks[].managedDisk.id`.
  - **Discos:** `resources | where type =~ 'microsoft.compute/disks'` → id, `diskSizeGB` e `managedBy`.
  - **IP público:** `resources | where type =~ 'microsoft.network/networkinterfaces'` → `properties.virtualMachine.id` e `ipConfigurations[].properties.publicIPAddress.id`.
  - **Mapa de backup:** `recoveryservicesresources | where type =~ 'microsoft.recoveryservices/vaults/backupfabrics/protectioncontainers/protecteditems'` com `properties.backupManagementType == 'AzureIaasVM'` → vault, `friendlyName`, `sourceResourceId` e `protectionState`. A consulta **não filtra por estado**: o VMInventory considera Protected, BackupsSuspended e ProtectionStopped (80, 19 e 15 itens em nov), porque o vault cobra por todos eles.
  - Subscriptions das VMs: as mesmas do VMInventory (Production, Infrastructure, SWMINTL Azure Subscription, Dev/Test), configuráveis por `VM_COST_SUBSCRIPTIONS`. A subscription de DR vem de `VM_COST_DR_SUBSCRIPTION` (padrão "Disaster Recovery").

#### 3.2.2 Motor de alocação (`vm_cost_allocation.py`)

**Porta** das seções 1 a 6 de [build_vm_cost_report.py](../../VMInventory/build_vm_cost_report.py) (linhas 99-205). Os CSVs de entrada viram consultas SQL e o Excel vira gravação nas tabelas da 3.1. Os nomes das categorias e os textos de motivo ficam **idênticos**, para facilitar a comparação com o VMInventory.

- **Entrada:** linhas da `CostFact` do BillingPeriod (todas as subscriptions, inclusive DR e as compras do export swmintl) e a **união** dos snapshots de VM, relações e backup do mês: um disco ligado à VM em qualquer dia do mês conta para ela.
- **Fidelidade ao script:**
  - O tipo do recurso é extraído do `ResourceId` (`/providers/<ns>/<tipo>`), em minúsculas, como no script. **Não** usar `CostFact.ResourceType`, que é o nome de exibição do FOCUS.
  - Todas as comparações de `ResourceId` são feitas em minúsculas.
  - O VMInventory usa o **nome da VM** como chave (vault, restore points, ASR). O FinOps usa `VmResourceId` como chave e o nome só para casar restore points (`azurebackup_<vm>_<id>`) e itens de backup sem `sourceResourceId`. Em nov não havia nomes de VM duplicados. Se aparecerem duplicados, o caso vai para Unallocated com o motivo "Ambiguous VM name" em vez de ser atribuído por suposição.
- **Correção em relação ao script (nenhum custo pode sumir):** em [build_vm_cost_report.py:180-186](../../VMInventory/build_vm_cost_report.py#L180-L186), as linhas "VM Replicated to Azure" são marcadas como usadas mesmo quando nenhuma VM tem réplica no mês. Nesse caso o custo desaparece e a Diferença deixa de ser 0. E, quando há VMs com réplica mas nenhuma linha de licença, o script quebra (`iloc[0]`). No FinOps:
  - sem VMs com réplica, o custo vai para Unallocated com o motivo "ASR license with no replicated VM in inventory";
  - sem linhas de licença, a categoria fica com 0, sem erro.
  - A diferença em relação ao VMInventory é documentada na metodologia.
- **Reservas (mês consolidado):** a regra é exatamente a do VMInventory. As ordens com uso no mês mas sem compra no mês (`orders_no_purchase`) não recebem custo estimado. Elas vão para `ReservationOrdersWithoutPurchase` e aparecem como **alerta** no Summary.
- **Recálculo:** a cada execução, o motor calcula os meses consolidados que:
  - ainda não têm resultado; ou
  - têm algum run de export com `RunSubmittedUtc` posterior ao `ComputedAtUtc` do resultado (correção tardia da Microsoft).

  Também pode ser executado isolado, com `--recompute 202611`. O coletor ganha `argparse` para isso.
- **Erros:** falhas da alocação usam um contador próprio, `vm_cost_error`, no resumo da execução. Elas **não** invalidam a carga FOCUS, mas fazem a Task terminar com exit code 2, como os outros erros.

#### 3.2.3 Critério de mês consolidado

Um BillingPeriod M está **consolidado** quando as duas condições são verdadeiras:

1. Para cada export esperado (`VM_COST_EXPORTS`, padrão: os 5 `*-focus-cost`), o run **mais recente** no `IngestionLog` tem todas as parts `DONE`, `RunEndDate` = último dia de M e `RunSubmittedUtc` posterior ao fim de M; e a `CostFact` de M contém exatamente esses runs.
2. A data atual é ≥ o dia `VM_COST_CLOSE_DAY` (padrão **6**) de M+1. É o momento em que o Azure deixa de reemitir o export do mês anterior: em nov, as últimas execuções foram em 03 e 04/12. O VMInventory usa a mesma regra ("rodar depois do dia 5").

Se a condição 1 falhar depois da data de corte (um export não chegou), o mês **não** é publicado, e o log registra um WARNING com os exports que faltam.

#### 3.2.4 Inventário de meses anteriores ao início dos snapshots

Ago–nov/2026 são anteriores ao início do snapshot diário. Para esses meses não existe inventário do próprio mês: o Excel de nov do VMInventory usou um snapshot de 18/12. Para não haver suposição escondida:
- esses meses são calculados com o primeiro snapshot posterior ao mês (mesma condição do VMInventory) e recebem `InventoryCoverage = 'LaterSnapshot'`;
- a tela mostra uma faixa "Inventário de referência: snapshot de dd/mm/aaaa (posterior ao mês)", e o CSV do Summary traz a mesma informação;
- meses com snapshot em todos os dias: `Full`; meses com snapshot só em alguns dias (falha do coletor): `Partial`, usando a união dos dias disponíveis, e a tela informa o intervalo.

### 3.3 API (.NET 8)

Seguir o padrão em camadas existente (`ICostQueryService` → `CostQueryService`, DTOs em `Application/Costs/Models`):

- Application: `VmCosts/Abstractions/IVmCostQueryService.cs`, `VmCosts/Models/VmCostSummaryDto.cs`, `VmCostPerVmDto.cs` e `VmCostQueryParameters.cs` (billingPeriod, subscriptionName, application, env, search, sort, skip, take).
- Infrastructure: `VmCosts/VmCostQueryService.cs`, lendo `vw_VmCostPerVm` e `VmCostPeriodSummary`, **sempre com o filtro `Status = 'Published'`**. Registrar em [ServiceCollectionExtensions.cs](../Backend/AzureFinOps.Infrastructure/DependencyInjection/ServiceCollectionExtensions.cs).
- `Controllers/VmCostsController.cs`, base `/api/v1/vm-costs`:

  | Endpoint | Conteúdo |
  |---|---|
  | `GET /periods` | Meses publicados, com ClosedAtUtc, ComputedAtUtc e InventoryCoverage |
  | `GET /summary?billingPeriod=` | Blocos do Summary, quebra por categoria (com `Basis`), Top 10, alertas e tendência dos últimos 12 meses publicados |
  | `GET /per-vm?billingPeriod=&...` | Linhas da Cost_per_VM, paginadas e filtráveis, mais a linha de Total |
  | `GET /summary/export.csv` | CSV do Summary |
  | `GET /per-vm/export.csv` | CSV da Cost_per_VM (todas as linhas do filtro, sem paginação) |

- Um `billingPeriod` que não está publicado (mês corrente, mês não consolidado ou inconsistente) retorna **404** com a mensagem "Período não consolidado". A API nunca calcula nem devolve valores parciais.
- CSV:
  - UTF-8 com BOM, separador `;` e **vírgula decimal**, sem separador de milhar, 6 casas (abre direto como número no Excel pt-BR; com ponto decimal o valor abriria como texto).
  - Cabeçalhos iguais aos do Excel atual: `VM`, `Subscription`, `Resource group`, `Application`, `Env`, `Size`, as 11 categorias, `VM Total` e `Total excl. ASR`.
  - Nomes dos arquivos: `Cost_per_VM_<yyyy-MM>.csv` e `VM_Cost_Summary_<yyyy-MM>.csv`.
  - Gerado em streaming.
  - O CSV do Summary inclui uma linha com a origem: os runs de export usados e a data do cálculo.

### 3.4 Frontend (Angular 22 + Tailwind + ECharts)

- Rota `vm-cost-dashboard` em [app.routes.ts](../Frontend/src/app/app.routes.ts) e link no menu ([app.html](../Frontend/src/app/app.html)).
- `features/dashboard/vm-cost-dashboard.component.{ts,html}`, `core/services/vm-cost-api.service.ts` e `core/models/vm-cost.models.ts`, no mesmo padrão de `reservations-dashboard` e `cost-api.service`. Seguir `.github/Skills/enterprise-dashboard-ui`.
- **Seletor de mês próprio**, alimentado por `GET /periods`. O padrão é o último mês publicado. O `monthKey` do [FiltersService](../Frontend/src/app/core/services/filters.service.ts) começa no mês corrente, que nunca é publicado. Por isso, a tela não usa esse valor diretamente: se o mês do filtro global não estiver publicado, a tela cai para o último mês publicado e avisa. O filtro de subscription do FiltersService continua sendo usado.
- **Seção Summary:**
  - Faixa de status: "Mês consolidado em dd/mm/aaaa · calculado em dd/mm/aaaa hh:mm". Quando `InventoryCoverage = 'LaterSnapshot'`, a faixa mostra o aviso de inventário de referência.
  - KPI cards: Alocado a VMs, Não alocado, Total faturado e Diferença (sempre 0,00 nos meses publicados).
  - Alertas, quando houver: ordens de reserva com uso e sem compra no mês.
  - Barra ou donut da quebra por categoria (11 categorias), com as categorias de rateio identificadas.
  - Linha empilhada dos últimos 12 meses publicados: é a vantagem sobre o Excel.
  - Tabela Top 10 VMs.
  - Botão **Exportar CSV**.
- **Seção Cost_per_VM:**
  - Tabela com as 11 colunas de categoria, `VM Total` e `Total excl. ASR`, linha de total no rodapé, ordenação, busca por nome e filtros por subscription, Application e Env. As colunas de rateio têm o ícone e o tooltip da seção 1.1.
  - Botão **Exportar CSV**, que respeita os filtros.
  - Opcional: clicar na VM abre um gráfico da evolução mensal dela (só meses publicados).
- Valores em USD, como no Excel.

### 3.5 Documentação

- Atualizar o [Readme.md do coletor](../Data/AzureFinOps.Collect-Modulo1/Readme.md) e o [PRODUCAO_COLETA.md](../Data/AzureFinOps.Collect-Modulo1/PRODUCAO_COLETA.md) com:
  - as novas variáveis: `VM_COST_SUBSCRIPTIONS`, `VM_COST_DR_SUBSCRIPTION`, `VM_COST_EXPORTS`, `VM_COST_CLOSE_DAY`;
  - a etapa de alocação, o critério de fechamento e o `--recompute`;
  - o procedimento para um mês marcado como `Inconsistent`.
- Criar uma página de metodologia (`FinOps/Docs/Metodologia_Custo_por_VM.md`) com:
  - o conteúdo da aba Methodology do Excel;
  - a classificação direto / uso medido / rateio de cada categoria;
  - o critério de mês consolidado;
  - as diferenças conhecidas em relação ao VMInventory (correção do ASR e chave por `VmResourceId`).
- Permissões: o app registration já tem Reader nas subscriptions, o que basta para o Resource Graph (`resources` e `recoveryservicesresources`). Confirmar na Fase 0.

---

## 4. Fases

| Fase | Entrega |
|---|---|
| 0. Validação | Rodar as 4 consultas do Resource Graph com o app registration do FinOps e conferir a contagem contra `VMList.csv` (74 VMs), `VMResources.csv` e `VaultMap.csv` (114 itens) de 2026-11 |
| 1. Dados FOCUS | Migration das colunas, colunas do IngestionLog, coletor e procedure (RowHash inalterado). Recarga de ago–nov/2026 pelo runbook de [PRODUCAO_COLETA.md §9](../Data/AzureFinOps.Collect-Modulo1/PRODUCAO_COLETA.md), fora do horário de uso, para preencher as colunas novas. Conferir, por subscription e mês, que `COUNT(*)`, `SUM(BilledCost)` e `SUM(EffectiveCost)` da fato são **iguais antes e depois** da recarga (os dashboards existentes não podem mudar) |
| 2. Inventário | Tabelas de snapshot e `sync_vm_inventory_snapshot`. Começar a acumular histórico o quanto antes, porque cada dia sem snapshot é um dia sem inventário real |
| 3. Alocação | `vm_cost_allocation.py`, critério de fechamento e tabelas de resultado. Paridade com o VMInventory (seção 5) |
| 4. API | Controller, serviço e CSV |
| 5. Frontend | Dashboard e export |
| 6. Operação | Documentação; rodar em paralelo com o VMInventory por 2 fechamentos de mês |

---

## 5. Verificação

1. **Dashboards existentes inalterados (pré-requisito):** antes e depois da recarga da Fase 1, `COUNT(*)`, `SUM(BilledCost)` e `SUM(EffectiveCost)` da `CostFact` por subscription e mês são idênticos.
2. **Paridade em mês fechado (principal):** para 2026-11, rodar o VMInventory (`.\Run-MonthlyVMCost.ps1 -Month 2026-11 -SkipInventory -SkipVaultMap`) e comparar com `GET /api/v1/vm-costs/per-vm?billingPeriod=202611` (ou com o CSV exportado):
   - O total faturado, o total alocado e o não alocado batem com o Summary do Excel (tolerância de US$ 0,01).
   - Por VM e por categoria, a diferença é ≤ US$ 0,01.
   - Só se aceitam divergências documentadas: (a) diferença entre o snapshot de inventário usado pelo VMInventory e o do FinOps; (b) a correção do ASR (seção 3.2.2); (c) as linhas descartadas pelo RowHash atual (US$ 24,00 em nov, fora das VMs). Cada uma é listada com valor.
3. **Reconciliação:** em todo mês publicado, `Allocated + Unallocated = TotalBilled` (|Difference| ≤ US$ 0,01). Um mês fora disso fica `Inconsistent` e não aparece na API. Há um teste específico para isso.
4. **Mês corrente e mês não consolidado:** em dez/2026, `GET /periods` não lista 202612, e `GET /summary?billingPeriod=202612` retorna 404. Em 03/01/2027, 202612 ainda não aparece. A partir de 06/01/2027, com os 5 exports com `RunEndDate = 2026-12-31`, ele aparece.
5. **Correção tardia:** simular um run novo de um export de um mês já publicado. Na execução seguinte o mês é recalculado, e `ComputedAtUtc` e `SourceRunsJson` mudam.
6. **Histórico:** escolher ago, set, out e nov/2026 no seletor de mês. Cada mês carrega sem novo processamento, e a tendência de 12 meses é igual à soma de cada mês.
7. **CSV:** os dois arquivos abrem no Excel pt-BR com as colunas corretas, a soma da coluna `VM Total` é igual ao card "Alocado a VMs", e o filtro aplicado na tela é respeitado.
8. **Testes automatizados (estrutura nova):**
   - pytest para `vm_cost_allocation.py`, com um recorte pequeno dos exports em `VMInventory/exports Focus` como fixture, comparando com o resultado do `build_vm_cost_report.py` para os mesmos dados. Inclui casos para: Diferença = 0, ASR sem VMs replicadas, ordem de reserva sem compra e nome de VM duplicado.
   - Teste do critério de fechamento (datas e exports faltando).
   - Testes de integração da API para `/periods`, `/summary`, `/per-vm`, os dois CSVs e o 404 de período não publicado.

---

## 6. Impacto em módulos existentes

Nenhum. As alterações em tabelas existentes são só colunas novas anuláveis (`CostFact`, `Focus_Staging`, `IngestionLog`), sem `SELECT *` nas views nem na API. O `RowHash` e os valores carregados não mudam. Rota, menu, controller e serviço são novos; o `FiltersService` não é alterado.

## 7. Decisões

| # | Decisão | Recomendação |
|---|---|---|
| 1 | Ago–nov/2026 não têm inventário do próprio mês | Implementado com a recomendação: publicar com a marcação `LaterSnapshot` |
| 2 | Dia de corte do fechamento (`VM_COST_CLOSE_DAY`) | Implementado com o padrão 6 (configurável) |
| 3 | RowHash | Mantido como está |
