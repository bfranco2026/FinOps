# Plano Detalhado — Backfill Histórico Mensal

> Objetivo: permitir que o dashboard mostre corretamente todo o ano de 2025 e os meses faltantes de 2026 usando valores mensais por subscription vindos de planilha, sem interferir no pipeline automático dos próximos meses e anos.

---

## 1. Contexto do problema

Hoje o projeto já possui um fluxo automatizado de ingestão baseado em export FOCUS da Azure:

- Export FOCUS por subscription
- Blob Storage
- Ingestão em staging
- Merge para a base analítica
- API .NET 8
- Dashboard Angular

Esse fluxo foi desenhado para trabalhar com dados detalhados, principalmente em granularidade diária e com dimensões de recurso, serviço, subscription e período.

O problema atual é que:

1. Os exports reais começaram a ser gerados apenas neste mês.
2. Não existem exports históricos completos para os meses anteriores.
3. Existe uma planilha Excel com totais mensais por subscription para:
   - todo o ano de 2025
   - meses faltantes de 2026

Logo, existe uma lacuna histórica que precisa ser preenchida para que os gráficos anuais, os comparativos e os KPIs fiquem coerentes.

---

## 2. Objetivo funcional

Permitir que os gráficos e KPIs exibam:

- os meses históricos de 2025
- os meses faltantes de 2026
- os meses futuros carregados automaticamente pelo fluxo atual

sem que o lançamento manual:

- quebre o processo de importação automática
- gere duplicidade quando o export real daquele mês passar a existir
- contamine os dados detalhados por recurso, VM, serviço ou custo diário

---

## 3. Princípio central da solução

A solução recomendada é manter os dados históricos manuais separados do fluxo FOCUS detalhado.

Em vez de inserir a planilha diretamente na mesma estrutura usada pelos exports reais, a melhor abordagem é:

1. criar um armazenamento separado para backfill mensal manual
2. construir uma camada de agregação mensal combinada
3. dar prioridade sempre ao dado real importado automaticamente quando ele existir

Isso preserva a integridade do pipeline atual e evita que a planilha interfira nos meses futuros.

---

## 4. O que não fazer

### 4.1 Não inserir a planilha diretamente em CostFact

Não é recomendado inserir os totais mensais da planilha diretamente na tabela analítica principal, porque:

- a base atual foi desenhada para fatos detalhados
- parte das consultas assume granularidade diária
- os widgets detalhados dependem de informação que a planilha não possui
- isso criaria mistura entre dado mensal resumido e dado operacional detalhado

### 4.2 Não usar o mesmo pipeline de staging FOCUS para a planilha

Também não é recomendado transformar a planilha em pseudo-export FOCUS para passar pelo mesmo merge, porque:

- a semântica é diferente
- o Excel contém total mensal por subscription, não detalhe por recurso
- isso aumentaria o risco de conflitos e manutenção difícil no futuro

---

## 5. Estratégia recomendada

### 5.1 Criar uma tabela dedicada para backfill histórico mensal

Essa tabela deve armazenar apenas dados mensais consolidados por subscription.

Escopo sugerido por linha:

- ano
- mês
- billing period
- subscription name
- subscription id opcional
- actual billed cost
- effective cost opcional
- origem do arquivo
- data de importação
- usuário ou processo responsável pela carga
- indicador de ativo

### 5.2 Criar uma regra de precedência entre dado manual e dado real

Regra obrigatória:

- se existir dado real vindo do export automático para um mesmo mês e subscription, esse dado real vence
- o dado manual só entra quando o dado automático estiver ausente

Essa regra é o ponto mais importante para garantir que o input manual não interfira no carregamento dos próximos meses ou anos.

### 5.3 Consumir o backfill apenas na camada de agregação mensal

O uso do backfill deve ocorrer somente nas consultas que alimentam:

- gráfico anual por subscription
- visão mensal por subscription
- KPI de actual cost
- KPI de saving versus mês anterior
- KPI de saving versus ano anterior

As consultas detalhadas devem continuar usando apenas os dados reais importados.

---

## 6. Arquitetura lógica proposta

### Camada 1 — Dados reais automáticos

Origem:

- export FOCUS
- blob storage
- staging
- merge
- tabela analítica atual

Responsabilidade:

- armazenar o dado real detalhado
- alimentar análises diárias e por recurso
- continuar sendo a fonte oficial quando houver export disponível

### Camada 2 — Dados históricos manuais

Origem:

- planilha Excel convertida para um formato de carga controlado

Responsabilidade:

- preencher meses históricos ausentes
- armazenar somente total mensal por subscription

### Camada 3 — Agregação mensal combinada

Responsabilidade:

- unir dados reais e dados manuais
- aplicar regra de precedência
- entregar uma visão mensal consistente ao dashboard

Essa camada pode ser implementada como:

- view SQL
- query dedicada no backend
- procedure ou função SQL

A escolha deve priorizar clareza de manutenção e previsibilidade do comportamento.

---

## 7. Impacto esperado por tipo de tela ou widget

### 7.1 Gráfico anual por subscription

Pode consumir normalmente a agregação mensal combinada.

Resultado esperado:

- 2025 aparece completo
- meses faltantes de 2026 aparecem preenchidos
- meses novos continuam entrando automaticamente

### 7.2 KPI anual

Pode usar a mesma agregação mensal combinada para calcular:

- total atual do ano
- saving versus ano anterior

O forecast anual continua vindo da lógica própria de forecast e não deve ser fabricado a partir da planilha.

### 7.3 KPI mensal

Pode usar a agregação mensal combinada para:

- actual cost do mês
- saving versus mês anterior

Se o mês for histórico fechado, o valor deve ser tratado como real fechado.

### 7.4 Widgets detalhados por recurso, VM e ranking operacional

Esses widgets não devem ser inventados a partir da planilha.

Se o mês estiver disponível apenas como backfill mensal, o comportamento recomendado é:

- exibir vazio
- ou exibir mensagem de indisponibilidade de detalhe histórico

Isso é melhor do que distribuir artificialmente um total mensal em detalhes inexistentes.

---

## 8. Modelo de precedência

Para cada combinação de:

- BillingPeriod
- Subscription

o sistema deve verificar:

1. existe dado real consolidado oriundo de export automático?
2. se sim, usar esse dado
3. se não, procurar backfill manual
4. se não existir nenhum dos dois, manter ausência de dado

Exemplo:

- Janeiro de 2025: usa planilha, porque não existe export real
- Agosto de 2026: se existir export real, ele substitui o manual
- Setembro de 2026 em diante: continuam entrando só pelo fluxo automático

---

## 9. Processo sugerido de carga da planilha

### Etapa 1 — Normalização do Excel

Transformar a planilha para um formato simples e validável, preferencialmente CSV.

Campos mínimos esperados:

- Year
- Month
- BillingPeriod
- SubscriptionName
- SubscriptionId opcional
- ActualBilledCost
- EffectiveCost opcional

### Etapa 2 — Validações antes da carga

Validações recomendadas:

- mês válido
- billing period consistente com ano e mês
- custo numérico válido
- ausência de duplicidade por mês e subscription
- padronização do nome das subscriptions

### Etapa 3 — Importação controlada

Inserir os dados na tabela de backfill com auditoria.

Cada carga deve registrar:

- nome do arquivo de origem
- data da carga
- operador ou processo
- quantidade de linhas processadas

### Etapa 4 — Reconciliação

Conferir um conjunto amostral no dashboard e no banco para validar que os totais mensais batem com a planilha.

---

## 10. Proposta de implementação por fases

### Fase 0 — Fechamento de escopo

Definir oficialmente que o backfill manual cobre apenas:

- ano completo de 2025
- meses faltantes de 2026
- granularidade mensal por subscription

### Fase 1 — Estrutura de persistência

Criar a tabela de backfill histórico mensal com chave única e auditoria.

### Fase 2 — Regra de precedência

Implementar a lógica para que o dado real sempre prevaleça sobre o manual no mesmo mês e subscription.

### Fase 3 — Rotina de importação

Criar o processo de carga a partir do CSV derivado do Excel.

### Fase 4 — Agregação mensal combinada

Construir a camada que unifica:

- o agregado mensal do dado real
- o backfill manual para os meses ausentes

### Fase 5 — Ajustes no backend

Fazer o backend do dashboard consumir a nova agregação mensal combinada.

### Fase 6 — Ajustes no frontend

Garantir que o dashboard trate corretamente meses históricos sem detalhe operacional.

### Fase 7 — Carga inicial e validação

Importar 2025 e meses faltantes de 2026 e validar os resultados.

### Fase 8 — Handoff para o fluxo automático

Confirmar que, quando os exports reais começarem a existir para um mês historicamente preenchido manualmente, o sistema passa a usar o dado real automaticamente.

---

## 11. Arquivos e pontos do projeto que deverão ser revisitados

### Backend

- c:\gitrepo\AzureFinOps\Backend\AzureFinOps.Infrastructure\Costs\CostQueryService.cs
- c:\gitrepo\AzureFinOps\Backend\AzureFinOps.Api\Controllers\CostsController.cs
- c:\gitrepo\AzureFinOps\Backend\AzureFinOps.Application\Costs\Abstractions\ICostQueryService.cs

### Banco de dados

- c:\gitrepo\AzureFinOps\Data\AzureFinOps.Data-Modulo0\Entities\CostFact.cs
- c:\gitrepo\AzureFinOps\Data\AzureFinOps.Data-Modulo0\Sql\Views\vw_DailyBySubscription.sql
- c:\gitrepo\AzureFinOps\Data\AzureFinOps.Data-Modulo0\Sql\Programmability\usp_MergeStagingToFact.sql

### Coleta e ingestão

- c:\gitrepo\AzureFinOps\Data\AzureFinOps.Collect-Modulo1\collect_azure_costs.py

### Frontend

- c:\gitrepo\AzureFinOps\Frontend\src\app\features\dashboard\main-dashboard.component.ts
- c:\gitrepo\AzureFinOps\Frontend\src\app\core\services\cost-api.service.ts

---

## 12. Critérios de aceite

O plano será considerado bem implementado quando:

1. o dashboard mostrar corretamente todo 2025 e os meses faltantes de 2026
2. os valores exibidos baterem com a planilha manual
3. os imports automáticos continuarem funcionando sem alteração operacional indesejada
4. o dado real sobrescrever logicamente o manual sempre que existir no mesmo mês e subscription
5. os widgets detalhados não exibirem informação inventada para meses carregados só pela planilha
6. comparativos mensais e anuais continuarem coerentes

---

## 13. Riscos e cuidados

### Risco 1 — nomes de subscription divergentes

Se a planilha usar nomes diferentes dos nomes presentes nos exports reais, pode haver falha de casamento.

Mitigação:

- preferir SubscriptionId quando disponível
- manter normalização e possível tabela de aliases

### Risco 2 — duplicidade entre manual e automático

Se a precedência não for implementada corretamente, o mesmo mês pode somar duas vezes.

Mitigação:

- regra explícita de prioridade do dado real
- validação por mês e subscription

### Risco 3 — detalhamento artificial

Se tentar reaproveitar a planilha para widgets detalhados, o dashboard passará uma falsa impressão de precisão.

Mitigação:

- limitar o uso da planilha apenas à camada mensal agregada

### Risco 4 — manutenção futura difícil

Se a solução manual for acoplada ao pipeline principal, qualquer ajuste futuro no import pode ficar mais arriscado.

Mitigação:

- manter o backfill em estrutura separada
- manter contrato simples e auditável

---

## 14. Recomendação final

Se a intenção é apenas corrigir a visão histórica do dashboard sem comprometer o processo de ingestão que já está nascendo, a melhor solução é:

- tabela separada para histórico mensal manual
- agregação mensal combinada
- precedência do dado real sobre o manual
- uso exclusivo dessa combinação nos gráficos e KPIs mensais e anuais

Essa abordagem é segura, escalável e preserva o caminho de evolução do projeto.

---

## 15. Próximos passos possíveis quando retomarmos

Quando esse tema voltar para implementação, a sequência recomendada é:

1. desenhar a estrutura exata da tabela de backfill
2. definir o layout final do CSV de carga
3. implementar a regra de precedência no backend
4. criar a agregação mensal combinada
5. adaptar o dashboard para usar essa fonte
6. carregar a planilha histórica e validar contra os totais esperados
