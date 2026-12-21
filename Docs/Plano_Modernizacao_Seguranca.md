# Plano: modernizar a segurança do FinOps no padrão do BackupOps

## Contexto

O FinOps tem os segredos em texto puro, em arquivos no servidor:

| Componente | Onde estão os segredos hoje | O que há lá |
|---|---|---|
| Coletor (Python, Task Scheduler) | `.env` ao lado de [collect_azure_costs.py](../Data/AzureFinOps.Collect-Modulo1/collect_azure_costs.py), carregado por `load_dotenv` | `AZURE_TENANT_ID`, `AZURE_CLIENT_ID`, `AZURE_CLIENT_SECRET` e `SQL_CONNECTION_STRING`, que em produção usa `Uid/Pwd` ([PRODUCAO_COLETA.md](../Data/AzureFinOps.Collect-Modulo1/PRODUCAO_COLETA.md) §3) |
| API (.NET 8, IIS) | [web.config](../Backend/AzureFinOps.Api/web.config) e `appsettings.json` | `AZURE_CLIENT_SECRET`, usado por `new DefaultAzureCredential()` no forecast ([CostQueryService.cs:81](../Backend/AzureFinOps.Infrastructure/Costs/CostQueryService.cs#L81) e [:291](../Backend/AzureFinOps.Infrastructure/Costs/CostQueryService.cs#L291)), e `ConnectionStrings:AzureFinOps` |

O BackupOps já resolveu o mesmo problema ([BackupOps/deploy/DEPLOY.md](../../BackupOps/deploy/DEPLOY.md) §1, §2.2 e §8):

- **gMSA** (`_svc_backupops$`): roda o app pool e o worker. A senha é gerada e trocada pelo AD.
- **SQL com Integrated Security**: login Windows da gMSA, sem senha na connection string.
- **Key Vault `swm-kv-infra01`** (RBAC, private endpoint): guarda TenantId, ClientId e ClientSecret do app registration. O servidor só conhece a URL do vault.
- **Managed identity do Azure Arc** do `pir-app-iis01`: autentica no vault. A gMSA entra no grupo local *Hybrid agent extension applications* para conseguir pedir o token.

Além disso, o site do FinOps hoje responde **só em HTTP**: as credenciais Windows (Negotiate) e os dados de custo trafegam sem criptografia. O BackupOps já roda em HTTPS (certificado autoassinado, [DEPLOY.md §6.4](../../BackupOps/deploy/DEPLOY.md)).

**Resultado esperado:**
- Nenhum segredo em disco no servidor do FinOps: `.env`, `web.config` e `appsettings*.json` ficam só com valores não secretos.
- A **identidade inteira do app registration** (Tenant ID, Client ID e Client Secret) fica no Key Vault, com auditoria e rotação documentada. Trocar de app registration ou de tenant passa a ser só atualizar o vault e reiniciar, sem novo deploy.
- Acesso ao SQL pela gMSA, com privilégio mínimo.
- Site acessível só por HTTPS.

**Ambiente e decisões tomadas:**

| Item | Valor |
|---|---|
| Servidor (API, frontend e task do coletor) | `pir-app-iis01` (Azure Arc com managed identity; private endpoint e DNS do vault já funcionam) |
| URL do site | `https://finops.swmintl.com` |
| SQL Server / banco | `pir-sql-db01.swmintl.com` / `FinOps` |
| Identidade | Nova gMSA `SWMINTL\_svc_finops$`, separada da do BackupOps |
| Key Vault | O mesmo `swm-kv-infra01`, com os segredos prefixados `FinOps--` |
| Coletor | Continua em Python no Task Scheduler, agora rodando como gMSA. Reescrever como .NET Worker fica como fase futura opcional (Fase 8) |
| Certificado | Autoassinado, como no BackupOps, com recomendação de migrar para a CA interna (Fase 6) |

---

## Arquitetura alvo

```
pir-app-iis01 (Azure Arc, managed identity)
 ├─ IIS site https://finops.swmintl.com (443, SNI) ── app pool "FinOps" roda como SWMINTL\_svc_finops$
 │    API .NET 8 ──(Arc MI)──► Key Vault swm-kv-infra01 ──► FinOps--Azure--{TenantId,ClientId,ClientSecret}
 │              ──(ClientSecretCredential)──► management.azure.com (forecast)
 │              ──(Integrated Security)──► SQL pir-sql-db01.swmintl.com / banco FinOps
 └─ Scheduled Task "AzureFinOps-Collect" ── roda como SWMINTL\_svc_finops$
      run_collect.ps1 → collect_azure_costs.py
              ──(Arc MI)──► Key Vault ──► mesmos 3 segredos
              ──(ClientSecretCredential)──► Blob Storage, Resource Graph, Reservations
              ──(ODBC Trusted_Connection)──► SQL
```

Os segredos ficam no vault, e não a managed identity diretamente nas subscriptions, para seguir exatamente o modelo do BackupOps. As roles do app registration atual (Reader, Storage Blob Data Reader, Reservations Reader, Cost Management Reader) continuam valendo sem nenhuma nova atribuição de RBAC nas subscriptions.

---

## Fase 1: Active Directory (gMSA)

Seguir [DEPLOY.md §1.1](../../BackupOps/deploy/DEPLOY.md) trocando os nomes:

1. Criar a OU ou o grupo do FinOps (sugestão: `OU=FinOps,OU=Applications,...`), o grupo de computadores `FinOps-Servers` (com o `pir-app-iis01`) e a gMSA:
   ```powershell
   New-ADServiceAccount -Name '_svc_finops' -DNSHostName '_svc_finops.swmintl.com' -Path $ou `
     -PrincipalsAllowedToRetrieveManagedPassword 'FinOps-Servers' `
     -ServicePrincipalNames 'HTTP/finops.swmintl.com' -KerberosEncryptionType AES128,AES256
   ```
2. Reiniciar o `pir-app-iis01`, depois rodar `Install-ADServiceAccount _svc_finops` e conferir que `Test-ADServiceAccount _svc_finops` retorna `True`.
3. Dar à gMSA, no servidor, os direitos **Log on as a batch job** (necessário para a Scheduled Task) e **Log on as a service**.
4. Opcional: grupos de acesso ao site (`FinOps-Readers`). Hoje a API só exige um usuário autenticado ([Program.cs:24-29](../Backend/AzureFinOps.Api/Program.cs#L24-L29)). A autorização por grupo do AD fica fora deste escopo.

## Fase 2: SQL Server (gMSA com privilégio mínimo)

Seguir o espírito do [DEPLOY.md §2.2](../../BackupOps/deploy/DEPLOY.md), mas com permissões mais restritas que `db_datawriter`, porque o FinOps tem um conjunto pequeno e conhecido de escritas:

```sql
USE master;  CREATE LOGIN [SWMINTL\_svc_finops$] FROM WINDOWS;
USE FinOps;      -- em pir-sql-db01.swmintl.com
CREATE USER [SWMINTL\_svc_finops$] FOR LOGIN [SWMINTL\_svc_finops$];
GRANT SELECT ON SCHEMA::cost TO [SWMINTL\_svc_finops$];                 -- API (views) + coletor
GRANT INSERT, UPDATE, DELETE ON cost.Focus_Staging      TO [SWMINTL\_svc_finops$];
GRANT INSERT, UPDATE         ON cost.IngestionLog       TO [SWMINTL\_svc_finops$];
GRANT INSERT, UPDATE         ON cost.AzureInventory     TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE         ON cost.AzureRetailPrice   TO [SWMINTL\_svc_finops$];  -- bulk_replace_retail_prices faz DELETE
GRANT INSERT, UPDATE         ON cost.AzureCommitment    TO [SWMINTL\_svc_finops$];
GRANT EXECUTE ON cost.usp_MergeStagingToFact            TO [SWMINTL\_svc_finops$];  -- CostFact é escrita via ownership chaining
-- Módulo Custo por VM (snapshots diários e resultado da alocação mensal)
GRANT INSERT, DELETE ON cost.VmInventorySnapshot TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmResourceRelation  TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmBackupItem        TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostPeriodSummary TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostPeriodVm      TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostAllocation    TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostUnallocated   TO [SWMINTL\_svc_finops$];
```

- O servidor SQL precisa resolver a gMSA no domínio (`Get-ADServiceAccount _svc_finops` funciona a partir dele).
- Antes do go-live, rodar uma coleta completa em homologação com esse usuário. Qualquer `permission denied` mostra um GRANT que falta.
- Depois do cutover, **desabilitar e remover o login SQL** usado hoje pelo coletor (`Uid=...;Pwd=...`).
- Migrations (`dotnet ef database update` e `schema.sql`) continuam sendo executadas por um DBA com a própria conta, nunca pela gMSA.

## Fase 3: Key Vault (mesmo `swm-kv-infra01`)

O vault, o private endpoint e a role **Key Vault Secrets User** da managed identity do Arc do `pir-app-iis01` já existem ([DEPLOY.md §8.1-8.2](../../BackupOps/deploy/DEPLOY.md)). Não é preciso mexer em rede nem em RBAC.

1. **Criar um client secret novo** no app registration do FinOps. O atual esteve em `.env` e `web.config` e deve ser tratado como exposto.
2. Gravar **os três** dados do app registration como segredos, igual ao BackupOps (`AzureBackupCollector--TenantId/ClientId/ClientSecret`). Nenhum deles fica no `.env`, no `web.config`, no `appsettings` ou em variável de ambiente:

   | Secret | Valor |
   |---|---|
   | `FinOps--Azure--TenantId` | Tenant ID |
   | `FinOps--Azure--ClientId` | Application (client) ID do app registration do FinOps |
   | `FinOps--Azure--ClientSecret` | **Value** do novo secret (não o *Secret ID*), com `--expires` igual à expiração no app registration |

   ```powershell
   $vault = 'swm-kv-infra01'
   az keyvault secret set --vault-name $vault --name 'FinOps--Azure--TenantId' --value '<tenant id>'
   az keyvault secret set --vault-name $vault --name 'FinOps--Azure--ClientId' --value '<client id>'
   # Cole o Value no prompt; ele não aparece na tela nem no histórico
   $secret = [System.Net.NetworkCredential]::new('', (Read-Host 'Client secret VALUE' -AsSecureString)).Password
   if (-not $secret) { throw 'Segredo vazio.' }
   az keyvault secret set --vault-name $vault --name 'FinOps--Azure--ClientSecret' --value $secret --expires '<AAAA-MM-DD>T00:00:00Z'
   Remove-Variable secret
   ```

   **Consequência:** a aplicação descobre em tempo de execução **qual** app registration e **qual** tenant usar. Para trocar de app registration (ou de tenant), basta atualizar os três segredos e reiniciar (reciclar o app pool; a task lê na próxima execução), sem publicar nada.

3. Auditoria: o diagnóstico `kv-audit` do §8.4 já cobre o vault inteiro. Criar um alerta de `SecretNearExpiry` também para `FinOps--Azure--ClientSecret`.

**Risco aceito (documentar):** os dois sistemas usam a mesma managed identity do Arc, então os processos dos dois conseguem, tecnicamente, ler os segredos um do outro. A separação vem de dois pontos: só as duas gMSAs ficam no grupo *Hybrid agent extension applications*, e cada aplicação carrega apenas o próprio prefixo (abaixo). Se isso não for aceitável, a alternativa é um vault dedicado ao FinOps.

## Fase 4: Coletor Python (continua como Scheduled Task)

### 4.1 Código: [collect_azure_costs.py](../Data/AzureFinOps.Collect-Modulo1/collect_azure_costs.py)

- Adicionar `azure-keyvault-secrets>=4.8` ao [requirements.txt](../Data/AzureFinOps.Collect-Modulo1/requirements.txt).
- Novas variáveis, nenhuma delas secreta: `FINOPS_KEYVAULT_URI` e `FINOPS_ENVIRONMENT` (`Production` ou `Development`).
- Criar um helper `build_azure_credential()`, chamado uma vez em `main()`:
  - Se houver `FINOPS_KEYVAULT_URI`: em `Production` usar `ManagedIdentityCredential()` (o azure-identity suporta Arc via `IDENTITY_ENDPOINT`), fora de produção usar `DefaultAzureCredential()` (az login do desenvolvedor). Esse é o mesmo critério de [BackupOps.Worker/Program.cs:50-52](../../BackupOps/src/Collectors/BackupOps.Worker/Program.cs#L50-L52). Depois, ler os três segredos `FinOps--Azure--*` com `SecretClient` e retornar `ClientSecretCredential(tenant, client, secret)`.
  - Sem `FINOPS_KEYVAULT_URI`: manter o comportamento atual (`DefaultAzureCredential`), só para desenvolvimento.
- Passar essa **única** credencial para `get_blob_service()` ([linha 222](../Data/AzureFinOps.Collect-Modulo1/collect_azure_costs.py#L222)) e `get_azure_management_token()` ([linha 229](../Data/AzureFinOps.Collect-Modulo1/collect_azure_costs.py#L229)), que hoje criam `DefaultAzureCredential()` a cada chamada. Isso é obrigatório: sem `AZURE_CLIENT_SECRET` no ambiente, o `DefaultAzureCredential` cairia na managed identity do Arc, que não tem as roles de leitura nas subscriptions.
- Guardas de produção (equivalentes à checagem `REPLACE_WITH` do BackupOps):
  - Em `Production`, abortar se `AZURE_TENANT_ID`, `AZURE_CLIENT_ID` ou `AZURE_CLIENT_SECRET` estiverem definidos no ambiente ou no `.env` ("identidade do app fora do Key Vault"). Isso também impede que o SDK use essas variáveis por conta própria.
  - Em `Production`, abortar se algum dos três segredos `FinOps--Azure--*` vier vazio do vault.
  - Em `Production`, abortar se `SQL_CONNECTION_STRING` contiver `PWD=` ou `Password=`, exigindo `Trusted_Connection=yes`.
- Nunca logar valores de segredo, só os nomes.

### 4.2 Configuração não secreta

- O `.env` continua existindo, mas só com valores não secretos: `AZURE_STORAGE_ACCOUNT_URL`, container, diretório, subscriptions, `FINOPS_KEYVAULT_URI`, `FINOPS_ENVIRONMENT=Production` e
  `SQL_CONNECTION_STRING=DRIVER={ODBC Driver 18 for SQL Server};SERVER=pir-sql-db01.swmintl.com;DATABASE=FinOps;Trusted_Connection=yes;Encrypt=yes;TrustServerCertificate=yes`
- Atualizar o [env.example](../Data/AzureFinOps.Collect-Modulo1/env.example): remover o bloco `AZURE_TENANT_ID/CLIENT_ID/CLIENT_SECRET` e o exemplo de SQL auth, e documentar `FINOPS_KEYVAULT_URI`.
- ACL da pasta (ex.: `E:\AzureFinOps.Collect-Modulo1`): `_svc_finops$` com RX na pasta e em `.venv`, e M em `logs\`. Remover o acesso de usuários comuns ao `.env`.

### 4.3 Novo script `install-collector-task.ps1`

Novo script, análogo a [install-worker-service.ps1](../../BackupOps/deploy/scripts/install-worker-service.ps1). Ele deve:

1. Exigir PowerShell elevado. Validar o formato de `-KeyVaultUri`, avisar se `IDENTITY_ENDPOINT` estiver vazio e rodar `Test-ADServiceAccount`.
2. Adicionar `SWMINTL\_svc_finops$` ao grupo local **Hybrid agent extension applications**.
3. Criar ou atualizar a task sem senha (gMSA):
   ```powershell
   $action    = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument '-NoProfile -ExecutionPolicy Bypass -File "E:\AzureFinOps.Collect-Modulo1\run_collect.ps1"' -WorkingDirectory 'E:\AzureFinOps.Collect-Modulo1'
   $principal = New-ScheduledTaskPrincipal -UserId 'SWMINTL\_svc_finops$' -LogonType Password -RunLevel Limited
   $settings  = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Hours 2) -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 15)
   Register-ScheduledTask -TaskName 'AzureFinOps-Collect' -Action $action -Principal $principal -Settings $settings -Trigger $trigger -Force
   ```
   `-RunLevel Limited` substitui o "Run with highest privileges" atual, que não é necessário.
4. Aplicar as ACLs da 4.2 e criar a fonte `AzureFinOpsCollector` no Event Log (opcional: `run_collect.ps1` escreve um evento de erro quando o exit code é diferente de 0, para SCOM e Zabbix).

### 4.4 [run_collect.ps1](../Data/AzureFinOps.Collect-Modulo1/run_collect.ps1)

- Sem mudança funcional obrigatória. Opcional: registrar um evento no Event Log em caso de falha e fazer a limpeza dos logs com mais de 30 dias.

## Fase 5: API .NET (IIS)

### 5.1 Código

- [AzureFinOps.Api.csproj](../Backend/AzureFinOps.Api/AzureFinOps.Api.csproj): adicionar `Azure.Extensions.AspNetCore.Configuration.Secrets` e `Azure.Identity`. A Infrastructure já usa `Azure.Identity`.
- [Program.cs](../Backend/AzureFinOps.Api/Program.cs): logo depois de `CreateBuilder`, adicionar o bloco do BackupOps ([Worker/Program.cs:33-61](../../BackupOps/src/Collectors/BackupOps.Worker/Program.cs#L33-L61)), com duas diferenças:
  - Usar `ManagedIdentityCredential` em produção e `DefaultAzureCredential` fora dela.
  - Usar um `KeyVaultSecretManager` próprio (`PrefixKeyVaultSecretManager("FinOps")`): `Load` aceita só os nomes que começam com `FinOps--`, e `GetKey` remove o prefixo e troca `--` por `:`. Assim `FinOps--Azure--ClientSecret` vira `Azure:ClientSecret`, e a API não carrega os segredos do BackupOps.
- Nova classe `AzureOptions { TenantId, ClientId, ClientSecret }`, ligada à seção `Azure` (preenchida só pelo vault), validada no startup (`ValidateOnStart`: os três obrigatórios em produção) e um `TokenCredential` singleton registrado em [ServiceCollectionExtensions.cs](../Backend/AzureFinOps.Infrastructure/DependencyInjection/ServiceCollectionExtensions.cs) (`ClientSecretCredential`, no padrão de [AzureTokenProvider.cs](../../BackupOps/src/Collectors/BackupOps.Collectors.Azure/AzureTokenProvider.cs)). Ele reaproveita o cache de token entre requisições.
- [CostQueryService.cs](../Backend/AzureFinOps.Infrastructure/Costs/CostQueryService.cs): injetar o `TokenCredential` e remover os dois `new DefaultAzureCredential()` (linhas 81 e 291).
- Connection string: manter `GetConnectionString("AzureFinOps")` e **remover o fallback** `AZUREFINOPS_CONNSTRING` em [ServiceCollectionExtensions.cs:19](../Backend/AzureFinOps.Infrastructure/DependencyInjection/ServiceCollectionExtensions.cs#L19). Em produção, falhar no startup se a connection string contiver `Password=` ou `REPLACE_WITH`.
- Ajustes alinhados ao BackupOps, de baixo custo e no mesmo PR: Swagger só em Development, `UseHsts()` fora de Development (ver a ressalva da Fase 6), `AddServerHeader = false`. O `UseHttpsRedirection()` já existe em [Program.cs:54](../Backend/AzureFinOps.Api/Program.cs#L54); hoje ele não faz nada porque o site não tem binding https.

### 5.2 Deploy

- Trocar o [web.config](../Backend/AzureFinOps.Api/web.config) versionado por um `deploy/iis/web.config.template` sem segredos, no modelo de [BackupOps web.config.template](../../BackupOps/deploy/iis/web.config.template):
  - `ASPNETCORE_ENVIRONMENT=Production`
  - `ConnectionStrings__AzureFinOps=Server=pir-sql-db01.swmintl.com;Database=FinOps;Integrated Security=SSPI;TrustServerCertificate=True;`
  - `KeyVault__Uri=https://swm-kv-infra01.vault.azure.net/`
  - `AzureCostManagement__Scope=...` (não secreto)
  - `requestFiltering removeServerHeader` e remoção de `X-Powered-By`
- O `appsettings.json` de produção não pode ter connection string nem credenciais. O [publish-iis-site.ps1](../Backend/scripts/publish-iis-site.ps1) exige o arquivo; isso continua válido, só o conteúdo muda.
- App pool `FinOps`: No Managed Code, identity `SpecificUser` = `SWMINTL\_svc_finops$` com senha vazia ([DEPLOY.md §6.1](../../BackupOps/deploy/DEPLOY.md)).
- A gMSA do app pool já está no grupo *Hybrid agent extension applications* (Fase 4.3). **A API do FinOps precisa disso; a do BackupOps não**, porque o forecast chama o Azure.
- Autenticação por PowerShell em `APPHOST` (Windows ligado, Anonymous desligado, `useKernelMode` e `useAppPoolCredentials`), como no §6.5. SPN `HTTP/finops.swmintl.com` só na gMSA (§6.6).
- Atualizações: `robocopy ... /XF web.config appsettings.Production.json`, para preservar a cópia do servidor.

## Fase 6: HTTPS no site `finops.swmintl.com`

Hoje o site só tem binding http. Seguir [DEPLOY.md §6.4](../../BackupOps/deploy/DEPLOY.md) do BackupOps, trocando o nome. Executar no `pir-app-iis01`, em PowerShell elevado.

**6.1 Certificado autoassinado** (mesmo modelo do BackupOps), com `finops.swmintl.com` como DNS name (SAN):

```powershell
New-SelfSignedCertificate -DnsName 'finops.swmintl.com' -CertStoreLocation Cert:\LocalMachine\My -NotAfter (Get-Date).AddYears(1)
Get-ChildItem Cert:\LocalMachine\My | Where-Object { $_.DnsNameList.Unicode -contains 'finops.swmintl.com' } |
  Sort-Object NotAfter -Descending | Format-Table Thumbprint, Subject, NotAfter -AutoSize
```

Recomendação: assim que possível, substituir pelo certificado da **CA interna** (Opção A do §6.4.1: `certreq` gera a CSR no servidor e a chave privada nunca sai dele). Registrar a data de expiração do autoassinado num lembrete, porque o site para de funcionar quando ele vence.

**6.2 Binding https em 443 com SNI**, que permite dividir a porta com o BackupOps:

```powershell
Import-Module WebAdministration
$cert = Get-ChildItem Cert:\LocalMachine\My | Where-Object { $_.DnsNameList.Unicode -contains 'finops.swmintl.com' } |
  Sort-Object NotAfter -Descending | Select-Object -First 1
if (-not $cert) { throw 'Nenhum certificado para finops.swmintl.com em Cert:\LocalMachine\My.' }
New-WebBinding -Name FinOps -Protocol https -Port 443 -HostHeader finops.swmintl.com -SslFlag 1
(Get-WebBinding -Name FinOps -Protocol https).AddSslCertificate($cert.Thumbprint, 'My')
Get-WebBinding -Name FinOps | Format-Table protocol, bindingInformation, sslFlags -AutoSize
```

Confirmar o nome exato do site com `Get-Website`. O binding http atual pode ficar só para redirecionar: o `UseHttpsRedirection()` da API envia o usuário para https assim que o binding https existir.

**6.3 Confiança e HSTS (ressalva importante)**

- Com o certificado autoassinado, o navegador mostra um aviso, como acontece hoje no BackupOps. Para eliminar o aviso sem uma CA, distribua o certificado público (`.cer`, **sem** a chave privada) por GPO para *Trusted Root Certification Authorities* das estações.
- **Só ligue o HSTS (`UseHsts()`) depois que o certificado for confiável nas estações** (GPO ou CA). Em um host com HSTS, o navegador **não deixa** o usuário ignorar um erro de certificado, então o site ficaria inacessível para quem não confia no autoassinado.

**6.4 Ajustes ligados ao HTTPS**

- O SPN `HTTP/finops.swmintl.com` (Fase 1) vale para http e https; o Kerberos não muda.
- Adicionar `https://finops.swmintl.com` à zona *Local intranet* (GPO ou `AuthServerAllowlist` no Edge/Chrome); senão o navegador pede senha.
- Atualizar favoritos, links e monitores (`/healthz`, `/api/v1/health`) para https. As URLs `http://<server>/...` do [Frontend/README.md](../Frontend/README.md) passam a ser `https://finops.swmintl.com/...`.

## Fase 7: Cutover e limpeza

1. Deploy em homologação (ou no próprio servidor com a task desabilitada) e validar com os checks abaixo.
2. Desabilitar a task antiga, registrar a nova (Fase 4.3) e executar manualmente uma vez.
3. Trocar o app pool para a gMSA e publicar o novo `web.config`.
4. Criar o binding https (Fase 6) e avisar os usuários da nova URL `https://finops.swmintl.com`.
5. **Apagar os segredos dos arquivos antigos**: o `.env` antigo, o `web.config` e o `appsettings*.json` com secret, além de cópias em `backup/`, `publish-site/` e no histórico do Git (verificar com `git log -p -S AZURE_CLIENT_SECRET`).
6. **Revogar o client secret antigo** no app registration e **remover o login SQL** antigo.
7. Atualizar a documentação: [PRODUCAO_COLETA.md](../Data/AzureFinOps.Collect-Modulo1/PRODUCAO_COLETA.md) §3 e §5, [Readme.md do coletor](../Data/AzureFinOps.Collect-Modulo1/Readme.md), [Backend/README.md](../Backend/README.md) e [Frontend/README.md](../Frontend/README.md) §IIS. Criar um `FinOps/deploy/DEPLOY.md` enxuto que referencie as seções equivalentes do BackupOps, com a tabela de rotação e bloqueio (§8.6) adaptada.

## Fase 8 (futura, opcional): coletor como Worker .NET

Portar `collect_azure_costs.py` para um `AzureFinOps.Worker` (.NET 8, `UseWindowsService`, `AddAzureKeyVault`, Serilog com Event Log), instalado por um script derivado de `install-worker-service.ps1`. Isso unifica a operação com o BackupOps, mas é uma reescrita completa (parse FOCUS, Resource Graph, Retail Prices, Commitments). Avaliar só depois que as Fases 1-7 estiverem estáveis.

---

## Arquivos afetados (implementação)

| Arquivo | Mudança |
|---|---|
| `FinOps/Data/AzureFinOps.Collect-Modulo1/collect_azure_costs.py` | Credencial via Key Vault, credencial única e guardas de produção |
| `FinOps/Data/AzureFinOps.Collect-Modulo1/requirements.txt` | `+ azure-keyvault-secrets` |
| `FinOps/Data/AzureFinOps.Collect-Modulo1/env.example` | Sem segredos; `FINOPS_KEYVAULT_URI` e `Trusted_Connection` |
| `FinOps/Data/AzureFinOps.Collect-Modulo1/install-collector-task.ps1` | **Novo**: task com gMSA, grupo Arc, ACLs |
| `FinOps/Backend/AzureFinOps.Api/Program.cs` | Key Vault com prefixo, Swagger/HSTS |
| `FinOps/Backend/AzureFinOps.Api/PrefixKeyVaultSecretManager.cs` | **Novo** |
| `FinOps/Backend/AzureFinOps.Infrastructure/DependencyInjection/ServiceCollectionExtensions.cs` | `TokenCredential` singleton, sem fallback de env |
| `FinOps/Backend/AzureFinOps.Infrastructure/Costs/CostQueryService.cs` | Injetar `TokenCredential` |
| `FinOps/Backend/AzureFinOps.Api/web.config` → `FinOps/deploy/iis/web.config.template` | Sem segredos |
| Docs listados na Fase 7 | Novo procedimento, URLs em https |

## Verificação

1. **Identidade e vault** (no `pir-app-iis01`): `Test-ADServiceAccount _svc_finops` retorna `True`, `Resolve-DnsName swm-kv-infra01.vault.azure.net` resolve para o IP 10.x e `$env:IDENTITY_ENDPOINT` não está vazio.
2. **Coletor**: `Start-ScheduledTask AzureFinOps-Collect`. O log `logs\collect-*.log` termina com `Coleta finalizada com sucesso (sem erros)`, e o Last Run Result da task é `0x0`. No SQL: `SELECT TOP 5 * FROM cost.IngestionLog ORDER BY IngestionId DESC` mostra `DONE`, e `cost.AzureInventory`, `cost.AzureCommitment` e `cost.AzureRetailPrice` estão atualizados.
3. **Teste negativo do coletor**: com qualquer `AZURE_TENANT_ID`, `AZURE_CLIENT_ID` ou `AZURE_CLIENT_SECRET` no `.env`, ou `Pwd=` na connection string, o coletor aborta em Production com a mensagem da guarda.
4. **Troca de app registration pelo vault**: alterar `FinOps--Azure--ClientId` e `FinOps--Azure--ClientSecret` para um app de teste, reciclar o app pool e rodar a task. Os logs mostram o novo app em uso, sem nenhuma alteração de arquivo no servidor. Depois, voltar aos valores de produção.
5. **HTTPS**: a partir de uma estação, `curl.exe -k --negotiate -u : https://finops.swmintl.com/healthz` retorna 200, e `curl.exe -s -o NUL -w "%{http_code} %{redirect_url}" http://finops.swmintl.com/` retorna um redirect para `https://`. `Get-WebBinding -Name FinOps` lista https 443 com `sslFlags=1`.
6. **API**: Um endpoint de forecast (`/api/v1/costs/...` que chama `GetAzureForecastBySubscriptionAsync`) retorna dados, sem `Token acquisition failed` no log.
7. **SQL** (em `pir-sql-db01.swmintl.com`): `SELECT login_name, program_name FROM sys.dm_exec_sessions WHERE login_name LIKE '%_svc_finops%'` mostra as sessões da API e do coletor, e o login SQL antigo não existe mais.
8. **Auditoria**: em Log Analytics, `AzureDiagnostics | where OperationName == "SecretGet" and id_s contains "FinOps--"` mostra as leituras feitas pela identidade do servidor.
9. **Varredura de segredos**: `Select-String -Path <pastas do FinOps no servidor> -Pattern 'TENANT_ID|CLIENT_ID|CLIENT_SECRET|Pwd=|Password=' -Recurse` não retorna nada.
10. **Rotação**: gerar um novo secret, atualizar o vault, reciclar o app pool e rodar a task. Os dois funcionam, então revogar o secret antigo.
