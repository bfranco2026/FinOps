# Modulo 1 - Coleta em Producao

Este guia cobre somente a operacao de coleta (Blob -> SQL) em ambiente de producao.

## 1. Pre-requisitos do servidor

1. Windows Server com acesso de rede ao SQL Server e ao Azure Blob Storage.
2. Python 3.10 instalado.
3. ODBC Driver 18 for SQL Server instalado.
4. Codigo do modulo em um caminho fixo (exemplo: `E:\AzureFinOps.Collect-Modulo1`).
5. Identidade com permissoes:
   - Storage Blob Data Reader (ou Contributor) no container de export.
   - Permissao de escrita no banco (tabelas `cost.Focus_Staging`, `cost.IngestionLog` e execucao da procedure de merge).
   - `Reader` nas subscriptions alvo.
   - Permissao de leitura do Azure Resource Graph para consultar o inventario.

## 2. Preparar ambiente Python (uma vez por servidor)

No diretorio do modulo 1:

```powershell
cd E:\AzureFinOps.Collect-Modulo1
py -3.10 -m venv .venv
.venv\Scripts\python.exe -m pip install --upgrade pip
.venv\Scripts\python.exe -m pip install -r requirements.txt
```

## 3. Configurar variaveis de ambiente

1. Criar o arquivo `.env` a partir de `env.example`.
2. Preencher obrigatoriamente:

```env
AZURE_STORAGE_ACCOUNT_URL=https://<storage>.blob.core.windows.net
AZURE_EXPORT_CONTAINER=costanalysis
AZURE_EXPORT_DIRECTORY=exports
AZURE_RESOURCE_GRAPH_SCOPE=/subscriptions
AZURE_RESOURCE_GRAPH_SUBSCRIPTIONS=<subscription-id-1>,<subscription-id-2>
RESOURCE_GRAPH_BATCH_SIZE=1000
AZURE_TENANT_ID=<tenant-id>
AZURE_CLIENT_ID=<client-id>
AZURE_CLIENT_SECRET=<client-secret>
SQL_CONNECTION_STRING=Driver={ODBC Driver 18 for SQL Server};Server=<server>;Database=<db>;Uid=<user>;Pwd=<password>;Encrypt=yes;TrustServerCertificate=no;
```

Observacoes:
- Nao versionar `.env` no Git.
- Para identidade gerenciada, manter variaveis de SPN fora e validar `DefaultAzureCredential` no host.
- `AZURE_RESOURCE_GRAPH_SUBSCRIPTIONS` e recomendado para evitar varrer subscriptions fora do escopo do projeto.

Permissoes exatas para o App Service Principal:

1. Em cada subscription alvo:
   - `Reader`.
2. No SQL Server / banco:
   - permissao de `INSERT/UPDATE/SELECT` em `cost.AzureInventory`.
   - permissao existente para `cost.Focus_Staging`, `cost.IngestionLog` e execucao de `cost.usp_MergeStagingToFact`.
3. No Storage Account de export:
   - `Storage Blob Data Reader` (ou `Storage Blob Data Contributor`, se necessario pelo processo operacional).

## 4. Teste de fumaca antes do agendamento

```powershell
cd E:\AzureFinOps.Collect-Modulo1
.\run_collect.ps1
```

Esperado:
1. Resumo da execucao com `error=0`.
2. Arquivo de log criado em `logs\collect-yyyymmdd-hhmmss.log`.

## 5. Agendamento no Task Scheduler

Criar tarefa com:

1. Program/script:
   - `powershell.exe`
2. Arguments:
   - `-NoProfile -ExecutionPolicy Bypass -File "E:\AzureFinOps.Collect-Modulo1\run_collect.ps1"`
3. Start in:
   - `E:\AzureFinOps.Collect-Modulo1`
4. Security options:
   - Run whether user is logged on or not
   - Run with highest privileges (se requerido pela politica)
5. Settings:
   - Stop if runs longer than 2 hours
   - Retry on failure (exemplo: 15 min, 3 tentativas)

## 6. Operacao diaria

1. Verificar ultimo log em `logs\`.
2. Confirmar linha final de resumo:
   - `Coleta finalizada com sucesso (sem erros).`
3. Em caso de falha, localizar bloco:
   - `Erros por blob (N)`

### 6.2 Inventario Azure via Resource Graph

Na mesma execucao, o coletor sincroniza a tabela `cost.AzureInventory`.

Se a coleta do inventario falhar, o erro e registrado, mas a carga FOCUS ja
realizada continua valida. Isso preserva a disponibilidade do dashboard de
custos enquanto a fonte de inventario e reprocessada.

### 6.1 Regra de overwrite (MonthToDate)

Para exports FOCUS com `OverwritePreviousReport`, o banco mantem apenas o
snapshot corrente por `SubscriptionId + BillingPeriod`.

Isso evita dupla contagem quando o mesmo mes e publicado novamente em run mais
novo.

## 7. Modo diagnostico (somente troubleshooting)

Para detalhar HTTP do SDK Azure:

```powershell
$env:AZURE_SDK_VERBOSE = "1"
.\run_collect.ps1
```

Depois, remover para voltar ao modo limpo:

```powershell
Remove-Item Env:AZURE_SDK_VERBOSE
```

## 8. Checklist de go-live da coleta

1. `.venv` criada e dependencias instaladas.
2. `.env` preenchido e validado.
3. `run_collect.ps1` executando manualmente com sucesso.
4. Task Scheduler criado e testado por execucao manual da task.
5. Log e SQL validados no dia seguinte ao primeiro agendamento.

## 9. Runbook de reprocessamento controlado

Use quando for necessario refazer o run mais recente (correcao de regra,
falha parcial, ajuste operacional).

1. Marcar blobs alvo como reprocessaveis em `cost.IngestionLog`:

```sql
UPDATE cost.IngestionLog
SET Status = 'ERROR',
    ErrorMessage = 'Manual reprocess',
    FinishedAtUtc = SYSUTCDATETIME()
WHERE BlobPath IN (<lista de blobs alvo>);
```

2. Executar coleta:

```powershell
.\run_collect.ps1
```

3. Validar que o resumo terminou com `error=0`.
4. Validar no SQL que nao houve dupla contagem no `BillingPeriod` processado.
