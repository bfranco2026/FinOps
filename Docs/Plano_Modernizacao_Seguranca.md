# Plano: modernizar a segurança do FinOps no padrão do BackupOps

> **Status (21/12/2026): código implementado. A execução segue o [deploy/UPDATE.md, seção 0](../deploy/UPDATE.md).**
>
> **Decisões tomadas:**
> - **Deploy único:** a versão 2 entra junto com o Custo por VM e o coletor novo, em uma janela. A seção 0 do UPDATE
>   substitui a sequência de Etapas 4 a 7 deste plano: preparação (AD, SQL, vault, certificado), janela e limpeza.
>   As Etapas 0 a 3 e 8 continuam valendo, com os passos descritos lá.
> - **Key Vault:** o mesmo `swm-kv-infra01`, com o acesso controlado por RBAC (risco D3 aceito).
> - **App registration:** o atual. O client secret novo é criado depois e gravado no vault (UPDATE, passo C4).
> - **Certificado:** autoassinado, com o `.cer` distribuído por GPO (DEPLOY 6.4).
> - **Swagger:** só em Development.
>
> **Diferenças da implementação em relação ao desenho abaixo:**
> - **API:** não usa o provider de configuração do Key Vault (`AddAzureKeyVault`) nem o `PrefixKeyVaultSecretManager`.
>   - O `KeyVaultAppRegistrationCredential` lê os três segredos `FinOps--Azure--*` sob demanda, no primeiro forecast.
>   - Ele guarda o `ClientSecretCredential` e relê o vault uma vez se o Entra ID rejeitar o secret.
>   - Assim o vault **não** é dependência de startup: se ele cair, os dashboards continuam e só o forecast fica vazio.
>   - As guardas de produção ficam em `ProductionSecurityValidator` (Backend/AzureFinOps.Infrastructure/Security).
>   - O `UseHsts()` liga fora de Development, como no BackupOps: o navegador ignora o HSTS enquanto o certificado não
>     for confiável.
> - **Coletor:** a credencial e as guardas estão em `azure_auth.py`. Em produção, o coletor aborta com exit code 4.
> - **Tarefa:** `deploy/scripts/install-collector-task.ps1` registra a task como gMSA por padrão (`-ServiceAccount`),
>   recusa um `.env` com segredo e aplica o grupo do Arc e as ACLs.

## Contexto

Hoje os segredos do FinOps ficam em texto puro, em arquivos no servidor `pir-app-iis01`:

| Componente | Arquivo | Segredos |
|---|---|---|
| Coletor (Python, task `AzureFinOps-Collect`, `C:\Services\FinOpsCollector`) | `.env`, lido por `load_dotenv` em [collect_azure_costs.py:51](../Data/AzureFinOps.Collect-Modulo1/collect_azure_costs.py#L51) | `AZURE_TENANT_ID`, `AZURE_CLIENT_ID`, `AZURE_CLIENT_SECRET` e `SQL_CONNECTION_STRING` com `Uid/Pwd` |
| API (.NET 8, site IIS `FinOps`, `C:\inetpub\FinOps`) | `web.config` do servidor ([template atual](../deploy/iis/web.config.template)) | `AZURE_CLIENT_SECRET`, usado pelo `new DefaultAzureCredential()` do forecast ([CostQueryService.cs:81](../Backend/AzureFinOps.Infrastructure/Costs/CostQueryService.cs#L81) e [:291](../Backend/AzureFinOps.Infrastructure/Costs/CostQueryService.cs#L291)), e a connection string com login SQL |

Além disso, o site responde **só em HTTP**: as credenciais Windows (Negotiate) e os dados de custo trafegam sem
criptografia.

O BackupOps já resolveu o mesmo problema ([BackupOps/deploy/DEPLOY.md](../../BackupOps/deploy/DEPLOY.md) §1, §2.2, §6 e §8):
- **gMSA** `_svc_backupops$`: roda o app pool e o worker, e o AD gera e troca a senha.
- **SQL com Integrated Security**: login Windows da gMSA, sem senha na connection string.
- **Key Vault `swm-kv-infra01`** (RBAC, private endpoint): guarda Tenant ID, Client ID e Client Secret do app
  registration. O servidor só conhece a URL do vault.
- **Managed identity do Azure Arc** do `pir-app-iis01`: autentica no vault. A gMSA entra no grupo local
  *Hybrid agent extension applications* para poder pedir o token.
- **HTTPS** em 443 com SNI.

**O que já foi verificado (21/12/2026):**
- O histórico do Git **não tem segredos reais**: `web.config`, `.env` e `appsettings*.json` só aparecem com
  placeholders (`REPLACE_WITH_*`), e `.env` e `appsettings*.json` estão no `.gitignore`. Não é preciso reescrever o
  histórico.
- O pacote de deploy já não leva `web.config` nem `appsettings*.json` (`build-release.ps1`), e os scripts de update
  preservam a cópia do servidor.
- O frontend usa URLs relativas (`/api/v1`). Não há `http://` fixo para trocar.

## Resultado esperado

- Nenhum segredo em disco: `.env`, `web.config` e `appsettings*.json` ficam só com valores não secretos.
- A identidade inteira do app registration fica no Key Vault, com auditoria e rotação documentada. Trocar o secret, o
  app registration ou o tenant passa a ser atualizar o vault e reiniciar, sem deploy.
- Acesso ao SQL pela gMSA, com privilégio mínimo. Os logins SQL atuais são removidos.
- Site acessível por `https://finops.swmintl.com`.

## Princípios da execução

1. **Nenhum dado de custo muda.** A mudança é só de identidade e transporte. Depois de cada cutover, os totais da
   `CostFact` por mês e a `VmCostPeriodSummary` devem bater com os de antes (Verificação, item 2).
2. **Uma coisa por vez, sempre reversível.** Cada etapa tem rollback próprio. O que não tem volta (revogar o secret
   antigo, remover os logins SQL) fica para o fim, depois de pelo menos uma semana estável.
3. **O código novo chega antes do cutover e não muda nada sozinho.** Sem `KeyVault:Uri` (API) ou `FINOPS_KEYVAULT_URI`
   (coletor), os dois se comportam exatamente como hoje. O cutover passa a ser só configuração.
4. **O secret antigo continua válido até a Etapa 8.** Durante a transição, o coletor e a API podem usar credenciais
   diferentes sem quebrar nada.

---

## Decisões e pré-requisitos

| # | Item | Proposta | Dono | Status |
|---|---|---|---|---|
| D1 | Release do Custo por VM em produção ([UPDATE.md §0](../deploy/UPDATE.md)), com o coletor já em `C:\Services\FinOpsCollector` e a task `AzureFinOps-Collect` | Pré-requisito da Etapa 5 | FinOps | Pendente |
| D2 | Nome da gMSA | `SWMINTL\_svc_finops$`, separada da do BackupOps | AD | Decidido |
| D3 | Key Vault | O mesmo `swm-kv-infra01`, com prefixo `FinOps--`. Ver *Risco aceito* na Etapa 3 | Segurança | Aceitar o risco formalmente |
| D4 | Certificado | CA interna, se for possível obter antes da Etapa 7. Senão, autoassinado distribuído por GPO **antes** do binding (Etapa 7) | Infra | Pendente |
| D5 | Swagger em produção | Desligar (só em Development) | FinOps | Confirmar se alguém usa |
| D6 | Coletor | Continua em Python no Task Scheduler. Worker .NET fica como fase futura | FinOps | Decidido |
| D7 | Ambiente de homologação | Não existe. Cada cutover é feito em produção, com rollback testado e coleta manual | FinOps | Decidido |

**Pessoas necessárias:** administrador do AD (Etapa 1 e o SPN da Etapa 6), DBA (Etapas 2 e 8), administrador Azure com
acesso ao app registration e ao vault (Etapas 3 e 8), administrador do `pir-app-iis01` (Etapas 0 e 5 a 7) e, para a
Etapa 7, quem gerencia GPO/certificados.

---

## Arquitetura alvo

```
pir-app-iis01 (Azure Arc, managed identity)
 ├─ IIS site FinOps  https://finops.swmintl.com (443, SNI; http 80 só redireciona)
 │    app pool "FinOps" roda como SWMINTL\_svc_finops$
 │    API .NET 8 ──(Arc MI)──► Key Vault swm-kv-infra01 ──► FinOps--Azure--{TenantId,ClientId,ClientSecret}
 │              ──(ClientSecretCredential)──► management.azure.com (forecast)
 │              ──(Integrated Security)──► SQL pir-sql-db01.swmintl.com / FinOps
 └─ Scheduled Task "AzureFinOps-Collect" roda como SWMINTL\_svc_finops$
      C:\Services\FinOpsCollector\run_collect.ps1 → collect_azure_costs.py
              ──(Arc MI)──► Key Vault ──► os mesmos 3 segredos
              ──(ClientSecretCredential)──► Blob Storage, Resource Graph, Reservations
              ──(ODBC Trusted_Connection)──► SQL
```

O app registration continua sendo a identidade que acessa a Azure. A managed identity do Arc só lê o vault. Assim, as
roles atuais (Reader, Cost Management Reader, Storage Blob Data Reader, Reservations Reader) continuam valendo, sem
nenhuma nova atribuição de RBAC nas subscriptions.

---

## Visão geral das etapas

| Etapa | O que | Depende de | Impacto para o usuário | Rollback |
|---|---|---|---|---|
| 0 | Pré-checagens no servidor (só leitura) | — | Nenhum | — |
| 1 | gMSA no AD (**sem SPN**) | 0 | Nenhum | Remover a gMSA |
| 2 | Login SQL da gMSA | 1 | Nenhum | `DROP USER/LOGIN` |
| 3 | Novo client secret + segredos no vault | — | Nenhum | Apagar os segredos |
| 4 | Código compatível (coletor + API) | — | Nenhum (deploy normal) | `.old` ([UPDATE.md §6](../deploy/UPDATE.md)) |
| 5 | Cutover do coletor | 1, 2, 3, 4, D1 | Nenhum | Task volta para a conta anterior + `.env` anterior |
| 6 | Cutover da API (app pool, SPN, `web.config`) | 1, 2, 3, 4 | ~1 min fora do ar | App pool e `web.config` anteriores, SPN removido |
| 7 | HTTPS | 6, D4 | URL nova (http redireciona) | Remover o binding https |
| 8 | Limpeza irreversível | 5–7 estáveis por ≥ 1 semana | Nenhum | **Não há** |
| 9 | Documentação | 8 | — | — |

As Etapas 0 a 4 podem andar em paralelo. A ordem 5 → 6 → 7 deixa por último o que o usuário percebe.

---

## Etapa 0: Pré-checagens (no `pir-app-iis01`, PowerShell elevado; só leitura)

```powershell
# Arc e vault
Get-Service himds | Format-Table Name, Status                       # Running
$env:IDENTITY_ENDPOINT                                              # não pode estar vazio
Resolve-DnsName swm-kv-infra01.vault.azure.net                      # IP privado 10.x (private endpoint)

# Nome do site: precisa ser registro A, não CNAME (com CNAME o navegador pede o SPN do nome canônico e o
# Kerberos falha depois da Etapa 6)
Resolve-DnsName finops.swmintl.com | Format-Table Name, Type, IPAddress, NameHost

# SPN: não pode existir em nenhuma conta hoje (SPN duplicado quebra o Kerberos)
setspn -Q HTTP/finops.swmintl.com

# Site, bindings e identidade atual do app pool
Import-Module WebAdministration
Get-Website FinOps | Format-Table Name, State, PhysicalPath, applicationPool -AutoSize
Get-WebBinding -Name FinOps | Format-Table protocol, bindingInformation, sslFlags -AutoSize
Get-WebBinding | Where-Object bindingInformation -like '*:443:*' | Format-Table protocol, bindingInformation, sslFlags, ItemXPath -AutoSize
Get-ItemProperty "IIS:\AppPools\$((Get-Website FinOps).applicationPool)" -Name processModel | Format-List identityType, userName

# Coletor: conta atual da task e onde está o Python base da .venv (a gMSA precisa conseguir executá-lo)
(Get-ScheduledTask -TaskName 'AzureFinOps-Collect').Principal | Format-List UserId, LogonType, RunLevel
Get-Content C:\Services\FinOpsCollector\.venv\pyvenv.cfg | Select-String '^home'
```

Critérios para seguir:
- `IDENTITY_ENDPOINT` não está vazio.
- O vault resolve para um IP privado.
- `finops.swmintl.com` é um registro A.
- `setspn -Q` retorna *No such SPN found*.
- O `home` da `.venv` está em `C:\Program Files\...`. Se o Python estiver instalado por usuário (`AppData`), reinstale
  para todos os usuários e recrie a `.venv` antes da Etapa 5 (`install-collector-task.ps1` recria).

Anote a conta da task e a identidade do app pool: elas são o rollback das Etapas 5 e 6.

## Etapa 1: gMSA no Active Directory (administrador do AD)

Seguir [BackupOps DEPLOY.md §1.0–1.1](../../BackupOps/deploy/DEPLOY.md), trocando os nomes:

```powershell
# OU e grupo de computadores do FinOps (com o pir-app-iis01)
New-ADGroup -Name 'FinOps-Servers' -GroupScope Global -Path $ou
Add-ADGroupMember 'FinOps-Servers' -Members 'pir-app-iis01$'

# gMSA SEM o SPN: o SPN entra só no cutover da API (Etapa 6)
New-ADServiceAccount -Name '_svc_finops' -DNSHostName '_svc_finops.swmintl.com' -Path $ou `
  -PrincipalsAllowedToRetrieveManagedPassword 'FinOps-Servers' -KerberosEncryptionType AES128,AES256
```

> **Por que sem SPN agora (mudança em relação à versão anterior do plano):** assim que `HTTP/finops.swmintl.com`
> existe na gMSA, os navegadores pedem tickets Kerberos para ela. O app pool atual (`ApplicationPoolIdentity`) não
> consegue decifrá-los, e o login no site quebra para todos. O SPN só pode entrar junto com a troca do app pool e o
> `useAppPoolCredentials` (Etapa 6).

No `pir-app-iis01`: reiniciar (para pegar o grupo novo), depois `Install-ADServiceAccount _svc_finops` e
`Test-ADServiceAccount _svc_finops` (precisa retornar `True`). Dar à gMSA o direito **Log on as a batch job**, exigido
pela Scheduled Task.

Grupos de acesso ao site (`FinOps-Readers`) ficam fora deste escopo: hoje a API exige só um usuário autenticado
([Program.cs:24-29](../Backend/AzureFinOps.Api/Program.cs#L24-L29)).

## Etapa 2: SQL Server (DBA, em `pir-sql-db01.swmintl.com`)

Aditivo: os logins SQL atuais continuam funcionando até a Etapa 8.

```sql
USE master;  CREATE LOGIN [SWMINTL\_svc_finops$] FROM WINDOWS;
USE FinOps;
CREATE USER [SWMINTL\_svc_finops$] FOR LOGIN [SWMINTL\_svc_finops$];
GRANT SELECT ON SCHEMA::cost TO [SWMINTL\_svc_finops$];                 -- API (views) + coletor
GRANT INSERT, UPDATE, DELETE ON cost.Focus_Staging      TO [SWMINTL\_svc_finops$];
GRANT INSERT, UPDATE         ON cost.IngestionLog       TO [SWMINTL\_svc_finops$];
GRANT INSERT, UPDATE         ON cost.AzureInventory     TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE         ON cost.AzureRetailPrice   TO [SWMINTL\_svc_finops$];  -- bulk_replace_retail_prices faz DELETE
GRANT INSERT, UPDATE         ON cost.AzureCommitment    TO [SWMINTL\_svc_finops$];
GRANT EXECUTE ON cost.usp_MergeStagingToFact            TO [SWMINTL\_svc_finops$];  -- CostFact é escrita via ownership chaining
-- Custo por VM (snapshots diários e resultado da alocação mensal)
GRANT INSERT, DELETE ON cost.VmInventorySnapshot TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmResourceRelation  TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmBackupItem        TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostPeriodSummary TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostPeriodVm      TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostAllocation    TO [SWMINTL\_svc_finops$];
GRANT INSERT, DELETE ON cost.VmCostUnallocated   TO [SWMINTL\_svc_finops$];
```

- O SQL Server precisa resolver a gMSA no domínio (`Get-ADServiceAccount _svc_finops` funciona a partir dele).
- A API e o coletor usam a mesma gMSA, então a API também recebe as permissões de escrita do coletor. Isso foi aceito
  para manter uma única identidade, como no BackupOps. Separar exigiria uma segunda gMSA só para o app pool.
- As migrations continuam sendo aplicadas pelo DBA com a própria conta ([UPDATE.md §2](../deploy/UPDATE.md)), nunca
  pela gMSA.
- Qualquer `permission denied` no primeiro run da Etapa 5 aponta um GRANT que falta.

## Etapa 3: Key Vault `swm-kv-infra01` (administrador Azure)

O vault, o private endpoint e a role **Key Vault Secrets User** da managed identity do Arc do `pir-app-iis01` já
existem ([BackupOps DEPLOY.md §8.1–8.2](../../BackupOps/deploy/DEPLOY.md)). Não é preciso mexer em rede nem em RBAC.

1. **Criar um client secret novo** no app registration do FinOps. O atual esteve em `.env` e `web.config` e deve ser
   tratado como exposto. **Não revogue o antigo agora** (Etapa 8).
2. Gravar os três dados do app registration (no padrão `AzureBackupCollector--*` do BackupOps):

   | Secret | Valor |
   |---|---|
   | `FinOps--Azure--TenantId` | Tenant ID |
   | `FinOps--Azure--ClientId` | Application (client) ID do app registration do FinOps |
   | `FinOps--Azure--ClientSecret` | **Value** do novo secret (não o *Secret ID*), com `--expires` igual à expiração no app registration |

   ```powershell
   $vault = 'swm-kv-infra01'
   az keyvault secret set --vault-name $vault --name 'FinOps--Azure--TenantId' --value '<tenant id>'
   az keyvault secret set --vault-name $vault --name 'FinOps--Azure--ClientId' --value '<client id>'
   # Cole o Value no prompt: ele não aparece na tela nem no histórico
   $secret = [System.Net.NetworkCredential]::new('', (Read-Host 'Client secret VALUE' -AsSecureString)).Password
   if (-not $secret) { throw 'Segredo vazio.' }
   az keyvault secret set --vault-name $vault --name 'FinOps--Azure--ClientSecret' --value $secret --expires '<AAAA-MM-DD>T00:00:00Z'
   Remove-Variable secret
   ```

3. Auditoria: o diagnóstico `kv-audit` (BackupOps §8.4) já cobre o vault inteiro. Criar também um alerta de
   `SecretNearExpiry` para `FinOps--Azure--ClientSecret`.

**Risco aceito (D3):** o BackupOps e o FinOps usam a mesma managed identity do Arc, então os processos dos dois
conseguem, tecnicamente, ler os segredos um do outro. A separação vem de dois pontos: só as duas gMSAs ficam no grupo
*Hybrid agent extension applications*, e cada aplicação carrega apenas o próprio prefixo. Se isso não for aceitável, a
alternativa é um vault dedicado ao FinOps, com o mesmo código.

## Etapa 4: Código compatível (desenvolvimento; deploy normal pelo UPDATE.md)

Requisito central: **sem a URI do vault configurada, o comportamento é idêntico ao de hoje.** Isso permite publicar
esta etapa como uma release comum e testá-la em produção sem cutover.

### 4.1 Coletor ([collect_azure_costs.py](../Data/AzureFinOps.Collect-Modulo1/collect_azure_costs.py))

- `requirements.txt`: `+ azure-keyvault-secrets>=4.8`.
- Variáveis novas, nenhuma secreta: `FINOPS_KEYVAULT_URI` e `FINOPS_ENVIRONMENT` (`Production` ou `Development`).
- Helper `build_azure_credential()`, chamado uma vez em `main()`:
  - **Com `FINOPS_KEYVAULT_URI`:** em `Production` usa `ManagedIdentityCredential()` (o azure-identity suporta Arc via
    `IDENTITY_ENDPOINT`). Fora de produção usa `DefaultAzureCredential()` (o `az login` do desenvolvedor), como em
    [BackupOps.Worker/Program.cs:50-52](../../BackupOps/src/Collectors/BackupOps.Worker/Program.cs#L50-L52). Em seguida
    lê os três `FinOps--Azure--*` com `SecretClient` e retorna `ClientSecretCredential(tenant, client, secret)`.
  - **Sem `FINOPS_KEYVAULT_URI`:** `DefaultAzureCredential()`, como hoje.
- Usar essa credencial única em `get_blob_service()` ([linha 312](../Data/AzureFinOps.Collect-Modulo1/collect_azure_costs.py#L312)) e
  `get_azure_management_token()` ([linha 319](../Data/AzureFinOps.Collect-Modulo1/collect_azure_costs.py#L319)), que
  hoje criam um `DefaultAzureCredential()` a cada chamada (a função é chamada em 4 pontos: Resource Graph, reservas,
  snapshot de VM e commitments). Sem isso, sem `AZURE_CLIENT_SECRET` no ambiente, o `DefaultAzureCredential` cairia na
  managed identity do Arc, que não tem as roles nas subscriptions.
- Guardas, **só quando `FINOPS_KEYVAULT_URI` estiver definido e `FINOPS_ENVIRONMENT=Production`** (equivalentes ao
  `REPLACE_WITH` do BackupOps):
  - abortar se `AZURE_TENANT_ID`, `AZURE_CLIENT_ID` ou `AZURE_CLIENT_SECRET` estiverem no ambiente ou no `.env`
    ("identidade do app fora do Key Vault"). Isso também impede que o SDK use essas variáveis por conta própria;
  - abortar se algum dos três segredos vier vazio do vault;
  - abortar se `SQL_CONNECTION_STRING` tiver `PWD=` ou `Password=` (exige `Trusted_Connection=yes`).
- Logar só os **nomes** dos segredos e o Client ID em uso, nunca valores.
- Testes (pytest, sem rede): seleção da credencial por modo, as três guardas e "sem URI = comportamento atual".
- `env.example`: documentar `FINOPS_KEYVAULT_URI`/`FINOPS_ENVIRONMENT` e o exemplo com `Trusted_Connection`. Manter o
  bloco atual comentado como "modo legado" até a Etapa 9.

### 4.2 API

- [AzureFinOps.Api.csproj](../Backend/AzureFinOps.Api/AzureFinOps.Api.csproj): `+ Azure.Extensions.AspNetCore.Configuration.Secrets`.
  A Infrastructure já usa `Azure.Identity` 1.14.1.
- [Program.cs](../Backend/AzureFinOps.Api/Program.cs), logo depois de `CreateBuilder` (linha 9): bloco do Key Vault no
  padrão do [BackupOps Worker/Program.cs:33-61](../../BackupOps/src/Collectors/BackupOps.Worker/Program.cs#L33-L61):
  - só age se `KeyVault:Uri` estiver definido e for `https`;
  - em produção usa `ManagedIdentityCredential`, fora dela `DefaultAzureCredential`;
  - usa um `PrefixKeyVaultSecretManager("FinOps")` novo: `Load` aceita só nomes `FinOps--*`, e `GetKey` remove o prefixo
    e troca `--` por `:` (`FinOps--Azure--ClientSecret` vira `Azure:ClientSecret`). Assim a API não carrega os
    segredos do BackupOps.
- `AzureOptions { TenantId, ClientId, ClientSecret }`, ligada à seção `Azure`, e um `TokenCredential` singleton em
  [ServiceCollectionExtensions.cs](../Backend/AzureFinOps.Infrastructure/DependencyInjection/ServiceCollectionExtensions.cs):
  - **com os três valores:** `ClientSecretCredential`, que reaproveita o cache de token entre requisições;
  - **sem eles:** `DefaultAzureCredential`, como hoje (lê `AZURE_*` do `web.config`).
- [CostQueryService.cs](../Backend/AzureFinOps.Infrastructure/Costs/CostQueryService.cs): injetar o `TokenCredential` e
  remover os dois `new DefaultAzureCredential()` (linhas 81 e 291). Mesmo token, mesmas chamadas: o forecast não muda.
- Guardas de startup, **só quando `KeyVault:Uri` estiver definido e o ambiente for Production**:
  - falhar se faltar algum dos três `Azure:*`;
  - falhar se `AZURE_CLIENT_SECRET` estiver no ambiente;
  - falhar se a connection string tiver `Password=` ou `REPLACE_WITH`.
- Ajustes baixos de risco no mesmo PR: `AddServerHeader = false`; Swagger só em Development (D5). O `UseHsts()` fica
  para a Etapa 7, atrás de uma configuração (`Security:UseHsts`), porque depende da confiança no certificado.
- O fallback `AZUREFINOPS_CONNSTRING` ([ServiceCollectionExtensions.cs:21](../Backend/AzureFinOps.Infrastructure/DependencyInjection/ServiceCollectionExtensions.cs#L21))
  **fica** por enquanto. Ele é removido na Etapa 8, depois de confirmar que o servidor usa `ConnectionStrings__AzureFinOps`.
  O `AZUREFINOPS_CONNSTRING` do projeto Data (EF design-time) não é afetado.
- Testes (xUnit): `PrefixKeyVaultSecretManager` (filtro e mapeamento), a escolha da credencial e as guardas de startup.

### 4.3 Deploy

- `deploy/scripts/install-collector-task.ps1`: novo parâmetro `-ServiceAccount 'SWMINTL\_svc_finops$'`. Com ele, o
  script:
  - exige `Test-ADServiceAccount` e `IDENTITY_ENDPOINT`;
  - coloca a gMSA no grupo *Hybrid agent extension applications*;
  - registra a task sem senha (`-LogonType Password`, `-RunLevel Limited`);
  - aplica as ACLs (RX na pasta e na `.venv`, M em `logs`);
  - o `-Credential` atual continua existindo, como rollback.
- `deploy/iis/web.config.secure.template`: novo, sem segredos (o template atual continua valendo até a Etapa 9):
  - `ASPNETCORE_ENVIRONMENT=Production`;
  - `ConnectionStrings__AzureFinOps=Server=pir-sql-db01.swmintl.com;Database=FinOps;Integrated Security=SSPI;Encrypt=True;TrustServerCertificate=True;`;
  - `KeyVault__Uri=https://swm-kv-infra01.vault.azure.net/`;
  - `AzureCostManagement__Scope=...` (não secreto);
  - `removeServerHeader` e remoção de `X-Powered-By`.
- Publicar como release normal ([UPDATE.md §3 e §4](../deploy/UPDATE.md)). Conferir que o coletor e a API seguem
  funcionando exatamente como antes.

## Etapa 5: Cutover do coletor (no `pir-app-iis01`, PowerShell elevado)

Pré-requisitos: D1 e as Etapas 1 a 4. Faça fora do horário da task.

```powershell
$dir = 'C:\Services\FinOpsCollector'
Disable-ScheduledTask -TaskName 'AzureFinOps-Collect' | Out-Null
# 1. Guardar o .env atual, só para administradores; é o rollback e é apagado na Etapa 8
Copy-Item "$dir\.env" "C:\Services\FinOpsCollector.env.pre-kv"
icacls C:\Services\FinOpsCollector.env.pre-kv /inheritance:r /grant:r 'BUILTIN\Administrators:F'
# 2. Editar o .env: remover AZURE_TENANT_ID/CLIENT_ID/CLIENT_SECRET e adicionar
#      FINOPS_KEYVAULT_URI=https://swm-kv-infra01.vault.azure.net/
#      FINOPS_ENVIRONMENT=Production
#      SQL_CONNECTION_STRING=Driver={ODBC Driver 18 for SQL Server};Server=pir-sql-db01.swmintl.com;Database=FinOps;Trusted_Connection=yes;Encrypt=yes;TrustServerCertificate=yes;
notepad "$dir\.env"
# 3. Task como gMSA (grupo Arc, ACLs, mesmos horários)
C:\Services\install-collector-task.ps1 -ServiceAccount 'SWMINTL\_svc_finops$' -CopyTriggersFrom 'AzureFinOps-Collect'
# 4. Rodar e acompanhar
Start-ScheduledTask -TaskName 'AzureFinOps-Collect'
Get-ChildItem "$dir\logs" | Sort-Object LastWriteTime | Select-Object -Last 1 | Get-Content -Wait
```

Critérios de sucesso:
- O log mostra o Client ID lido do vault.
- O log termina com `Coleta finalizada com sucesso (sem erros).`
- `LastTaskResult` é 0.
- Os itens 2 e 7 da Verificação passam.

**Rollback:** restaurar `C:\Services\FinOpsCollector.env.pre-kv` como `.env` e rodar
`install-collector-task.ps1 -Credential (Get-Credential <conta anotada na Etapa 0>) -CopyTriggersFrom 'AzureFinOps-Collect'`.

## Etapa 6: Cutover da API (no `pir-app-iis01`; administrador do AD para o SPN)

Pré-requisitos: Etapas 1 a 4. Janela de alguns minutos: o login no site pode falhar entre os passos 3 e 5, então
execute tudo em sequência.

```powershell
Import-Module WebAdministration
$site = 'FinOps'; $pool = (Get-Website $site).applicationPool
# 1. Backup do web.config atual (rollback; apagado na Etapa 8)
Copy-Item C:\inetpub\FinOps\web.config C:\inetpub\FinOps.web.config.pre-kv
icacls C:\inetpub\FinOps.web.config.pre-kv /inheritance:r /grant:r 'BUILTIN\Administrators:F'
# 2. gMSA no grupo do Arc (já feito na Etapa 5) e leitura da pasta do site
icacls C:\inetpub\FinOps /grant 'SWMINTL\_svc_finops$:(OI)(CI)RX'
# 3. App pool como gMSA
Set-ItemProperty "IIS:\AppPools\$pool" -Name processModel -Value @{ identityType = 'SpecificUser'; userName = 'SWMINTL\_svc_finops$'; password = '' }
# 4. Kerberos com a identidade do pool (BackupOps §6.5)
$p = @{ PSPath = 'MACHINE/WEBROOT/APPHOST'; Location = $site }
Set-WebConfigurationProperty @p -Filter 'system.webServer/security/authentication/windowsAuthentication' -Name useKernelMode -Value $true
Set-WebConfigurationProperty @p -Filter 'system.webServer/security/authentication/windowsAuthentication' -Name useAppPoolCredentials -Value $true
# 5. SPN na gMSA (administrador do AD; uma única vez em todo o domínio)
setspn -S HTTP/finops.swmintl.com SWMINTL\_svc_finops$
# 6. web.config novo, a partir de deploy\iis\web.config.secure.template (sem segredos)
notepad C:\inetpub\FinOps\web.config
# 7. Reiniciar o site e o pool
Stop-Website $site; Restart-WebAppPool $pool; Start-Website $site
```

Nas estações de teste, `klist purge` antes de testar (o ticket antigo fica em cache).

Critérios de sucesso:
- O site abre sem pedir senha.
- `klist` mostra um ticket `HTTP/finops.swmintl.com`.
- O forecast retorna dados (Verificação, item 6).
- `sys.dm_exec_sessions` mostra a gMSA (item 7).

**Rollback:**
1. `setspn -D HTTP/finops.swmintl.com SWMINTL\_svc_finops$`.
2. `useAppPoolCredentials` = `$false`.
3. App pool volta para `ApplicationPoolIdentity`.
4. Restaurar `FinOps.web.config.pre-kv`.
5. Reiniciar o site.

## Etapa 7: HTTPS (no `pir-app-iis01`)

Pré-requisitos: Etapa 6 e D4. **Ordem importante:** assim que o binding https existe, o `UseHttpsRedirection()`
([Program.cs:54](../Backend/AzureFinOps.Api/Program.cs#L54)) passa a mandar todo mundo para https. Por isso, a
confiança no certificado vem **antes** do binding.

1. **Certificado** com `finops.swmintl.com` no SAN:
   - de preferência da CA interna (`certreq`: a chave privada nunca sai do servidor; BackupOps §6.4.1, Opção A);
   - senão autoassinado (`New-SelfSignedCertificate -DnsName 'finops.swmintl.com' -CertStoreLocation Cert:\LocalMachine\My -NotAfter (Get-Date).AddYears(1)`),
     com o `.cer` público (**sem** a chave privada) distribuído por GPO em *Trusted Root Certification Authorities*.

   Registre a data de expiração num lembrete: o site para quando ele vence.
2. **Zona *Local intranet*:** incluir `https://finops.swmintl.com` (GPO ou `AuthServerAllowlist` no Edge/Chrome), senão
   o navegador pede senha.
3. **Binding https em 443 com SNI**, que divide a porta com o BackupOps:
   ```powershell
   Import-Module WebAdministration
   $cert = Get-ChildItem Cert:\LocalMachine\My | Where-Object { $_.DnsNameList.Unicode -contains 'finops.swmintl.com' } |
     Sort-Object NotAfter -Descending | Select-Object -First 1
   if (-not $cert) { throw 'Nenhum certificado para finops.swmintl.com em Cert:\LocalMachine\My.' }
   New-WebBinding -Name FinOps -Protocol https -Port 443 -HostHeader finops.swmintl.com -SslFlag 1
   (Get-WebBinding -Name FinOps -Protocol https).AddSslCertificate($cert.Thumbprint, 'My')
   Get-WebBinding -Name FinOps | Format-Table protocol, bindingInformation, sslFlags -AutoSize
   ```
   O binding http na porta 80 continua, só para redirecionar.
4. **HSTS:** ligar `Security:UseHsts=true` no `web.config` **só depois** que o certificado for confiável em todas as
   estações. Com HSTS, o navegador não deixa ignorar erro de certificado.
5. Atualizar favoritos, links, monitores (`/healthz`) e as URLs dos guias em [deploy/](../deploy/) para `https://`.
   O SPN não muda: vale para http e https.

**Rollback:** `Remove-WebBinding -Name FinOps -Protocol https -Port 443 -HostHeader finops.swmintl.com`. O http volta a
servir direto.

## Etapa 8: Limpeza irreversível (depois de ≥ 1 semana estável)

1. **Revogar o client secret antigo** no app registration.
2. **Remover os logins SQL antigos** (os do `.env` e do `web.config` anteriores). Antes, confira que não há sessões:
   `SELECT login_name, COUNT(*) FROM sys.dm_exec_sessions GROUP BY login_name`.
3. **Apagar as cópias com segredos** no servidor:
   - `C:\Services\FinOpsCollector.env.pre-kv` e `C:\inetpub\FinOps.web.config.pre-kv`;
   - `C:\Services\FinOpsCollector.old` e `C:\inetpub\FinOps.old`: os scripts de update copiam o `.env` e o
     `web.config` para as pastas `.old`;
   - a pasta antiga `C:\FinOps\AzureFinOps.Collect-Modulo1`, se ainda existir;
   - `Backend\publish-site\` e outras cópias locais nas máquinas de build.
4. Remover o fallback `AZUREFINOPS_CONNSTRING` da API (release normal).
5. Rodar a varredura de segredos (Verificação, item 9).

## Etapa 9: Documentação

- [deploy/DEPLOY.md](../deploy/DEPLOY.md) e [UPDATE.md](../deploy/UPDATE.md):
  - trocar os passos 🔒 pelo modelo novo (gMSA, vault, https);
  - incluir a tabela de rotação e bloqueio (no modelo de BackupOps §8.6);
  - promover `web.config.secure.template` a `web.config.template`.
- [deploy/FinOps Server.md](../deploy/FinOps%20Server.md): o diagrama "depois" vira o atual.
- [env.example](../Data/AzureFinOps.Collect-Modulo1/env.example), [PRODUCAO_COLETA.md](../Data/AzureFinOps.Collect-Modulo1/PRODUCAO_COLETA.md)
  §1, §3 e §5 e o [Readme.md do coletor](../Data/AzureFinOps.Collect-Modulo1/Readme.md): remover o modo legado.

## Fase futura (opcional): coletor como Worker .NET

Portar `collect_azure_costs.py` e `vm_cost_allocation.py` para um `AzureFinOps.Worker` (.NET 8, `UseWindowsService`,
`AddAzureKeyVault`, Serilog com Event Log), no modelo do `install-worker-service.ps1` do BackupOps. Isso unifica a
operação, mas é uma reescrita completa (parse FOCUS, Resource Graph, Retail Prices, Commitments, alocação de VM, com a
paridade de valores a refazer). Avaliar só depois das Etapas 0 a 9.

---

## Arquivos afetados

| Arquivo | Etapa | Mudança |
|---|---|---|
| `Data/AzureFinOps.Collect-Modulo1/collect_azure_costs.py` | 4 | Credencial única via vault, guardas só no modo vault |
| `Data/AzureFinOps.Collect-Modulo1/requirements.txt` | 4 | `+ azure-keyvault-secrets` |
| `Data/AzureFinOps.Collect-Modulo1/env.example` | 4, 9 | Variáveis novas; o modo legado sai na Etapa 9 |
| `Data/AzureFinOps.Collect-Modulo1/tests/test_credentials.py` | 4 | **Novo** |
| `Backend/AzureFinOps.Api/Program.cs` | 4 | Key Vault com prefixo, guardas, Swagger, `Server` header, HSTS configurável |
| `Backend/AzureFinOps.Api/PrefixKeyVaultSecretManager.cs` | 4 | **Novo** |
| `Backend/AzureFinOps.Infrastructure/DependencyInjection/ServiceCollectionExtensions.cs` | 4, 8 | `TokenCredential` singleton; o fallback de env sai na Etapa 8 |
| `Backend/AzureFinOps.Infrastructure/Costs/CostQueryService.cs` | 4 | Injetar `TokenCredential` |
| `Backend/AzureFinOps.Tests/Security/*` | 4 | **Novo** |
| `deploy/scripts/install-collector-task.ps1` | 4 | `-ServiceAccount` (gMSA, grupo Arc, ACLs) |
| `deploy/iis/web.config.secure.template` | 4, 9 | **Novo**; vira o `web.config.template` na Etapa 9 |
| Docs da Etapa 9 | 9 | Novo procedimento, URLs em https |

## Verificação

1. **Identidade e vault** (no `pir-app-iis01`): `Test-ADServiceAccount _svc_finops` retorna `True`,
   `Resolve-DnsName swm-kv-infra01.vault.azure.net` resolve para 10.x e `$env:IDENTITY_ENDPOINT` não está vazio.
2. **Dados inalterados** (antes e depois das Etapas 5 e 6):
   ```sql
   SELECT BillingPeriod, COUNT(*) AS Linhas, SUM(BilledCost) AS Billed FROM cost.CostFact GROUP BY BillingPeriod ORDER BY 1;
   SELECT BillingPeriod, Status, TotalBilled, Allocated, Unallocated FROM cost.VmCostPeriodSummary ORDER BY 1;
   ```
   Os meses fechados são idênticos. O mês corrente só muda pela carga nova do dia.
3. **Coletor:** depois de `Start-ScheduledTask AzureFinOps-Collect`, o log termina com
   `Coleta finalizada com sucesso (sem erros).` e `LastTaskResult` é 0. Os últimos `cost.IngestionLog` estão `DONE`, e
   `AzureInventory`, `AzureCommitment`, `AzureRetailPrice` e `VmInventorySnapshot` foram atualizados.
4. **Teste negativo do coletor:** no modo vault, com `AZURE_CLIENT_SECRET` no `.env` ou `Pwd=` na connection string, o
   coletor aborta com a mensagem da guarda.
5. **Troca de app registration pelo vault:** alterar `FinOps--Azure--ClientId` e `FinOps--Azure--ClientSecret` para um
   app de teste, reciclar o app pool e rodar a task. Os logs mostram o novo Client ID, sem nenhuma alteração de arquivo.
   Depois, voltar aos valores de produção.
6. **API:** o dashboard Main mostra o forecast (endpoint que chama `GetAzureForecastBySubscriptionAsync`), sem
   `Token acquisition failed` no log.
7. **SQL:** `SELECT login_name, program_name FROM sys.dm_exec_sessions WHERE login_name LIKE '%_svc_finops%'` mostra as
   sessões da API e do coletor. Depois da Etapa 8, os logins antigos não existem.
8. **HTTPS:** de uma estação, `curl.exe --negotiate -u : https://finops.swmintl.com/healthz` retorna 200 (com
   autoassinado não confiável, `-k`), e `curl.exe -s -o NUL -w "%{http_code} %{redirect_url}" http://finops.swmintl.com/`
   retorna redirect para `https://`.
9. **Varredura de segredos** (depois da Etapa 8):
   `Select-String -Path C:\inetpub\FinOps\*.config, C:\inetpub\FinOps\*.json, C:\Services\FinOpsCollector\.env -Pattern 'CLIENT_SECRET|ClientSecret|Pwd=|Password='`
   não retorna nada.
10. **Auditoria:** em Log Analytics, `AzureDiagnostics | where OperationName == "SecretGet" and id_s contains "FinOps--"`
    mostra as leituras da identidade do servidor.
11. **Rotação:** gerar um novo secret, atualizar o vault, reciclar o app pool e rodar a task. Os dois funcionam, então
    revogar o secret anterior.
