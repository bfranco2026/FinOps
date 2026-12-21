<#
.SYNOPSIS
  Prepara o ambiente Python do coletor FinOps e registra a Scheduled Task. Executar NO SERVIDOR, PowerShell elevado.

.DESCRIPTION
  Usado na instalacao (DEPLOY.md, secao 7) e na migracao da pasta antiga (UPDATE.md, secao 0).
  1. Confere os arquivos do coletor e o .env na pasta.
  2. Cria a .venv (se nao existir) e instala requirements.txt.
  3. Registra (ou substitui) a Scheduled Task que executa run_collect.ps1.

  A task roda com a conta informada em -Credential ("Run whether user is logged on or not"). A conta precisa do
  direito "Log on as a batch job" e de leitura/escrita na pasta do coletor.
  Com o plano de seguranca (Docs\Plano_Modernizacao_Seguranca.md, Fase 4) a conta passa a ser a gMSA, sem senha.

.PARAMETER CopyTriggersFrom
  Nome de uma task existente cujos horarios (triggers) serao reaproveitados, por exemplo a task antiga.

.EXAMPLE
  .\install-collector-task.ps1 -CopyTriggersFrom 'AzurreFinOps Collect'
  .\install-collector-task.ps1 -DailyAt '06:00'
#>
[CmdletBinding()]
param(
    [string]$CollectorPath = 'C:\Services\FinOpsCollector',
    [string]$TaskName = 'AzureFinOps-Collect',
    [string]$PythonVersion = '3',
    [string]$CopyTriggersFrom,
    [string]$DailyAt = '06:00',
    [pscredential]$Credential
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Execute em um PowerShell elevado (Run as administrator).'
}

# 1. Arquivos
foreach ($f in 'collect_azure_costs.py', 'vm_cost_allocation.py', 'run_collect.ps1', 'requirements.txt') {
    if (-not (Test-Path (Join-Path $CollectorPath $f))) { throw "Arquivo nao encontrado: $CollectorPath\$f. Copie o pacote do coletor primeiro." }
}
if (-not (Test-Path (Join-Path $CollectorPath '.env'))) {
    throw "Falta $CollectorPath\.env. Copie o .env atual (ou crie a partir de env.example) antes de continuar."
}

# 2. Python
$python = Join-Path $CollectorPath '.venv\Scripts\python.exe'
if (-not (Test-Path $python)) {
    Write-Host "Criando .venv com py -$PythonVersion ..."
    & py "-$PythonVersion" -m venv (Join-Path $CollectorPath '.venv')
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao criar a .venv. Python 3.10+ instalado (com o launcher py)?' }
}
& $python --version
& $python -m pip install --disable-pip-version-check -q --upgrade pip
& $python -m pip install --disable-pip-version-check -q -r (Join-Path $CollectorPath 'requirements.txt')
if ($LASTEXITCODE -ne 0) { throw 'pip install -r requirements.txt falhou.' }
& $python -c "import pyodbc; print('ODBC drivers:', [d for d in pyodbc.drivers() if 'SQL Server' in d])"

# 3. Task
if ($CopyTriggersFrom) {
    $source = Get-ScheduledTask -TaskName $CopyTriggersFrom -ErrorAction Stop
    $triggers = $source.Triggers
    Write-Host "Reaproveitando $(@($triggers).Count) trigger(s) da task '$CopyTriggersFrom'."
}
else {
    $triggers = New-ScheduledTaskTrigger -Daily -At $DailyAt
}
$action = New-ScheduledTaskAction -Execute 'powershell.exe' `
    -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$CollectorPath\run_collect.ps1`"" `
    -WorkingDirectory $CollectorPath
$settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Hours 2) `
    -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 15) -StartWhenAvailable -MultipleInstances IgnoreNew

if (-not $Credential) { $Credential = Get-Credential -Message "Conta que executa a task '$TaskName' (DOMINIO\usuario)" }
Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $triggers -Settings $settings `
    -User $Credential.UserName -Password $Credential.GetNetworkCredential().Password -RunLevel Highest -Force | Out-Null

Get-ScheduledTask -TaskName $TaskName | Format-Table TaskName, State -AutoSize
(Get-ScheduledTask -TaskName $TaskName).Triggers | Format-Table StartBoundary, Enabled -AutoSize
Write-Host "Task '$TaskName' registrada. Teste agora: Start-ScheduledTask -TaskName '$TaskName' e leia $CollectorPath\logs." -ForegroundColor Green
