<#
.SYNOPSIS
  Gera o pacote de release do FinOps na maquina de build: API + frontend e coletor Python.

.DESCRIPTION
  Executar na raiz do repositorio ou de qualquer lugar (o script acha a raiz sozinho).
  Saida (padrao C:\Deploy\FinOps):
    Api\        API .NET publicada, com o Angular em wwwroot. SEM web.config e SEM appsettings*.json:
                a configuracao e a copia do servidor e nunca e sobrescrita (ver deploy\UPDATE.md).
    Collector\  Arquivos do coletor (sem .env, .venv, logs e testes).
    Cada pasta recebe um version.txt com o commit e a data do build.

  Requer: .NET 8 SDK, Node.js 22 LTS. Os testes Python rodam se houver um python com pytest no PATH.

.EXAMPLE
  .\deploy\scripts\build-release.ps1
  .\deploy\scripts\build-release.ps1 -SkipTests
#>
[CmdletBinding()]
param(
    [string]$OutputRoot = 'C:\Deploy\FinOps',
    [switch]$SkipTests
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Invoke-Native {
    param([string]$Description, [scriptblock]$Command)
    Write-Host "==> $Description" -ForegroundColor Cyan
    & $Command
    if ($LASTEXITCODE -ne 0) { throw "$Description falhou (exit code $LASTEXITCODE)." }
}

$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$apiOut = Join-Path $OutputRoot 'Api'
$collectorOut = Join-Path $OutputRoot 'Collector'
$collectorSrc = Join-Path $repo 'Data\AzureFinOps.Collect-Modulo1'
$frontendSrc = Join-Path $repo 'Frontend'

$commit = (git -C $repo rev-parse --short HEAD).Trim()
$dirty = [bool](git -C $repo status --porcelain)
$version = "commit=$commit$(if ($dirty) { ' (com alteracoes nao commitadas)' })`r`nbuild=$(Get-Date -Format 'yyyy-MM-dd HH:mm')`r`nmachine=$env:COMPUTERNAME"
if ($dirty) { Write-Warning 'Ha alteracoes nao commitadas: o pacote nao corresponde a um commit.' }

# 1. Testes
if (-not $SkipTests) {
    Invoke-Native 'Testes da API (.NET)' { dotnet test (Join-Path $repo 'Backend\AzureFinOps.Backend.sln') -c Release --nologo -v q }
    $pytestOk = $false
    try { python -m pytest --version *> $null; $pytestOk = ($LASTEXITCODE -eq 0) } catch { $pytestOk = $false }
    if ($pytestOk) {
        Push-Location $collectorSrc
        try { Invoke-Native 'Testes do coletor (pytest)' { python -m pytest tests -q -p no:cacheprovider } }
        finally { Pop-Location }
    }
    else {
        Write-Warning 'pytest nao encontrado no PATH: testes do coletor ignorados (pip install -r requirements-dev.txt).'
    }
}

# 2. Frontend (o package-lock.json nao e versionado, por isso npm install e nao npm ci)
Push-Location $frontendSrc
try {
    Invoke-Native 'npm install' { npm install --no-audit --no-fund }
    Invoke-Native 'Build do frontend' { npx ng build }
}
finally { Pop-Location }
$dist = Join-Path $frontendSrc 'dist\azurefinops-frontend\browser'
if (-not (Test-Path (Join-Path $dist 'index.html'))) { throw "Build do frontend nao encontrado em $dist." }

# 3. API
if (Test-Path $apiOut) { Remove-Item $apiOut -Recurse -Force }
Invoke-Native 'Publish da API' {
    dotnet publish (Join-Path $repo 'Backend\AzureFinOps.Api\AzureFinOps.Api.csproj') -c Release -o $apiOut --nologo -v q
}
# Configuracao nunca vai no pacote: fica so no servidor.
Get-ChildItem $apiOut -File | Where-Object { $_.Name -eq 'web.config' -or $_.Name -like 'appsettings*.json' } | Remove-Item -Force
$wwwroot = Join-Path $apiOut 'wwwroot'
if (Test-Path $wwwroot) { Remove-Item $wwwroot -Recurse -Force }
New-Item -ItemType Directory $wwwroot | Out-Null
Copy-Item (Join-Path $dist '*') $wwwroot -Recurse -Force
Set-Content (Join-Path $apiOut 'version.txt') $version -Encoding UTF8

# 4. Coletor
if (Test-Path $collectorOut) { Remove-Item $collectorOut -Recurse -Force }
New-Item -ItemType Directory $collectorOut | Out-Null
$collectorFiles = 'collect_azure_costs.py', 'vm_cost_allocation.py', 'azure_auth.py', 'run_collect.ps1', 'requirements.txt', 'env.example'
foreach ($f in $collectorFiles) {
    $p = Join-Path $collectorSrc $f
    if (-not (Test-Path $p)) { throw "Arquivo do coletor nao encontrado: $p" }
    Copy-Item $p $collectorOut
}
Set-Content (Join-Path $collectorOut 'version.txt') $version -Encoding UTF8

# 5. Conferencia
$checks = [ordered]@{
    'Api\AzureFinOps.Api.dll'           = Join-Path $apiOut 'AzureFinOps.Api.dll'
    'Api\wwwroot\index.html'            = Join-Path $wwwroot 'index.html'
    'Collector\collect_azure_costs.py'  = Join-Path $collectorOut 'collect_azure_costs.py'
    'Collector\vm_cost_allocation.py'   = Join-Path $collectorOut 'vm_cost_allocation.py'
    'Collector\azure_auth.py'           = Join-Path $collectorOut 'azure_auth.py'
}
foreach ($k in $checks.Keys) {
    if (-not (Test-Path $checks[$k])) { throw "Pacote incompleto: falta $k" }
}
if (Get-ChildItem $apiOut -File | Where-Object { $_.Name -eq 'web.config' -or $_.Name -like 'appsettings*.json' }) {
    throw 'O pacote da API contem web.config/appsettings: nao publicar.'
}

Write-Host ''
Write-Host "Pacote pronto em $OutputRoot ($commit)." -ForegroundColor Green
Write-Host "  Api\        -> deploy\scripts\deploy-api.ps1"
Write-Host "  Collector\  -> deploy\scripts\deploy-collector.ps1"
