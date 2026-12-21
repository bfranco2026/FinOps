# FinOps versão 2 — o que falta

A versão 2 (Custo por VM + segurança) foi implantada em **21/12/2026**, commit `d7c4cd5`. Este arquivo guarda só o que
ainda falta dela. **Apague-o depois da fase C.**

Diferenças do plano original encontradas no deploy (o DEPLOY.md e o UPDATE.md já estão corrigidos):
- O http do site é a porta **8080** (`http://finops.swmintl.com:8080` redireciona para o https).
- O acesso ao site é restrito a uma lista de usuários no `web.config` do servidor (bloco `<authorization>`).
- A gMSA ficou com `db_datareader` e `db_datawriter` no `FinOps`, mais o `GRANT EXECUTE` em `cost.usp_MergeStagingToFact`.
- A migration e a recarga foram feitas com o login SQL `appuser` (db_owner).

## Fase C: limpeza (a partir de 28/12/2026, depois de uma semana estável)

Ela apaga o caminho de volta: só comece se a coleta diária e o site estiverem estáveis.

- [ ] **C1. Coletor antigo** (no servidor): `Unregister-ScheduledTask -TaskName 'AzurreFinOps Collect' -Confirm:$false`
      e apagar `C:\FinOps\AzureFinOps.Collect-Modulo1`. O `.env` dela tem segredos.
- [ ] **C2. Cópias com segredos:** apagar `C:\Deploy\FinOps-rollback` e `C:\inetpub\FinOps.old` no servidor, e cópias
      antigas de `publish-site\` e `.env` nas máquinas de build.
- [ ] **C3. Logins SQL antigos** (DBA). Antes, defina quem aplica as próximas migrations: o `appuser` é usado para
      isso. Se ele for removido, alguém precisa de db_owner (ou db_ddladmin) no `FinOps`.

      ```sql
      SELECT login_name, program_name, COUNT(*) FROM sys.dm_exec_sessions GROUP BY login_name, program_name;
      -- para cada login antigo que ninguém mais usa:
      -- USE FinOps; DROP USER [<login>];  USE master; DROP LOGIN [<login>];
      ```

- [ ] **C4. Client secret novo.** **Fazer já**, sem esperar a semana: o secret atual foi exposto. Siga
      [DEPLOY.md §3.4](DEPLOY.md#34-trocar-ou-bloquear) e apague o secret antigo no app registration. Depois disso, o
      rollback abaixo precisa do secret novo no `web.config` antigo.
- [ ] **C5. Tabela de trabalho da recarga:** `DROP TABLE FinOps.dbo.Recarga_v2_Antes;`
- [ ] **C6. Permissões mínimas da gMSA (opcional):** trocar `db_datareader` e `db_datawriter` pelos GRANTs da
      [DEPLOY.md §2.2](DEPLOY.md#22-acesso-da-gmsa).

## Rollback da versão 2 (só até a fase C)

O banco fica como está: a migration é aditiva e a versão antiga ignora as colunas e tabelas novas. No servidor,
PowerShell elevado:

```powershell
# API
Import-Module WebAdministration
$site = 'FinOps'; $pool = (Get-Website $site).applicationPool
Stop-Website $site
robocopy C:\inetpub\FinOps.old C:\inetpub\FinOps /MIR /XD logs | Out-Null
Copy-Item C:\Deploy\FinOps-rollback\web.config C:\inetpub\FinOps\web.config -Force
Get-ChildItem C:\Deploy\FinOps-rollback -Filter appsettings*.json | Copy-Item -Destination C:\inetpub\FinOps
Set-ItemProperty "IIS:\AppPools\$pool" -Name processModel -Value @{ identityType = 'ApplicationPoolIdentity' }
Set-WebConfigurationProperty -PSPath 'MACHINE/WEBROOT/APPHOST' -Location $site -Filter 'system.webServer/security/authentication/windowsAuthentication' -Name useAppPoolCredentials -Value $false
icacls C:\inetpub\FinOps /grant "IIS AppPool\${pool}:(OI)(CI)RX" | Out-Null
Remove-WebBinding -Name $site -Protocol https -Port 443 -HostHeader finops.swmintl.com
Restart-WebAppPool $pool; Start-Website $site
#   administrador do domínio: setspn -D HTTP/finops.swmintl.com 'SWMINTL\_svc_finops$'

# Coletor
Disable-ScheduledTask -TaskName 'AzureFinOps-Collect' | Out-Null
Enable-ScheduledTask  -TaskName 'AzurreFinOps Collect' | Out-Null
```

## Pendências encontradas no deploy

- Reserva `VirtualMachines_RI_06-24-2026_13-12` (ordem `cb1f2f55-...`, 2× D2as_v5, 3 anos, mensal): sem uso desde
  11/2026 e paga até 06/2029, numa subscription fora dos exports. Avaliar exchange ou reembolso.
- Coletor: `cost.AzureCommitment.CommitmentOrderId` guarda o ID da reserva, não o da ordem
  (`collect_azure_costs.py`, `name.partition("/")`). Extrair os dois IDs do `CommitmentArmId`.
