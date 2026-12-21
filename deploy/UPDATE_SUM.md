# FinOps — Atualização (resumo dos comandos)

Detalhes, conferências e rollback: [UPDATE.md](UPDATE.md). Sempre nesta ordem: **banco → coletor → API + frontend**.
Rode da máquina de build, em PowerShell, na raiz do repositório.

> A versão 2 (Custo por VM + segurança) **não** usa este resumo: siga a [seção 0 do UPDATE.md](UPDATE.md).

## 0 - Código e pacote

```powershell
cd D:\GitRepo\FinOps
git pull
.\deploy\scripts\build-release.ps1                 # testes + C:\Deploy\FinOps\Api e \Collector
```

## 1 - Banco (só se há migration nova)

```powershell
cd D:\GitRepo\FinOps\Data\AzureFinOps.Data-Modulo0
$env:AZUREFINOPS_CONNSTRING = 'Server=pir-sql-db01.swmintl.com;Database=FinOps;Integrated Security=SSPI;TrustServerCertificate=True;'
sqlcmd -S pir-sql-db01.swmintl.com -E -b -Q "BACKUP DATABASE FinOps TO DISK = N'D:\Backups\FinOps-antes-update-$(Get-Date -Format 'yyyyMMdd-HHmm').bak' WITH COPY_ONLY, COMPRESSION, CHECKSUM"
dotnet ef migrations list                          # (Pending) = será aplicada
dotnet ef database update
cd D:\GitRepo\FinOps
```

## 2 - Coletor

```powershell
.\deploy\scripts\deploy-collector.ps1
Invoke-Command -ComputerName pir-app-iis01 { Start-ScheduledTask -TaskName 'AzureFinOps-Collect' }      # opcional: rodar agora
Get-ChildItem \\pir-app-iis01\c$\Services\FinOpsCollector\logs | Sort-Object LastWriteTime | Select-Object -Last 1 | Get-Content -Tail 30
```

## 3 - API + frontend

```powershell
.\deploy\scripts\deploy-api.ps1                    # só frontend: -FrontendOnly
curl.exe -k -s -o NUL -w "%{http_code}`n" --negotiate -u : https://finops.swmintl.com/healthz   # 200 (de uma estação)
Get-Content \\pir-app-iis01\c$\inetpub\FinOps\version.txt
```

Abra o site com **Ctrl+F5**.

## Trocar o client secret

```powershell
$secret = [System.Net.NetworkCredential]::new('', (Read-Host 'Client secret VALUE' -AsSecureString)).Password
az keyvault secret set --vault-name swm-kv-infra01 --name 'FinOps--Azure--ClientSecret' --value $secret --expires '<AAAA-MM-DD>T00:00:00Z'
Remove-Variable secret
Invoke-Command -ComputerName pir-app-iis01 { Import-Module WebAdministration; Restart-WebAppPool FinOps }
# conferir o forecast e a próxima coleta; depois apagar o secret antigo no app registration
```

## Rollback rápido

```powershell
# API + frontend
Invoke-Command -ComputerName pir-app-iis01 -ScriptBlock {
  Import-Module WebAdministration
  $pool = (Get-Website FinOps).applicationPool
  Stop-Website FinOps; Stop-WebAppPool $pool
  while ((Get-WebAppPoolState $pool).Value -ne 'Stopped') { Start-Sleep 1 }
  robocopy C:\inetpub\FinOps.old C:\inetpub\FinOps /MIR /XF web.config appsettings*.json /XD logs | Out-Null
  Start-WebAppPool $pool; Start-Website FinOps
}

# Coletor
Invoke-Command -ComputerName pir-app-iis01 -ScriptBlock {
  Disable-ScheduledTask -TaskName 'AzureFinOps-Collect' | Out-Null
  robocopy C:\Services\FinOpsCollector.old C:\Services\FinOpsCollector /MIR /XF .env /XD .venv logs | Out-Null
  & C:\Services\FinOpsCollector\.venv\Scripts\python.exe -m pip install -q -r C:\Services\FinOpsCollector\requirements.txt
  Enable-ScheduledTask -TaskName 'AzureFinOps-Collect' | Out-Null
}
```
