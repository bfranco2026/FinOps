# FinOps — Atualização (resumo)

Rode num PowerShell **fora do VS Code**: o terminal do VS Code quebra o `dotnet`. Detalhes e erros: [UPDATE.md](UPDATE.md).

## 1 - Código e pacote

```powershell
cd D:\GitRepo\FinOps
git pull
.\deploy\scripts\build-release.ps1                 # C:\Deploy\FinOps\Api e \Collector
```

## 2 - Banco (só se houver migration nova)

```powershell
cd D:\GitRepo\FinOps\Data\AzureFinOps.Data-Modulo0
$env:AZUREFINOPS_CONNSTRING = 'Server=pir-sql-db01;Database=FinOps;User Id=<login db_owner>;Password=<senha>;TrustServerCertificate=True;'
dotnet ef migrations list                          # (Pending) = será aplicada
dotnet ef database update
cd D:\GitRepo\FinOps
```

## 3 - Coletor

```powershell
.\deploy\scripts\deploy-collector.ps1
Invoke-Command -ComputerName pir-app-iis01 { Start-ScheduledTask -TaskName 'AzureFinOps-Collect' }
Get-ChildItem \\pir-app-iis01\c$\Services\FinOpsCollector\logs | Sort-Object LastWriteTime | Select-Object -Last 1 | Get-Content -Tail 20
# no fim: "Coleta finalizada com sucesso"
```

## 4 - API + Frontend

```powershell
.\deploy\scripts\deploy-api.ps1                    # só frontend: -FrontendOnly
curl.exe -k -s -o NUL -w "%{http_code}`n" --negotiate -u : https://finops.swmintl.com/healthz   # 200
```

Abra `https://finops.swmintl.com` com **Ctrl+F5**. Anote o commit: `Get-Content \\pir-app-iis01\c$\inetpub\FinOps\version.txt`.
