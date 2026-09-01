# 🌐 AzureFinOps — Planejamento Modular do Projeto

> Documento validado e reorganizado em módulos, para evolução incremental.
> Base: Export FOCUS → Blob Storage → Ingestão → SQL Server → API .NET 8 → Angular.
> Autor: Bruno Franco — IT Specialist (SWM Brasil)
> Status: Módulos 0 a 7 finalizados em V1; fase de expansão iniciada.

---

## 🎯 Princípios do projeto (regras que não mudam)

1. **Evolução modular**: cada módulo é entregável e testável de forma isolada.
2. **Fundação primeiro**: nada de dashboard antes de ter dado confiável no banco.
3. **Zero dependência externa em runtime**: sem CDN, fontes ou libs remotas.
   Tudo empacotado localmente (frontend e backend). **Todos os gráficos são
   criados nativamente nos dashboards Angular** (sem Power BI / Grafana).
4. **Idempotência e rastreabilidade**: toda ingestão é reprocessável sem duplicar.
5. **Segurança desde o início**: autenticação corporativa (Windows Auth / Entra ID).
6. **Padrão FOCUS**: base de dados nasce alinhada ao schema FOCUS (multi-cloud ready).
7. **Versionamento de banco híbrido**:
   - **EF Core migrations** → ambientes **já em uso** (evolução incremental).
   - **Schema exportado (script SQL)** → **novos ambientes** (bootstrap rápido).

---

## 🗺️ Visão geral da arquitetura (atualizada)

```text
Azure Cost Management
   │  (Export FOCUS por subscription, diário)
   ▼
Blob Storage  (container: cost-exports / focus)
   │  manifest.json + parts (CSV ou Parquet)
   ▼
Ingestão (Python OU PowerShell)     ← Módulo 1
   │  lê manifest → normaliza → staging → merge
   ▼
SQL Server (schema cost)            ← Módulo 0
   │  staging → CostFact → views
   ▼
API REST .NET 8 + EF Core          ← Módulo 2
   │
   ▼
Frontend Angular + TypeScript      ← Módulo 3+
   │  Tailwind / Angular Material / ECharts (locais)
   │  TODOS os gráficos nativos no dashboard
   ▼
Usuário Final
```

---

## 🧩 Estratégia de versionamento do banco (decisão fixada)

O projeto usa **duas trilhas complementares** para o mesmo schema:

| Cenário | Ferramenta | Como funciona |
|---------|-----------|---------------|
| **Ambiente já em uso** | **EF Core migrations** | `Add-Migration` / `Update-Database` aplicam deltas incrementais com histórico e rollback. |
| **Ambiente novo** | **Schema exportado (script SQL)** | Um `.sql` gerado a partir do estado atual sobe o banco do zero rapidamente. |

**Fluxo recomendado para manter os dois em sincronia:**
```text
1. Alterar o modelo EF Core (entidades/DbContext)
2. Add-Migration <Nome>            → gera a migration
3. Update-Database                 → aplica em ambiente existente
4. Script-Migration -Idempotent    → exporta o schema completo/idempotente
   (ou dotnet ef migrations script) → usado em NOVOS ambientes
5. Versionar o .sql exportado junto com a migration no Git
```

> Regra: o **script SQL exportado é sempre gerado a partir das migrations**, nunca
> editado à mão, para evitar divergência (drift) entre novos e antigos ambientes.

> Observação sobre objetos "não-tabela": views, funções e procedures (ex.:
> `fn_ExtractResourceGroup`, `usp_MergeStagingToFact`, as 3 views) devem ser
> versionados como **migrations customizadas** (`migrationBuilder.Sql(...)`) para
> entrarem tanto no EF quanto no script exportado.

---

## 📦 Estrutura em módulos

### Módulo 0 — Fundação de Dados (SQL Server) ✅ FINALIZADO
**Objetivo:** base confiável, tipada e idempotente.
- Schema `cost` (staging, `CostFact`, `IngestionLog`).
- Função `fn_ExtractResourceGroup`, procedure `usp_MergeStagingToFact`.
- Views: diário por subscription, custo por aplicação, chargeback por centro de custo.
- **Versionamento**: modelado no EF Core; views/procedures via `migrationBuilder.Sql`.
- **Entregáveis**:
  - Migrations EF Core (ambientes em uso).
  - `schema.sql` exportado via `dotnet ef migrations script --idempotent` (novos ambientes).
- **Pré-requisito crítico**: padronização de **tags** (Application, CostCenter,
  Environment, Owner) em todos os recursos Azure.
- **Correções aplicadas (auditoria banco x Python x exports reais)**:
  - A migration `InitialCreate` **não criava de fato** os 5 objetos de
    programmability (function/procedure/3 views) — `SqlResource.Read(...)`
    existia mas nunca era chamado em `Up()`. Corrigido: os 5 `.sql` agora são
    aplicados via `migrationBuilder.Sql(...)` (e removidos em `Down()`).
  - `dotnet ef migrations script --idempotent` envolve cada `migrationBuilder.Sql()`
    num bloco `IF NOT EXISTS(...) BEGIN...END`, o que quebra a regra do T-SQL
    de que `CREATE VIEW/PROCEDURE/FUNCTION` deve ser a primeira instrução do
    batch (erro 111). Corrigido: os 5 `.sql` executam o `CREATE OR ALTER`
    dentro de `EXEC(N'...')` para contornar essa restrição.
  - Adicionados `ProviderName` e `CommitmentDiscountCategory` em `CostFact`
    (entidade + configuração + migration + `usp_MergeStagingToFact`), alinhando
    com o `FocusStaging` e preparando o terreno para multi-cloud e para o
    Módulo 7 (Reservas).
  - `schema.sql` regenerado a partir da migration corrigida (validado que
    contém as tabelas + os 5 objetos).
- **Validação concluída**: migration/`schema.sql` aplicados e validados em
  banco de teste real, conforme evidências em
  [TestPlan_phase1.md](TestPlan_phase1.md).

### Módulo 1 — Coleta / Ingestão (Export → Blob → SQL) ✅ FINALIZADO
**Objetivo:** popular o banco automaticamente todo dia.
- Export FOCUS configurado por subscription (portal / CLI).
- Ingestão via `collect_azure_costs.py` (lê CSV **ou** Parquet).
- Idempotência via `manifest.json` + `RowHash`.
- **Hosting da ingestão**: Azure Function (Timer) **ou** servidor do SQL (Task Scheduler).
- **Entregável**: pipeline diário funcionando + `IngestionLog` populado.
- **Correções aplicadas (auditoria banco x Python x exports reais)**:
  - Os exports reais da Azure Cost Management vêm com `compressionMode: Gzip`
    (`.csv.gz`), mas o parser tentava ler o CSV direto do `BytesIO` sem
    descompactar — falharia em 100% dos casos reais. Corrigido em
    `parse_export_bytes()` (descompacta antes de `pd.read_csv`/`read_parquet`).
  - `BillingPeriod` era extraído de chaves inexistentes no manifest real
    (`billingPeriod`/`dateRange`). Corrigido em `extract_billing_period()`,
    que usa `manifest.runInfo.startDate` com fallback para o padrão de path
    `.../20260801-20260831/...`.
- **Validação concluída**: export real ponta a ponta, idempotência,
  reconciliação e validação de views executadas com sucesso — ver
  [TestPlan_phase1.md](TestPlan_phase1.md).

### Módulo 2 — Backend / API (.NET 8 + EF Core) ✅ IMPLEMENTADO (V1+) 
**Objetivo:** expor os dados do banco de forma segura e performática.
- API REST .NET 8, EF Core (read-mostly sobre as views).
- Autenticação **Windows Auth / Entra ID**.
- Endpoints: custo por subscription, por RG, por serviço, por aplicação, forecast.
- Paginação, cache e payloads enxutos (aprendizado do "Análise de Falhas").
- **Entregável**: API documentada (Swagger) hospedada no IIS.
- **Escopo entregue nesta versão:**
  - Solução em camadas: `AzureFinOps.Api`, `AzureFinOps.Application`, `AzureFinOps.Domain`, `AzureFinOps.Infrastructure`.
  - Endpoints implementados:
    - `GET /api/v1/costs/daily-by-subscription`
    - `GET /api/v1/costs/by-application`
    - `GET /api/v1/costs/chargeback-by-cost-center`
    - `GET /api/v1/costs/monthly-trend`
    - `GET /api/v1/costs/monthly-trend-advanced`
    - `GET /api/v1/costs/top-resources`
    - `GET /api/v1/costs/top-vms`
    - `GET /api/v1/costs/azure-forecast-by-subscription`
    - `GET /api/v1/costs/azure-forecast-remaining-year-by-subscription`
    - `GET /api/v1/health`
  - Swagger/OpenAPI ativo em `/swagger` com XML comments.
  - `web.config` incluído para hospedagem no IIS com ASP.NET Core Module.
  - Publicação automatizada validada via `Backend/scripts/publish-iis-site.ps1`.

### Módulo 3 — Dashboard Principal (Angular) ✅ FINALIZADO (V1)
**Objetivo:** primeira tela de valor para o usuário.
- Gasto mês atual, forecast, variação vs mês anterior.
- Top 10 subscriptions / resource groups / serviços.
- **Gráficos nativos com ECharts/Highcharts empacotados localmente** (sem BI externo).
- **Entregável**: dashboard navegável consumindo a API.
- **Escopo entregue nesta versão:**
  - Filtro superior compacto por subscription (único controle de filtro por subscription).
  - Matriz mensal por subscription com seletor de ano e gráfico anual de tendência.
  - Legenda do gráfico anual como elemento visual no rodapé (sem ação de filtro por clique).
  - Gráfico mensal por subscription com seletor de mês.
  - KPIs alinhados ao uso operacional:
    - Mensal: `Actual cost`, `Forecast end of month`, `Saving vs previous month`.
    - Anual: `Actual cost year to date`, `Forecast year end`, `Saving year vs previous year`.
  - Cache local de forecast no frontend e resiliência de carregamento para evitar que falha no forecast anual limpe o forecast mensal.

> Política de baseline: os Módulos 0, 1, 2, 3 e 4 estão considerados finalizados.
> A partir deste ponto, mudanças nesses módulos devem ser tratadas como
> melhoria contínua ou como demanda derivada de módulos posteriores.

---

## 🆕 Atualizações recentes (2026-08)

- Forecast Azure por subscription estabilizado com estratégia preferencial por escopo direto de subscription no backend.
- Endpoint anual de forecast restante do ano disponibilizado para KPI anual (`Forecast year end`).
- Publicação IIS validada para backend + frontend no mesmo artefato de site.
- Plano detalhado de backfill histórico mensal criado em `Docs/Plano_Backfill_Historico_Mensal.md` para preencher 2025 e meses faltantes de 2026 sem interferir no pipeline automático futuro.

### Módulo 4 — Dashboard Recursos por Categoria ✅ FINALIZADO (V1)
- Dashboard dedicado por categoria técnica, integrado ao contexto do Dashboard Principal.
- Escopo entregue:
  - VMs e seus custos.
  - SQL Servers e seus custos.
  - Custos com backups (vault).
  - Custos com storage accounts.
  - Custos com application servers.
  - Custos com rede (firewall, bastion e correlatos).
  - Categoria residual `Other` para itens fora do escopo funcional principal.
- Backend entregue:
  - View `cost.vw_ResourceCategoryCost` para classificação centralizada.
  - Endpoints:
    - `GET /api/v1/costs/by-resource-category`
    - `GET /api/v1/costs/resources-by-category/{categoryCode}`
  - Filtro `categoryCode` habilitado nos endpoints existentes de custos.
- Frontend entregue:
  - Filtros sincronizados por subscription, categoria, ano e mês.
  - Persistência do estado de filtros via query params de URL (`year`, `month`, `sub`, `cat`).
  - Tabela mensal por categoria com destaque de mês selecionado.
  - Gráfico de tendência por categoria estabilizado para recarregamentos sucessivos.
  - Top 10 recursos por categoria em layout premium padronizado com Main Cost.
  - Otimização de performance: cache em memória e redução de chamadas repetidas.
- Validação:
  - Testes consolidados em `Docs/TestPlan_phase2.md`.

#### Definition of Done — Módulo 4

- [x] View `cost.vw_ResourceCategoryCost` criada e aplicada por migration.
- [x] Classificação em 7 categorias principais validada com dados reais.
- [x] Endpoints de categoria implementados e publicados.
- [x] Filtro `categoryCode` aplicado em endpoints legados relevantes.
- [x] Dashboard Angular com tabela, gráfico e Top 10 por categoria.
- [x] Filtros sincronizados e persistidos em URL.
- [x] Correção de comportamento de filtros encadeados (troca de categoria/mês).
- [x] Performance otimizada com cache e redução de requests redundantes.

### Módulo 5 — Dashboard Advisor
- Dashboard dedicado para Azure Hybrid Benefit como primeira entrega do módulo.
- Recomendações de economia para Windows VM, SQL VM, Azure SQL Database e SQL Managed Instance.
- Requer coleta auxiliar via Azure Resource Graph como novo dataset de inventário.
- Azure Monitor fica para uma evolução posterior, sem entrar no MVP inicial.
- A rota será dedicada, mantendo o mesmo shell visual, fontes, espaçamentos, chips e gráficos dos dashboards já finalizados.
- Advisor, RIs e Savings Plans permanecem como extensões compatíveis da mesma base de inventário e correlação.

### Módulo 6 — Dashboards Comparativos
- Mês a mês, período customizado, comparação entre subscriptions/centros de custo.

### Módulo 7 — Dashboard Reservas Azure ✅ FINALIZADO (V1)
- Reservas e Savings Plans contratados, cobertura e taxa de economia efetiva.
- Usa `CommitmentDiscountId` do FOCUS (`BilledCost` vs `EffectiveCost`).
- Inclui análise de cobertura por commitment, recursos consumindo benefício, subutilização,
  expiração em 90 dias e VMs sem cobertura.

**Implementado (V1):**
- Fonte primária: o próprio export FOCUS. Além de `CommitmentDiscountId`, o coletor
  passou a persistir `CommitmentDiscountName`, `CommitmentDiscountStatus` (Used/Unused),
  `CommitmentDiscountQuantity`, `CommitmentDiscountUnit`, `SkuId`, `SkuPriceId` e
  `PricingCategory` — isso já entrega o mapeamento Reserva → Recurso no grão diário,
  sem depender de download manual de CSV.
- Fonte complementar: `Microsoft.Capacity/reservations` e
  `Microsoft.BillingBenefits/savingsPlans` alimentam `cost.AzureCommitment` com o que o
  FOCUS não expõe (vencimento, termo, renovação, quantidade contratada, instance
  flexibility e utilização agregada 1/7/30 dias do portal).
- Views: `cost.vw_CommitmentCoverage`, `cost.vw_CommitmentUtilization` e
  `cost.vw_UncoveredComputeResources`. O inventário reutiliza `cost.AzureInventory`
  (Módulo 5), sem criar uma tabela de recursos paralela.
- API: `/api/v1/commitments`, `/api/v1/commitments/resources` e
  `/api/v1/commitments/uncovered-resources`.
- Frontend: rota `/reservations-dashboard` com KPIs, tabela de commitments com barra de
  utilização, drill-down dos recursos consumidores (Exact Match vs Flexibility), painéis
  de subutilizadas, expirando em 90 dias e VMs sem cobertura.

**Pré-requisito de permissão:** reservas são recursos *tenant-level* com RBAC próprio e
não herdam permissão de subscription. Reader + Cost Management Reader **não** bastam; é
necessário **Reservations Reader em escopo de tenant**. Sem essa role a coleta é ignorada
com warning e o dashboard opera apenas com os dados FOCUS.

### Módulo 8 — Consulta Avançada
- Filtros dinâmicos (tag, região, serviço, período), export para Excel/CSV.

### Módulo 9 — Reports & E-mail
- Relatórios agendados (PDF) e envio por e-mail (chargeback mensal por centro de custo).

### Módulo 10 — Administração & Perfil
- Perfil de usuário, idiomas (i18n), gestão de acesso, parâmetros do sistema.

### Módulo 11 — App Simplificado Mobile
- Visão executiva reduzida (gasto, forecast, alertas) responsiva/PWA.

---

## 🧭 Roadmap sugerido (ordem de execução)

```text
Fase 1 (Fundação)   : Módulo 0  + Módulo 1        → dado confiável no banco
Fase 2 (Exposição)  : Módulo 2                     → API estável
Fase 3 (Valor)      : Módulo 3                     → primeiro dashboard
Fase 4 (Expansão)   : Módulos 5, 6, 7             → análises ricas e dashboard de reservas concluído
Fase 5 (Operação)   : Módulos 8, 9, 10            → consulta, reports, admin
Fase 6 (Mobilidade) : Módulo 11                   → app simplificado
```

**Regra de ouro:** não avançar de fase sem o "Definition of Done" da anterior.

---

## ✔️ Definition of Done por fundação (Fase 1)

- [x] Modelo EF Core criado + primeira migration aplicada.
- [x] Script SQL exportado a partir das migrations (para novos ambientes).
- [x] Views/procedures versionadas via `migrationBuilder.Sql` e validadas em banco real.
- [x] Tags padronizadas nos recursos Azure (Application/CostCenter no mínimo).
- [x] Export FOCUS diário ativo em todas as subscriptions.
- [x] Ingestão rodando agendada, com log e reprocessamento validado.
- [x] Reconciliação: soma do `BilledCost` bate com o portal (Actual cost).
- [x] Documentação (README) + `.env.example` versionados.

---

## 🧱 Decisões técnicas fixadas

| Tema | Decisão | Motivo |
|------|---------|--------|
| Formato do export | CSV para começar, Parquet se crescer | Simplicidade → escala |
| Hosting ingestão | Azure Function (Timer) ou servidor SQL | Cloud-native vs praticidade |
| Auth backend | Windows Auth / Entra ID | Padrão corporativo SWM |
| Versionamento schema | **EF migrations (existentes) + script SQL (novos)** | Controle + bootstrap rápido |
| Gráficos / BI | **Nativos no dashboard Angular (sem Power BI/Grafana)** | Zero dependência externa |
| Multi-subscription | 1 export FOCUS por subscription | FOCUS não suporta mgmt group |
| Consolidação por VM | Via tag (Application) | Recursos têm ResourceId distinto |

---

## ⚠️ Riscos e mitigação

- **Drift entre migrations e script exportado** → ambientes divergentes.
  *Mitigar*: script SQL sempre gerado das migrations, nunca editado à mão.
- **Tags ausentes/inconsistentes** → dashboards de consolidação quebram.
  *Mitigar*: Azure Policy para exigir tags; auditoria via Resource Graph.
- **Diferença de fuso (UTC)** no export → confusão de datas.
  *Mitigar*: padronizar tudo em UTC no banco; converter só na UI.
- **Decimais/locale** (o problema do Excel que você viu) → valores errados.
  *Mitigar*: staging como texto + `TRY_CONVERT` no merge (já previsto).
- **Crescimento de volume** → carga lenta.
  *Mitigar*: Parquet + particionamento + índices já definidos.
- **Dependência externa acidental** (CDN/fonte/lib de gráfico) → viola política.
  *Mitigar*: build offline, auditar bundle do Angular, libs de chart locais.

---

## 📁 Artefatos já produzidos (fundação)

- `Data/AzureFinOps.Data-Modulo0/schema.sql` — schema completo exportado via
  `dotnet ef migrations script --idempotent` (Módulo 0, novos ambientes).
- `Data/AzureFinOps.Collect-Modulo1/collect_azure_costs.py` — ingestão CSV/Parquet (Módulo 1).
- `requirements.txt` — dependências Python.
- `.env.example` — variáveis de ambiente.
- `Docs/TestPlan_phase1.md` — plano de testes da Fase 1 (Módulo 0 + Módulo 1),
  incluindo o procedimento completo do primeiro export real via Blob Storage.

---

## 🔜 Próximos passos imediatos

1. Iniciar implementação do **Módulo 5 (Dashboard Advisor)**.
2. Definir dataset complementar para recomendações (Advisor/Resource Graph) e contratos de API associados.
3. Evoluir comparativos do **Módulo 6** (mês a mês e período customizado).
4. Planejar governança de reservas do **Módulo 7** com cobertura e economia efetiva.
5. Priorizar melhorias incrementais de UX/performance nos Módulos 3 e 4 conforme uso real.
