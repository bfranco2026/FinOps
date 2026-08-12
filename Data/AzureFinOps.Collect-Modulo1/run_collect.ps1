Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $scriptRoot

$logsDir = Join-Path $scriptRoot "logs"
New-Item -ItemType Directory -Path $logsDir -Force | Out-Null

$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$logFile = Join-Path $logsDir "collect-$timestamp.log"

$pythonExe = Join-Path $scriptRoot ".venv\Scripts\python.exe"
$collector = Join-Path $scriptRoot "collect_azure_costs.py"

if (-not (Test-Path $pythonExe)) {
    Write-Error "Python da virtualenv nao encontrado em: $pythonExe"
    Write-Error "Prepare o ambiente antes do agendamento: py -3.10 -m venv .venv ; .venv\Scripts\python.exe -m pip install -r requirements.txt"
    exit 2
}

if (-not (Test-Path $collector)) {
    Write-Error "Coletor nao encontrado em: $collector"
    exit 3
}

Write-Host "Iniciando coleta em $(Get-Date -Format s)..."
Write-Host "Log: $logFile"

$previousPSNativeSetting = $null
$hasPSNativeSetting = $false
$previousErrorActionPreference = $ErrorActionPreference

try {
    # Evita que stderr do Python (ex.: logging INFO) interrompa a execucao
    # quando ErrorActionPreference global estiver em Stop.
    $ErrorActionPreference = "Continue"

    # Em PowerShell 7+, o stderr de comandos nativos pode virar ErrorRecord
    # e interromper o script mesmo com ExitCode=0. Desativamos isso apenas
    # durante a execucao do coletor para preservar o comportamento esperado.
    $nativeSetting = Get-Variable -Name PSNativeCommandUseErrorActionPreference -ErrorAction SilentlyContinue
    if ($null -ne $nativeSetting) {
        $hasPSNativeSetting = $true
        $previousPSNativeSetting = $nativeSetting.Value
        $global:PSNativeCommandUseErrorActionPreference = $false
    }

    & $pythonExe $collector 2>&1 | Tee-Object -FilePath $logFile
    $exitCode = $LASTEXITCODE
}
finally {
    $ErrorActionPreference = $previousErrorActionPreference

    if ($hasPSNativeSetting) {
        $global:PSNativeCommandUseErrorActionPreference = $previousPSNativeSetting
    }
}

if ($exitCode -ne 0) {
    Write-Error "Coleta finalizada com falha. ExitCode=$exitCode"
    exit $exitCode
}

Write-Host "Coleta finalizada com sucesso."
exit 0
