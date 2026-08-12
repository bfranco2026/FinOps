# 🌐 AzureFinOps — Planejamento Modular do Projeto

> Documento validado e reorganizado em módulos, para evolução incremental.
> Base: Export FOCUS → Blob Storage → Ingestão → SQL Server → API .NET 8 → Angular.
> Autor: Bruno Franco — IT Specialist (SWM Brasil)
> Status: fundação em construção (banco + export/import nascendo).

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

### Módulo 0 — Fundação de Dados (SQL Server) ✅ CÓDIGO CORRIGIDO / AGUARDANDO VALIDAÇÃO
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
    Módulo 6 (Reservas).
  - `schema.sql` regenerado a partir da migration corrigida (validado que
    contém as tabelas + os 5 objetos).
- **Pendente de validação**: aplicar a migration/`schema.sql` corrigida num
  banco de teste real e confirmar os objetos criados — ver
  [TestPlan_phase1.md](TestPlan_phase1.md), Etapa A.

### Módulo 1 — Coleta / Ingestão (Export → Blob → SQL) ✅ CÓDIGO CORRIGIDO / AGUARDANDO VALIDAÇÃO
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
- **Pendente de validação**: primeiro export real ponta a ponta (Blob Storage
  → staging → `CostFact`), idempotência, reconciliação e views — ver
  [TestPlan_phase1.md](TestPlan_phase1.md), Etapas B a F.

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

### Módulo 3 — Dashboard Principal (Angular) ✅ IMPLEMENTADO (V1)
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

---

## 🆕 Atualizações recentes (2026-08)

- Forecast Azure por subscription estabilizado com estratégia preferencial por escopo direto de subscription no backend.
- Endpoint anual de forecast restante do ano disponibilizado para KPI anual (`Forecast year end`).
- Publicação IIS validada para backend + frontend no mesmo artefato de site.
- Plano detalhado de backfill histórico mensal criado em `Docs/Plano_Backfill_Historico_Mensal.md` para preencher 2025 e meses faltantes de 2026 sem interferir no pipeline automático futuro.

### Módulo 4 — Dashboard Advisor
- Recomendações de economia (Advisor, RIs, Savings Plans, AHB).
- Requer coleta auxiliar (Azure Advisor / Resource Graph) — novo dataset.

### Módulo 5 — Dashboards Comparativos
- Mês a mês, período customizado, comparação entre subscriptions/centros de custo.

### Módulo 6 — Dashboard Reservas Azure
- Reservas e Savings Plans contratados, cobertura e taxa de economia efetiva.
- Usa `CommitmentDiscountId` do FOCUS (`BilledCost` vs `EffectiveCost`).

### Módulo 7 — Consulta Avançada
- Filtros dinâmicos (tag, região, serviço, período), export para Excel/CSV.

### Módulo 8 — Reports & E-mail
- Relatórios agendados (PDF) e envio por e-mail (chargeback mensal por centro de custo).

### Módulo 9 — Administração & Perfil
- Perfil de usuário, idiomas (i18n), gestão de acesso, parâmetros do sistema.

### Módulo 10 — App Simplificado Mobile
- Visão executiva reduzida (gasto, forecast, alertas) responsiva/PWA.

---

## 🧭 Roadmap sugerido (ordem de execução)

```text
Fase 1 (Fundação)   : Módulo 0  + Módulo 1        → dado confiável no banco
Fase 2 (Exposição)  : Módulo 2                     → API estável
Fase 3 (Valor)      : Módulo 3                     → primeiro dashboard
Fase 4 (Expansão)   : Módulos 4, 5, 6             → análises ricas
Fase 5 (Operação)   : Módulos 7, 8, 9             → consulta, reports, admin
Fase 6 (Mobilidade) : Módulo 10                   → app simplificado
```

**Regra de ouro:** não avançar de fase sem o "Definition of Done" da anterior.

---

## ✔️ Definition of Done por fundação (Fase 1)

- [ ] Modelo EF Core criado + primeira migration aplicada.
- [ ] Script SQL exportado a partir das migrations (para novos ambientes).
- [x] Views/procedures versionadas via `migrationBuilder.Sql` (implementado;
      falta apenas validar a aplicação em banco real — ver `TestPlan_phase1.md`).
- [ ] Tags padronizadas nos recursos Azure (Application/CostCenter no mínimo).
- [ ] Export FOCUS diário ativo em todas as subscriptions.
- [ ] Ingestão rodando agendada, com log e reprocessamento validado.
- [ ] Reconciliação: soma do `BilledCost` bate com o portal (Actual cost).
- [ ] Documentação (README) + `.env.example` versionados.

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

1. Expandir endpoints do Módulo 2 (por Resource Group, por serviço e forecast).
2. Adicionar paginação e cache de leitura (in-memory/distributed) nos endpoints de maior volume.
3. Integrar autorização fina por perfil/claim para endpoints administrativos.
4. Iniciar o **Módulo 3 (Dashboard Angular)** consumindo os endpoints já entregues.
5. Publicar API e frontend em IIS de homologação com checklist operacional completo.
