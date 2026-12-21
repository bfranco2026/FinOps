<#
.SYNOPSIS
  Prepara o ambiente Python do coletor FinOps e registra a Scheduled Task com a gMSA. Executar NO SERVIDOR,
  PowerShell elevado.

.DESCRIPTION
  Usado na instalacao (DEPLOY.md, secao 8.4). Pode ser executado de novo a qualquer momento: ele atualiza tudo.
  1. Confere os arquivos do coletor e o .env (sem segredos: a identidade do app vem do Key Vault).
  2. Confere a gMSA (Test-ADServiceAccount) e a managed identity do Azure Arc (IDENTITY_ENDPOINT).
  3. Cria a .venv (se nao existir) e instala requirements.txt. Confere que o Python base pode ser lido pela gMSA.
  4. Coloca a conta no grupo local "Hybrid agent extension applications" (permite pedir token ao agente Arc).
  5. Aplica as permissoes da pasta: so Administrators, SYSTEM e a conta da task (RX; M em logs).
  6. Registra (ou substitui) a task que executa run_collect.ps1, sem senha (gMSA) e sem privilegios elevados.

  A conta precisa do direito "Log on as a batch job" (DEPLOY.md, 1.2).

.PARAMETER ServiceAccount
  Conta da task. Padrao: a gMSA SWMINTL\_svc_finops$ (sem senha). Para uma conta comum (excecao, DEPLOY.md 1.3)
  informe DOMINIO\usuario: a senha e pedida.

.PARAMETER CopyTriggersFrom
  Nome de uma task existente cujos horarios (triggers) serao reaproveitados, por exemplo a task antiga
  'AzurreFinOps Collect'. Sem ele, a task roda todo dia em -DailyAt.

.EXAMPLE
  .\install-collector-task.ps1 -CopyTriggersFrom 'AzurreFinOps Collect'
  .\install-collector-task.ps1 -DailyAt '06:00'
#>
[CmdletBinding()]
param(
    [string]$CollectorPath = 'C:\Services\FinOpsCollector',
    [string]$TaskName = 'AzureFinOps-Collect',
    [string]$ServiceAccount = 'SWMINTL\_svc_finops$',
    [string]$PythonVersion = '3',
    [string]$CopyTriggersFrom,
    [string]$DailyAt = '06:00'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Execute em um PowerShell elevado (Run as administrator).'
}
$isGmsa = $ServiceAccount.EndsWith('$')

# 1. Arquivos e .env
foreach ($f in 'collect_azure_costs.py', 'vm_cost_allocation.py', 'azure_auth.py', 'run_collect.ps1', 'requirements.txt') {
    if (-not (Test-Path (Join-Path $CollectorPath $f))) { throw "Arquivo nao encontrado: $CollectorPath\$f. Copie o pacote do coletor primeiro (DEPLOY.md 8.1)." }
}
$envFile = Join-Path $CollectorPath '.env'
if (-not (Test-Path $envFile)) { throw "Falta $envFile. Crie a partir de env.example (DEPLOY.md 8.2)." }
$envText = Get-Content $envFile -Raw
$bad = @()
foreach ($name in 'AZURE_TENANT_ID', 'AZURE_CLIENT_ID', 'AZURE_CLIENT_SECRET') {
    if ($envText -match "(?m)^[ \t]*$name[ \t]*=[ \t]*[^\s#]") { $bad += $name }
}
if ($envText -match '(?im)^[ \t]*SQL_CONNECTION_STRING[ \t]*=[^\r\n]*;[ \t]*(pwd|password)[ \t]*=') { $bad += 'senha em SQL_CONNECTION_STRING' }
if ($envText -notmatch '(?m)^[ \t]*FINOPS_KEYVAULT_URI[ \t]*=[ \t]*https://') { $bad += 'FINOPS_KEYVAULT_URI ausente' }
if ($bad) { throw "O .env nao esta no modelo seguro: $($bad -join ', '). Corrija conforme env.example (o coletor abortaria em producao)." }

# 2. gMSA e Azure Arc
if ($isGmsa) {
    if (-not (Get-Command Test-ADServiceAccount -ErrorAction SilentlyContinue)) {
        throw 'Modulo ActiveDirectory ausente: Install-WindowsFeature RSAT-AD-PowerShell (DEPLOY.md 1.2).'
    }
    $gmsaName = ($ServiceAccount -split '\\')[-1].TrimEnd('$')
    if (-not (Test-ADServiceAccount -Identity $gmsaName)) {
        throw "Test-ADServiceAccount $gmsaName retornou False. Rode Install-ADServiceAccount $gmsaName (o servidor precisa ter sido reiniciado depois de entrar no grupo FinOps-Servers)."
    }
}
$identityEndpoint = [Environment]::GetEnvironmentVariable('IDENTITY_ENDPOINT', 'Machine')
if (-not $identityEndpoint) {
    Write-Warning 'IDENTITY_ENDPOINT vazio: o servidor nao tem a managed identity do Azure Arc. O coletor nao conseguira ler o Key Vault.'
}

# 3. Python
$python = Join-Path $CollectorPath '.venv\Scripts\python.exe'
if (-not (Test-Path $python)) {
    Write-Host "Criando .venv com py -$PythonVersion ..."
    & py "-$PythonVersion" -m venv (Join-Path $CollectorPath '.venv')
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao criar a .venv. Python 3.10+ instalado para todos os usuarios (com o launcher py)?' }
}
$homeLine = Select-String -Path (Join-Path $CollectorPath '.venv\pyvenv.cfg') -Pattern '^\s*home\s*=\s*(.+)$' | Select-Object -First 1
if ($homeLine) {
    $pyHome = $homeLine.Matches[0].Groups[1].Value.Trim()
    if ($pyHome -match '^[A-Za-z]:\\Users\\') {
        throw "A .venv usa um Python instalado por usuario ($pyHome): a conta da task nao consegue executa-lo. Instale o Python para todos os usuarios (C:\Program Files), apague $CollectorPath\.venv e rode este script de novo."
    }
}
& $python --version
& $python -m pip install --disable-pip-version-check -q --upgrade pip
& $python -m pip install --disable-pip-version-check -q -r (Join-Path $CollectorPath 'requirements.txt')
if ($LASTEXITCODE -ne 0) { throw 'pip install -r requirements.txt falhou.' }
& $python -c "import pyodbc; print('ODBC drivers:', [d for d in pyodbc.drivers() if 'SQL Server' in d])"

# 4. Grupo do Azure Arc
$arcGroup = 'Hybrid agent extension applications'
if (Get-LocalGroup -Name $arcGroup -ErrorAction SilentlyContinue) {
    $isMember = Get-LocalGroupMember -Group $arcGroup -ErrorAction SilentlyContinue | Where-Object { $_.Name -ieq $ServiceAccount }
    if (-not $isMember) { Add-LocalGroupMember -Group $arcGroup -Member $ServiceAccount; Write-Host "$ServiceAccount adicionada ao grupo '$arcGroup'." }
}
else {
    Write-Warning "Grupo local '$arcGroup' nao encontrado: instale o agente do Azure Arc antes de rodar a coleta."
}

# 5. Permissoes da pasta (o .env fica legivel so para administradores e para a conta da task)
$logs = Join-Path $CollectorPath 'logs'
New-Item -ItemType Directory -Force $logs | Out-Null
icacls $CollectorPath /inheritance:r /grant:r 'BUILTIN\Administrators:(OI)(CI)F' 'NT AUTHORITY\SYSTEM:(OI)(CI)F' "${ServiceAccount}:(OI)(CI)RX" | Out-Null
if ($LASTEXITCODE -ne 0) { throw "icacls falhou em $CollectorPath." }
icacls $logs /grant "${ServiceAccount}:(OI)(CI)M" | Out-Null
if ($LASTEXITCODE -ne 0) { throw "icacls falhou para $ServiceAccount." }

# 6. Task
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

if ($isGmsa) {
    # gMSA: LogonType Password sem senha (o AD fornece). Sem "Run with highest privileges".
    $taskPrincipal = New-ScheduledTaskPrincipal -UserId $ServiceAccount -LogonType Password -RunLevel Limited
    Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $triggers -Settings $settings `
        -Principal $taskPrincipal -Force | Out-Null
}
else {
    $cred = Get-Credential -UserName $ServiceAccount -Message "Senha de $ServiceAccount (conta da task '$TaskName')"
    Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $triggers -Settings $settings `
        -User $cred.UserName -Password $cred.GetNetworkCredential().Password -RunLevel Limited -Force | Out-Null
}

$task = Get-ScheduledTask -TaskName $TaskName
$task | Format-Table TaskName, State, @{ n = 'RunAs'; e = { $_.Principal.UserId } } -AutoSize
$task.Triggers | Format-Table StartBoundary, Enabled -AutoSize
Write-Host "Task '$TaskName' registrada. Teste: Start-ScheduledTask -TaskName '$TaskName' e leia $logs." -ForegroundColor Green
Write-Host "Se a task falhar com 0x80070569 (logon failure), de a $ServiceAccount o direito 'Log on as a batch job' (DEPLOY.md 1.2)."
