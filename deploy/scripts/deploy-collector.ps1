<#
.SYNOPSIS
  Atualiza o coletor Python do FinOps no servidor, guardando a versao anterior para rollback.

.DESCRIPTION
  Executar na maquina de build, depois de build-release.ps1. Requer PowerShell remoting e \\servidor\c$.
  1. Desabilita a Scheduled Task e espera a coleta em andamento terminar.
  2. Copia a pasta atual para <pasta>.old.
  3. Copia o pacote com robocopy /MIR, PRESERVANDO .env, .venv e logs do servidor.
  4. Atualiza as dependencias (pip install -r requirements.txt) na .venv do servidor.
  5. Habilita a task de novo.
  A primeira instalacao (criar .venv, .env e a task) e feita com install-collector-task.ps1 (DEPLOY.md, secao 8.4).

.EXAMPLE
  .\deploy\scripts\deploy-collector.ps1
#>
[CmdletBinding()]
param(
    [string]$Server = 'pir-app-iis01',
    [string]$CollectorPath = 'C:\Services\FinOpsCollector',
    [string]$TaskName = 'AzureFinOps-Collect',
    [string]$Source = 'C:\Deploy\FinOps\Collector'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not (Test-Path (Join-Path $Source 'collect_azure_costs.py'))) {
    throw "Pacote nao encontrado em $Source. Execute deploy\scripts\build-release.ps1 primeiro."
}
$unc = "\\$Server\" + ($CollectorPath -replace '^([A-Za-z]):', '$1$')

# 1 e 2. Parar a task e guardar a versao anterior
Invoke-Command -ComputerName $Server -ArgumentList $CollectorPath, $TaskName -ScriptBlock {
    param($path, $task)
    if (-not (Test-Path (Join-Path $path '.venv\Scripts\python.exe'))) {
        throw "Coletor nao instalado em $path (sem .venv). Use install-collector-task.ps1 (DEPLOY.md, secao 8.4)."
    }
    if (-not (Test-Path (Join-Path $path '.env'))) { throw "Arquivo .env nao encontrado em $path." }
    Get-ScheduledTask -TaskName $task | Out-Null      # falha se a task nao existir
    Disable-ScheduledTask -TaskName $task | Out-Null
    $escaped = [regex]::Escape($path)
    while (Get-CimInstance Win32_Process -Filter "Name = 'python.exe'" | Where-Object { $_.CommandLine -match $escaped }) {
        Write-Host 'Coleta em andamento; aguardando terminar...'
        Start-Sleep 30
    }
    robocopy $path "$path.old" /MIR /XD .venv logs /NFL /NDL /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "Copia de seguranca para $path.old falhou ($LASTEXITCODE)." }
}
Write-Host "Task '$TaskName' desabilitada; versao anterior em $CollectorPath.old."

$copyOk = $false
try {
    # 3. Copiar, preservando .env, .venv e logs
    robocopy $Source $unc /MIR /XF .env /XD .venv logs /NFL /NDL /NP | Out-Host
    if ($LASTEXITCODE -ge 8) { throw "robocopy falhou (exit code $LASTEXITCODE)." }

    # 4. Dependencias
    Invoke-Command -ComputerName $Server -ArgumentList $CollectorPath -ScriptBlock {
        param($path)
        & (Join-Path $path '.venv\Scripts\python.exe') -m pip install --disable-pip-version-check -q -r (Join-Path $path 'requirements.txt')
        if ($LASTEXITCODE -ne 0) { throw "pip install falhou ($LASTEXITCODE)." }
    }
    $copyOk = $true
}
finally {
    if ($copyOk) {
        Invoke-Command -ComputerName $Server -ArgumentList $TaskName -ScriptBlock {
            param($task)
            Enable-ScheduledTask -TaskName $task | Out-Null
            Get-ScheduledTask -TaskName $task | Format-Table TaskName, State -AutoSize | Out-String | Write-Host
        }
    }
    else {
        Write-Warning "A task '$TaskName' ficou DESABILITADA porque a atualizacao falhou. Corrija e rode de novo, ou faca o rollback (UPDATE.md, secao 6)."
    }
}
Get-Content (Join-Path $unc 'version.txt') | Write-Host
Write-Host "Coletor atualizado. Para testar agora: Invoke-Command -ComputerName $Server { Start-ScheduledTask -TaskName '$TaskName' } e leia o log (UPDATE.md, 4.1)." -ForegroundColor Green
