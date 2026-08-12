[CmdletBinding()]
param(
    [string]$Configuration = "Release",
    [string]$ApiProjectPath = "Backend/AzureFinOps.Api/AzureFinOps.Api.csproj",
    [string]$PublishOutputPath = "publish-site",
    [string]$FrontendProjectPath = "Frontend",
    [string]$FrontendDistPath,
    [switch]$SkipFrontend,
    [switch]$CleanOutput
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Resolve-RepoRoot {
    $scriptDir = Split-Path -Parent $PSCommandPath
    return (Resolve-Path (Join-Path $scriptDir "..\..")).Path
}

function Remove-DirectoryContents {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (Test-Path -LiteralPath $Path) {
        Get-ChildItem -LiteralPath $Path -Force | Remove-Item -Recurse -Force
    }
}

function Find-FrontendDist {
    param([Parameter(Mandatory = $true)][string]$RepoRoot)

    $distRoot = Join-Path $RepoRoot "Frontend/dist"
    if (-not (Test-Path -LiteralPath $distRoot)) {
        return $null
    }

    $browserDirs = @(
        Get-ChildItem -LiteralPath $distRoot -Directory -Recurse |
            Where-Object { $_.Name -ieq "browser" }
    )

    if (-not $browserDirs -or $browserDirs.Count -eq 0) {
        return $null
    }

    if ($browserDirs.Count -gt 1) {
        throw "Multiple frontend browser folders found under Frontend/dist. Pass -FrontendDistPath explicitly."
    }

    return $browserDirs[0].FullName
}

$repoRoot = Resolve-RepoRoot
Set-Location $repoRoot

$resolvedApiProject = Join-Path $repoRoot $ApiProjectPath
if (-not (Test-Path -LiteralPath $resolvedApiProject)) {
    throw "API project not found: $resolvedApiProject"
}

$resolvedPublishOutput = Join-Path $repoRoot $PublishOutputPath
$resolvedWwwroot = Join-Path $resolvedPublishOutput "wwwroot"
$resolvedFrontendProject = Join-Path $repoRoot $FrontendProjectPath

if ($CleanOutput) {
    Write-Host "Cleaning publish output: $resolvedPublishOutput"
    if (-not (Test-Path -LiteralPath $resolvedPublishOutput)) {
        New-Item -ItemType Directory -Path $resolvedPublishOutput | Out-Null
    }
    Remove-DirectoryContents -Path $resolvedPublishOutput
}

Write-Host "Publishing backend API..."
$publishArgs = @(
    "publish",
    $resolvedApiProject,
    "-c", $Configuration,
    "-o", $resolvedPublishOutput
)

& dotnet @publishArgs
if ($LASTEXITCODE -ne 0) {
    throw "dotnet publish failed with exit code $LASTEXITCODE"
}

if (-not $SkipFrontend) {
    if (-not (Test-Path -LiteralPath $resolvedFrontendProject)) {
        throw "Frontend project path not found: $resolvedFrontendProject"
    }

    Write-Host "Building frontend application..."
    Push-Location $resolvedFrontendProject
    try {
        & npm run build
        if ($LASTEXITCODE -ne 0) {
            throw "npm run build failed with exit code $LASTEXITCODE"
        }
    }
    finally {
        Pop-Location
    }

    if ([string]::IsNullOrWhiteSpace($FrontendDistPath)) {
        $FrontendDistPath = Find-FrontendDist -RepoRoot $repoRoot
    }
    else {
        if (-not [System.IO.Path]::IsPathRooted($FrontendDistPath)) {
            $FrontendDistPath = Join-Path $repoRoot $FrontendDistPath
        }
    }

    if ([string]::IsNullOrWhiteSpace($FrontendDistPath) -or -not (Test-Path -LiteralPath $FrontendDistPath)) {
        throw "Frontend dist folder not found. Build frontend first or provide -FrontendDistPath, or use -SkipFrontend."
    }

    Write-Host "Copying frontend from: $FrontendDistPath"
    if (-not (Test-Path -LiteralPath $resolvedWwwroot)) {
        New-Item -ItemType Directory -Path $resolvedWwwroot | Out-Null
    }

    Remove-DirectoryContents -Path $resolvedWwwroot
    Copy-Item -Path (Join-Path $FrontendDistPath "*") -Destination $resolvedWwwroot -Recurse -Force
}

$webConfigPath = Join-Path $resolvedPublishOutput "web.config"
if (-not (Test-Path -LiteralPath $webConfigPath)) {
    throw "Publish validation failed: web.config not found in publish root."
}

$appSettingsPath = Join-Path $resolvedPublishOutput "appsettings.json"
if (-not (Test-Path -LiteralPath $appSettingsPath)) {
    throw "Publish validation failed: appsettings.json not found in publish root."
}

if (-not $SkipFrontend) {
    $indexPath = Join-Path $resolvedWwwroot "index.html"
    if (-not (Test-Path -LiteralPath $indexPath)) {
        throw "Publish validation failed: wwwroot/index.html not found."
    }
}

Write-Host "Publish completed successfully."
Write-Host "Output: $resolvedPublishOutput"
Write-Host "Backend root files validated: web.config + appsettings.json"
if (-not $SkipFrontend) {
    Write-Host "Frontend validated: wwwroot/index.html"
}
