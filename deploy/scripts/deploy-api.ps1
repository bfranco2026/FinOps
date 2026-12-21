<#
.SYNOPSIS
  Atualiza a API + frontend do FinOps no IIS do servidor, guardando a versao anterior para rollback.

.DESCRIPTION
  Executar na maquina de build, depois de build-release.ps1. Requer PowerShell remoting para o servidor
  (Invoke-Command) e acesso ao compartilhamento administrativo (\\servidor\c$). Sem remoting, faca a copia
  com robocopy a partir do proprio servidor.

  Completo (padrao):
    1. Para o site e o app pool (somente os do FinOps; nada de iisreset).
    2. Copia a versao atual para <pasta>.old (rollback).
    3. Copia o pacote com robocopy /MIR, PRESERVANDO web.config, appsettings*.json e logs do servidor.
    4. Inicia o app pool e o site.
  -FrontendOnly: copia so o wwwroot, sem parar o site.

.EXAMPLE
  .\deploy\scripts\deploy-api.ps1
  .\deploy\scripts\deploy-api.ps1 -FrontendOnly
#>
[CmdletBinding()]
param(
    [string]$Server = 'pir-app-iis01',
    [string]$Site = 'FinOps',
    [string]$SitePath = 'C:\inetpub\FinOps',
    [string]$Source = 'C:\Deploy\FinOps\Api',
    [switch]$FrontendOnly
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not (Test-Path (Join-Path $Source 'AzureFinOps.Api.dll'))) {
    throw "Pacote nao encontrado em $Source. Execute deploy\scripts\build-release.ps1 primeiro."
}
$unc = "\\$Server\" + ($SitePath -replace '^([A-Za-z]):', '$1$')

function Invoke-Robocopy {
    param([string[]]$Arguments)
    robocopy @Arguments | Out-Host
    $code = $LASTEXITCODE
    if ($code -ge 8) { throw "robocopy falhou (exit code $code)." }
    Write-Host "robocopy exit code $code (0 a 7 = sucesso)"
}

if ($FrontendOnly) {
    Invoke-Robocopy @((Join-Path $Source 'wwwroot'), (Join-Path $unc 'wwwroot'), '/MIR', '/NFL', '/NDL', '/NP')
    Get-Item (Join-Path $unc 'wwwroot\index.html') | Format-List FullName, LastWriteTime
    Write-Host 'Frontend atualizado. Peca aos usuarios Ctrl+F5.' -ForegroundColor Green
    return
}

# 1 e 2. Parar e guardar a versao anterior
$appPool = Invoke-Command -ComputerName $Server -ArgumentList $Site, $SitePath -ScriptBlock {
    param($site, $path)
    Import-Module WebAdministration
    $w = Get-Website -Name $site
    if (-not $w) { throw "Site '$site' nao existe. Sites: $((Get-Website).Name -join ', ')" }
    if ($w.PhysicalPath -ne $path) { throw "O site '$site' aponta para '$($w.PhysicalPath)', nao para '$path'." }
    $pool = $w.applicationPool
    Stop-Website -Name $site
    if ((Get-WebAppPoolState -Name $pool).Value -ne 'Stopped') { Stop-WebAppPool -Name $pool }
    while ((Get-WebAppPoolState -Name $pool).Value -ne 'Stopped') { Start-Sleep 1 }
    robocopy $path "$path.old" /MIR /XD logs /NFL /NDL /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "Copia de seguranca para $path.old falhou ($LASTEXITCODE)." }
    $pool
}
Write-Host "Site '$Site' e app pool '$appPool' parados; versao anterior em $SitePath.old."

# 3. Copiar, preservando a configuracao do servidor
try {
    Invoke-Robocopy @($Source, $unc, '/MIR', '/XF', 'web.config', 'appsettings*.json', '/XD', 'logs', '/NFL', '/NDL', '/NP')
}
finally {
    # 4. Iniciar mesmo se a copia falhar (volta a servir a versao que estiver na pasta)
    Invoke-Command -ComputerName $Server -ArgumentList $Site, $appPool -ScriptBlock {
        param($site, $pool)
        Import-Module WebAdministration
        Start-WebAppPool -Name $pool
        Start-Website -Name $site
        Get-Website -Name $site | Format-Table Name, State, PhysicalPath -AutoSize | Out-String | Write-Host
    }
}
Get-Content (Join-Path $unc 'version.txt') | Write-Host
Write-Host 'API + frontend atualizados. Confira /healthz e abra o site com Ctrl+F5 (deploy\UPDATE.md, 5.1).' -ForegroundColor Green
