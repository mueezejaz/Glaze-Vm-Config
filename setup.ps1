# Bootstrap script: installs dependencies and deploys configs to their correct locations.
# Run from the repo root: .\setup.ps1

$ErrorActionPreference = "Stop"
$repo = $PSScriptRoot

function Install-WingetApp([string]$id) {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Warning "winget not found, skipping $id"
        return
    }
    $installed = winget list --id $id --exact 2>$null | Select-String $id
    if (-not $installed) {
        Write-Host "Installing $id..."
        winget install --id $id --exact --accept-source-agreements --accept-package-agreements
    } else {
        Write-Host "$id already installed"
    }
}

# --- Dependencies ---
Install-WingetApp "Microsoft.PowerShell"            # pwsh (WezTerm default shell)
Install-WingetApp "BurntSushi.ripgrep.MSVC"         # rg (telescope find_files / live_grep)

# oh-my-posh: install native exe (MSIX/Store version is slower)
$ompDir = "$env:LOCALAPPDATA\Programs\oh-my-posh\bin"
if (-not (Test-Path "$ompDir\oh-my-posh.exe")) {
    Write-Host "Installing oh-my-posh (native)..."
    New-Item -ItemType Directory -Force -Path $ompDir | Out-Null
    Invoke-WebRequest "https://github.com/JanDeDobbeleer/oh-my-posh/releases/latest/download/posh-windows-amd64.exe" `
        -OutFile "$ompDir\oh-my-posh.exe"
    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    if ($userPath -notlike "*oh-my-posh*") {
        [Environment]::SetEnvironmentVariable("Path", "$userPath;$ompDir", "User")
    }
} else {
    Write-Host "oh-my-posh already installed"
}

# Node tools: typescript-language-server needs classic TypeScript v5
# (TypeScript 7+ dropped lib/tsserver.js which ts_ls depends on)
if (Get-Command node -ErrorAction SilentlyContinue) {
    $npmCmd = (Get-Command npm.cmd -ErrorAction SilentlyContinue).Source
    if (-not $npmCmd) { $npmCmd = "$((Get-Command node).Source | Split-Path)\npm.cmd" }
    & $npmCmd install -g typescript-language-server "typescript@5"
}

# --- Deploy configs ---
Write-Host "`nDeploying configs..."

New-Item -ItemType Directory -Force -Path "$env:USERPROFILE\.glzr\glazewm" | Out-Null
Copy-Item "$repo\glazewm\config.yaml" "$env:USERPROFILE\.glzr\glazewm\config.yaml" -Force
Write-Host "  glazewm -> ~\.glzr\glazewm"

New-Item -ItemType Directory -Force -Path "$env:USERPROFILE\.config\wezterm" | Out-Null
Copy-Item "$repo\wezterm\.wezterm.lua" "$env:USERPROFILE\.config\wezterm\wezterm.lua" -Force
Write-Host "  wezterm -> ~\.config\wezterm\wezterm.lua"

Copy-Item "$repo\nvim\*" "$env:LOCALAPPDATA\nvim" -Recurse -Force -Exclude "README.md"
Write-Host "  nvim    -> %LOCALAPPDATA%\nvim"

if (Test-Path "$env:LOCALAPPDATA\Programs\Microsoft VS Code") {
    New-Item -ItemType Directory -Force -Path "$env:APPDATA\Code\User" | Out-Null
    Copy-Item "$repo\vscode\settings.json" "$env:APPDATA\Code\User\settings.json" -Force
    Copy-Item "$repo\vscode\keybindings.json" "$env:APPDATA\Code\User\keybindings.json" -Force
    Write-Host "  vscode  -> %APPDATA%\Code\User"
}

$pwshProfileDir = "$env:USERPROFILE\Documents\PowerShell"
New-Item -ItemType Directory -Force -Path $pwshProfileDir | Out-Null
Copy-Item "$repo\pwsh\Microsoft.PowerShell_profile.ps1" `
    "$pwshProfileDir\Microsoft.PowerShell_profile.ps1" -Force
Copy-Item "$repo\oh-my-posh\in.json" "$pwshProfileDir\oh-my-posh\in.json" -Force
Write-Host "  pwsh + oh-my-posh -> ~\Documents\PowerShell"

Write-Host "`nDone. Restart your terminal to pick up PATH changes." -ForegroundColor Green
