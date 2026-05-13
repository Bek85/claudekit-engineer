# ClaudeKit Engineer installer for Windows PowerShell
#
# Usage:
#   .\install.ps1               installs to $env:USERPROFILE\.claude\ (global, default)
#   .\install.ps1 -Local        installs to .\.claude\ in current directory
#   .\install.ps1 -Both         installs to both global and local
#   .\install.ps1 -Help         show usage
#
# Safe to re-run: preserves your existing settings.json keys.

[CmdletBinding()]
param(
    [switch]$Local,
    [switch]$Both,
    [switch]$Help
)

$ErrorActionPreference = "Stop"

if ($Help) {
    Get-Content $PSCommandPath | Select-Object -First 11 | ForEach-Object { $_ -replace '^# ?', '' }
    exit 0
}

$RepoDir   = $PSScriptRoot
$SourceDir = Join-Path $RepoDir "claude"

if (-not (Test-Path $SourceDir)) {
    Write-Host "Error: source folder not found at $SourceDir" -ForegroundColor Red
    exit 1
}

function Install-To {
    param(
        [string]$Target,
        [string]$Label
    )

    Write-Host ""
    Write-Host "╭─────────────────────────────────────────╮" -ForegroundColor Cyan
    Write-Host "│  ClaudeKit Engineer → $Label"           -ForegroundColor Cyan
    Write-Host "╰─────────────────────────────────────────╯" -ForegroundColor Cyan
    Write-Host "  Target: $Target"
    Write-Host ""

    if (-not (Test-Path $Target)) {
        New-Item -ItemType Directory -Path $Target -Force | Out-Null
    }

    Write-Host "Installing components..." -ForegroundColor Yellow
    $Folders = @("agents", "commands", "hooks", "skills", "scripts", "workflows", "output-styles", "rules", "schemas")
    foreach ($folder in $Folders) {
        $src = Join-Path $SourceDir $folder
        $dst = Join-Path $Target $folder
        if (Test-Path $src) {
            Write-Host "  - $folder/" -ForegroundColor Gray
            if (Test-Path $dst) { Remove-Item $dst -Recurse -Force }
            Copy-Item -Recurse $src $dst
        }
    }

    Write-Host "Copying config files..." -ForegroundColor Yellow
    $Files = @("statusline.cjs", "statusline.sh", "statusline.ps1", "metadata.json", ".env.example", ".ck.json", ".ckignore", ".mcp.json.example")
    foreach ($file in $Files) {
        $src = Join-Path $SourceDir $file
        if (Test-Path $src) {
            Copy-Item $src (Join-Path $Target $file) -Force
        }
    }

    $repoSettings = Join-Path $SourceDir "settings.json"
    $userSettings = Join-Path $Target "settings.json"
    if (Test-Path $repoSettings) {
        Write-Host "Merging settings.json..." -ForegroundColor Yellow
        $repo = Get-Content $repoSettings -Raw | ConvertFrom-Json -AsHashtable
        $user = @{}
        if (Test-Path $userSettings) {
            try {
                $user = Get-Content $userSettings -Raw | ConvertFrom-Json -AsHashtable
            } catch {
                Write-Host "  ! Could not parse existing settings.json, defaults will be used" -ForegroundColor DarkYellow
            }
        }

        $merged = @{}
        foreach ($key in $repo.Keys) { $merged[$key] = $repo[$key] }
        foreach ($key in $user.Keys) { $merged[$key] = $user[$key] }
        if ($repo.ContainsKey("hooks"))               { $merged["hooks"] = $repo["hooks"] }
        if ($repo.ContainsKey("statusLine"))          { $merged["statusLine"] = $repo["statusLine"] }
        if ($repo.ContainsKey("includeCoAuthoredBy")) { $merged["includeCoAuthoredBy"] = $repo["includeCoAuthoredBy"] }

        $merged | ConvertTo-Json -Depth 20 | Set-Content $userSettings -NoNewline

        $home = $env:USERPROFILE -replace '\\', '/'
        $contents = Get-Content $userSettings -Raw
        $contents = $contents -replace '\{\{HOME\}\}', $home
        Set-Content $userSettings $contents -NoNewline
        Write-Host "  - settings.json merged" -ForegroundColor Green
    }

    $skillCount = (Get-ChildItem (Join-Path $Target "skills") -Directory -ErrorAction SilentlyContinue).Count
    $agentCount = (Get-ChildItem (Join-Path $Target "agents") -Filter "*.md" -ErrorAction SilentlyContinue).Count
    $hookCount  = (Get-ChildItem (Join-Path $Target "hooks") -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in ".cjs", ".sh" }).Count
    $cmdCount   = (Get-ChildItem (Join-Path $Target "commands") -Filter "*.md" -Recurse -ErrorAction SilentlyContinue).Count

    Write-Host ""
    Write-Host "  Installed to $Target" -ForegroundColor Green
    Write-Host "    Skills:   $skillCount"
    Write-Host "    Agents:   $agentCount"
    Write-Host "    Hooks:    $hookCount"
    Write-Host "    Commands: $cmdCount"
}

if ($Both) {
    Install-To "$env:USERPROFILE\.claude" "Global ($env:USERPROFILE\.claude)"
    Install-To (Join-Path (Get-Location) ".claude") "Local (.\.claude)"
}
elseif ($Local) {
    Install-To (Join-Path (Get-Location) ".claude") "Local (.\.claude)"
}
else {
    Install-To "$env:USERPROFILE\.claude" "Global ($env:USERPROFILE\.claude)"
}

Write-Host ""
Write-Host "╭─────────────────────────────────────────╮" -ForegroundColor Green
Write-Host "│  Installation complete                  │" -ForegroundColor Green
Write-Host "╰─────────────────────────────────────────╯" -ForegroundColor Green
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Cyan
Write-Host "  1. Restart Claude Code"
Write-Host "  2. Run: claude"
Write-Host "  3. Try: /agents or /help"
Write-Host ""
Write-Host "Your existing credentials, history, and cache were preserved." -ForegroundColor Gray
