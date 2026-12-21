# Modulo 1 - Testes de Coleta via Linha de Comando

Este guia cobre cenarios de teste do coletor usando PowerShell.

## 1. Preparacao de teste

```powershell
cd E:\AzureFinOps.Collect-Modulo1
py -3.10 -m venv .venv
.venv\Scripts\python.exe -m pip install --upgrade pip
.venv\Scripts\python.exe -m pip install -r requirements.txt
```

Opcional (somente para uso manual de `python`/`pip` sem caminho completo):

```powershell
.venv\Scripts\Activate.ps1
```

Observacao: o `run_collect.ps1` ja usa `.venv\Scripts\python.exe` diretamente,
entao nao precisa ativar a virtualenv para executar o coletor.

Criar `.env` com os dados do ambiente de teste.

## 2. Teste 1 - Execucao baseline

Objetivo: validar ciclo completo sem erro.

```powershell
cd E:\AzureFinOps.Collect-Modulo1
.\run_collect.ps1
```

Criterio de aprovacao:
1. ExitCode 0.
2. `Resumo da execucao` presente.
3. `error=0` no resumo.

## 3. Teste 2 - Idempotencia (reprocessamento)

Objetivo: confirmar que blobs ja ingeridos sao pulados.

1. Executar duas vezes seguidas:

```powershell
.\run_collect.ps1
.\run_collect.ps1
```

Criterio de aprovacao:
1. Segunda execucao com aumento de `skipped`.
2. Sem erro de chave duplicada.

## 4. Teste 3 - Filtro por prefixo de export

Objetivo: processar apenas uma subscription.

1. Ajustar no `.env`:

```env
AZURE_EXPORT_DIRECTORY=exports/devtest-focus-cost
```

2. Rodar:

```powershell
.\run_collect.ps1
```

Criterio de aprovacao:
1. Manifest apenas do prefixo selecionado.
2. Sem impacto em outros prefixos.

## 5. Teste 4 - Falha de autenticacao Azure

Objetivo: validar mensagem de erro util.

Producao (Key Vault):
1. Temporariamente acrescentar `AZURE_CLIENT_SECRET=x` no `.env` do servidor.
2. Executar `Start-ScheduledTask -TaskName 'AzureFinOps-Collect'`.
3. Remover a linha.

Criterio de aprovacao:
1. `LastTaskResult` = 4, antes de qualquer acesso ao Azure ou ao SQL.
2. Log com `Configuracao de producao invalida: Identidade do app fora do Key Vault: remova AZURE_CLIENT_SECRET ...`.

Desenvolvimento (`az login`): executar com `az logout` feito.
Criterio: ExitCode diferente de 0 e erro de credencial claro no log.

## 6. Teste 5 - Falha de conexao SQL

Objetivo: validar tratamento de erro de banco.

1. Alterar temporariamente `SQL_CONNECTION_STRING` para servidor invalido.
2. Executar `run_collect.ps1`.
3. Restaurar connection string correta.

Criterio de aprovacao:
1. ExitCode diferente de 0.
2. Erro de conexao identificado no log.

## 7. Teste 6 - Log limpo x log detalhado

Objetivo: validar legibilidade operacional e modo diagnostico.

1. Execucao normal:

```powershell
Remove-Item Env:AZURE_SDK_VERBOSE -ErrorAction SilentlyContinue
.\run_collect.ps1
```

2. Execucao detalhada:

```powershell
$env:AZURE_SDK_VERBOSE = "1"
.\run_collect.ps1
```

Criterio de aprovacao:
1. Modo normal sem ruido excessivo de HTTP SDK.
2. Modo verbose com detalhes tecnicos para troubleshooting.

## 8. Consultas SQL de validacao rapida

Substitua `<DB>` pelo banco alvo.

```sql
-- Ultimos 20 eventos da ingestao
SELECT TOP (20)
    IngestionId,
    BlobPath,
    Status,
    RowsLoaded,
    StartedAtUtc,
    FinishedAtUtc,
    ErrorMessage
FROM cost.IngestionLog
ORDER BY IngestionId DESC;
```

```sql
-- Resumo por status (ultimas 24h)
SELECT
    Status,
    COUNT(*) AS Total,
    SUM(ISNULL(RowsLoaded, 0)) AS RowsTotal
FROM cost.IngestionLog
WHERE StartedAtUtc >= DATEADD(HOUR, -24, SYSUTCDATETIME())
GROUP BY Status;
```

```sql
-- Verificar carga recente na fato
SELECT TOP (20)
    CostFactId,
    SourceBlobPath,
    ChargePeriodStart,
    BilledCost,
    LoadedAtUtc
FROM cost.CostFact
ORDER BY CostFactId DESC;
```

```sql
-- Validar regra de overwrite (evitar soma de snapshots antigos do mesmo mes)
SELECT
    SourceBlobPath,
    COUNT(*) AS RowsCount,
    SUM(BilledCost) AS TotalBilledCost
FROM cost.CostFact
WHERE BillingPeriod = '202608'
GROUP BY SourceBlobPath
ORDER BY SourceBlobPath;
```

Criterio de aprovacao (overwrite):
1. Um blob ativo por subscription no mes (exceto export particionado).
2. Nao manter blob antigo + blob novo do mesmo mes para a mesma subscription.

## 9. Matriz curta de aprovacao

1. Baseline: sucesso.
2. Idempotencia: sucesso.
3. Prefixo unico: sucesso.
4. Falha Azure: erro claro.
5. Falha SQL: erro claro.
6. Logs: normal e verbose validados.
7. Overwrite MonthToDate: validado sem dupla contagem.
