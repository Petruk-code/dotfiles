# install.ps1 - Bootstrap dotfiles on a new Windows machine
# Compatible with Windows PowerShell 5.1 and PowerShell 7+

#Requires -Version 5.1
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Write-Step {
    param([string]$Message)
    Write-Host ""
    Write-Host "==> $Message" -ForegroundColor Cyan
}

function Write-Ok {
    param([string]$Message)
    Write-Host "    [OK] $Message" -ForegroundColor Green
}

function Write-Warn {
    param([string]$Message)
    Write-Host "    [WARN] $Message" -ForegroundColor Yellow
}

function Ensure-ExecutionPolicy {
    Write-Step "Memeriksa execution policy"
    try {
        $policy = Get-ExecutionPolicy -Scope CurrentUser -ErrorAction SilentlyContinue
        if ($policy -eq 'Restricted' -or $policy -eq 'Undefined' -or $policy -eq 'AllSigned') {
            Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser -Force
            Write-Ok "ExecutionPolicy CurrentUser diatur ke RemoteSigned"
        }
        else {
            Write-Ok "ExecutionPolicy CurrentUser sudah '$policy' (tidak perlu diubah)"
        }
    }
    catch {
        Write-Warn "Gagal mengatur ExecutionPolicy: $($_.Exception.Message). Lanjutkan manual jika perlu."
    }
}

function Ensure-Scoop {
    Write-Step "Memeriksa Scoop"
    $scoopCmd = Get-Command scoop -ErrorAction SilentlyContinue
    if ($scoopCmd) {
        Write-Ok "Scoop sudah terinstal: $($scoopCmd.Source)"
        return
    }

    Write-Host "    Scoop belum terinstal. Menginstal dari https://get.scoop.sh ..." -ForegroundColor Yellow
    try {
        Invoke-RestMethod -Uri 'https://get.scoop.sh' | Invoke-Expression
    }
    catch {
        throw "Gagal menginstal Scoop: $($_.Exception.Message)"
    }

    # Refresh PATH in current session so `scoop` is available immediately
    $userPath = [Environment]::GetEnvironmentVariable('PATH', 'User')
    $machinePath = [Environment]::GetEnvironmentVariable('PATH', 'Machine')
    $env:PATH = "$userPath;$machinePath"

    $scoopCmd = Get-Command scoop -ErrorAction SilentlyContinue
    if (-not $scoopCmd) {
        # Fallback to common install location
        $fallback = Join-Path $env:USERPROFILE 'scoop\shims\scoop.cmd'
        if (Test-Path $fallback) {
            $env:PATH = "$(Join-Path $env:USERPROFILE 'scoop\shims');$env:PATH"
        }
    }

    if (-not (Get-Command scoop -ErrorAction SilentlyContinue)) {
        throw "Scoop terinstal tetapi belum tersedia di PATH sesi ini. Buka terminal baru lalu jalankan ulang skrip."
    }

    Write-Ok "Scoop berhasil diinstal"
}

function Ensure-Git {
    Write-Step "Memeriksa Git"
    $gitCmd = Get-Command git -ErrorAction SilentlyContinue
    if ($gitCmd) {
        Write-Ok "Git sudah tersedia: $($gitCmd.Source)"
        return
    }

    Write-Host "    Git belum ditemukan. Menginstal via Scoop..." -ForegroundColor Yellow
    scoop install git
    if ($LASTEXITCODE -ne 0) {
        throw "Gagal menginstal git melalui Scoop."
    }

    # Refresh PATH for git shims
    $userPath = [Environment]::GetEnvironmentVariable('PATH', 'User')
    $machinePath = [Environment]::GetEnvironmentVariable('PATH', 'Machine')
    $env:PATH = "$userPath;$machinePath"

    if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
        throw "Git terinstal tetapi belum tersedia di PATH sesi ini. Buka terminal baru lalu jalankan ulang skrip."
    }

    Write-Ok "Git berhasil diinstal"
}

function Restore-ScoopPackages {
    Write-Step "Mengimpor paket Scoop dari scoopfile.json"
    $scoopfile = Join-Path $script:DotfilesRoot 'scoopfile.json'
    if (-not (Test-Path $scoopfile)) {
        throw "File scoopfile.json tidak ditemukan di $script:DotfilesRoot"
    }

    Write-Host "    Menjalankan: scoop import `"$scoopfile`"" -ForegroundColor DarkGray
    scoop import $scoopfile
    if ($LASTEXITCODE -ne 0) {
        Write-Warn "scoop import selesai dengan exit code $LASTEXITCODE. Beberapa paket mungkin gagal; periksa output di atas."
    }
    else {
        Write-Ok "Paket Scoop berhasil diimpor"
    }
}

function New-LinkOrCopy {
    param(
        [Parameter(Mandatory)][string]$Target,
        [Parameter(Mandatory)][string]$LinkPath,
        [switch]$IsDirectory
    )

    $parent = Split-Path -Parent $LinkPath
    if (-not (Test-Path $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
        Write-Ok "Membuat direktori: $parent"
    }

    # If an existing correct symlink exists, skip
    if (Test-Path $LinkPath) {
        $existing = Get-Item $LinkPath -Force -ErrorAction SilentlyContinue
        if ($null -ne $existing) {
            $isLink = ($existing.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0
            if ($isLink) {
                $existingTarget = $existing.Target
                # Target can be a string or array depending on PS version
                if ($existingTarget -is [array]) { $existingTarget = $existingTarget[0] }
                if ($existingTarget -eq $Target) {
                    Write-Ok "Symlink sudah benar: $LinkPath"
                    return
                }
            }

            # Back up existing file/dir/link
            $backup = "$LinkPath.bak.$((Get-Date).ToString('yyyyMMddHHmmss'))"
            try {
                Move-Item -Path $LinkPath -Destination $backup -Force
                Write-Warn "Backup file lama ke: $backup"
            }
            catch {
                throw "Gagal mem-backup '$LinkPath': $($_.Exception.Message). Hapus/rename file tersebut lalu jalankan ulang."
            }
        }
    }

    try {
        $itemType = if ($IsDirectory) { 'Junction' } else { 'SymbolicLink' }
        # Prefer SymbolicLink for both when possible; Junction is a safe fallback for dirs without admin on some setups
        if (-not $IsDirectory) { $itemType = 'SymbolicLink' }
        New-Item -ItemType $itemType -Path $LinkPath -Target $Target -Force | Out-Null
        Write-Ok "Link dibuat: $LinkPath -> $Target"
    }
    catch {
        Write-Warn "Gagal membuat link ($($_.Exception.Message)). Mencoba menyalin sebagai fallback..."
        if ($IsDirectory) {
            Copy-Item -Path $Target -Destination $LinkPath -Recurse -Force
        }
        else {
            Copy-Item -Path $Target -Destination $LinkPath -Force
        }
        Write-Ok "Disalin (fallback): $LinkPath"
        Write-Warn "Catatan: fallback copy tidak sinkron otomatis. Aktifkan Developer Mode atau jalankan sebagai Admin untuk symlink."
    }
}

function Install-Profile {
    Write-Step "Menghubungkan PowerShell profile"
    $source = Join-Path $script:DotfilesRoot 'profile.ps1'
    if (-not (Test-Path $source)) {
        throw "File profile.ps1 tidak ditemukan di $script:DotfilesRoot"
    }

    $profilePath = $PROFILE.CurrentUserCurrentHost
    if ([string]::IsNullOrWhiteSpace($profilePath)) {
        $profilePath = $PROFILE
    }
    if ([string]::IsNullOrWhiteSpace($profilePath)) {
        throw "Tidak dapat menentukan path `$PROFILE."
    }

    New-LinkOrCopy -Target $source -LinkPath $profilePath
}

function Install-ConfigFiles {
    Write-Step "Menghubungkan file konfigurasi (starship, bat, eza)"

    $configMap = @(
        @{
            Source = Join-Path $script:DotfilesRoot 'config\starship.toml'
            Dest   = Join-Path $HOME '.config\starship.toml'
            IsDir  = $false
        },
        @{
            Source = Join-Path $script:DotfilesRoot 'config\bat\config'
            Dest   = Join-Path $HOME '.config\bat\config'
            IsDir  = $false
        },
        @{
            Source = Join-Path $script:DotfilesRoot 'config\bat\themes'
            Dest   = Join-Path $HOME '.config\bat\themes'
            IsDir  = $true
        },
        @{
            Source = Join-Path $script:DotfilesRoot 'config\eza\theme.yml'
            Dest   = Join-Path $HOME '.config\eza\theme.yml'
            IsDir  = $false
        }
    )

    foreach ($item in $configMap) {
        if (-not (Test-Path $item.Source)) {
            Write-Warn "Sumber tidak ditemukan, lewati: $($item.Source)"
            continue
        }
        New-LinkOrCopy -Target $item.Source -LinkPath $item.Dest -IsDirectory:$item.IsDir
    }

    # Rebuild bat cache so the custom theme is picked up (best-effort)
    $bat = Get-Command bat -ErrorAction SilentlyContinue
    if ($bat) {
        Write-Host "    Membangun ulang cache bat..." -ForegroundColor DarkGray
        try {
            & bat cache --build | Out-Null
            Write-Ok "Cache bat diperbarui"
        }
        catch {
            Write-Warn "Gagal membangun cache bat: $($_.Exception.Message)"
        }
    }
    else {
        Write-Warn "bat belum tersedia di PATH sesi ini; jalankan 'bat cache --build' setelah membuka terminal baru."
    }
}

function Show-Summary {
    Write-Step "Selesai"
    Write-Host "    Setup dotfiles selesai." -ForegroundColor Green
    Write-Host "    Langkah berikutnya:" -ForegroundColor Green
    Write-Host "      1. Tutup dan buka ulang terminal (PowerShell / Windows Terminal)."
    Write-Host "      2. Jika ada paket Scoop yang gagal, jalankan: scoop import `"$script:DotfilesRoot\scoopfile.json`""
    Write-Host "      3. Jika symlink gagal (butuh Admin/Developer Mode), aktifkan Developer Mode lalu jalankan ulang install.ps1."
}

function Resolve-DotfilesRoot {
    # When run as a file, $PSScriptRoot is set. When run via `irm ... | iex`, it's empty.
    if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) {
        $localScoopfile = Join-Path $PSScriptRoot 'scoopfile.json'
        $localProfile   = Join-Path $PSScriptRoot 'profile.ps1'
        if ((Test-Path $localScoopfile) -and (Test-Path $localProfile)) {
            return $PSScriptRoot
        }
    }

    Write-Host "Skrip tidak dijalankan dari dalam folder repo dotfiles." -ForegroundColor Yellow
    Write-Host "Mencoba clone repo ke $HOME\dotfiles ..." -ForegroundColor Yellow

    Ensure-Scoop
    Ensure-Git

    $dest = Join-Path $HOME 'dotfiles'
    if (Test-Path (Join-Path $dest '.git')) {
        Write-Host "    Repo sudah ada di $dest, melakukan git pull..." -ForegroundColor DarkGray
        try {
            Push-Location $dest
            & git pull --ff-only
            Pop-Location
        }
        catch {
            try { Pop-Location } catch { }
            Write-Warn "git pull gagal: $($_.Exception.Message). Melanjutkan dengan isi yang ada."
        }
    }
    elseif (Test-Path $dest) {
        throw "Folder '$dest' sudah ada tapi bukan repo git. Pindahkan/rename folder tersebut lalu jalankan ulang."
    }
    else {
        & git clone 'https://github.com/Petruk-code/dotfiles-.git' $dest
        if ($LASTEXITCODE -ne 0) {
            throw "Gagal clone repo dotfiles."
        }
    }

    return $dest
}

# ---- Main ----
try {
    Write-Host "=== Dotfiles Installer (Windows) ===" -ForegroundColor Magenta

    # Detect in-place run (script file inside the dotfiles repo)
    $script:DotfilesRoot = $null
    $runningInPlace = $false
    if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) {
        $probeScoop   = Join-Path $PSScriptRoot 'scoopfile.json'
        $probeProfile = Join-Path $PSScriptRoot 'profile.ps1'
        if ((Test-Path $probeScoop) -and (Test-Path $probeProfile)) {
            $runningInPlace = $true
            $script:DotfilesRoot = $PSScriptRoot
        }
    }

    if (-not $runningInPlace) {
        # When piped via `irm ... | iex`, bootstrap then re-run the local copy
        try { Ensure-ExecutionPolicy } catch { Write-Warn "Lewati pengaturan ExecutionPolicy: $($_.Exception.Message)" }
        $script:DotfilesRoot = Resolve-DotfilesRoot
        $localInstaller = Join-Path $script:DotfilesRoot 'install.ps1'
        if (-not (Test-Path $localInstaller)) {
            throw "install.ps1 tidak ditemukan di $script:DotfilesRoot"
        }
        Write-Host "Menjalankan installer lokal: $localInstaller" -ForegroundColor Cyan
        & $localInstaller
        $localExit = $LASTEXITCODE
        if ($localExit -ne 0) {
            throw "Installer lokal gagal (exit code $localExit)."
        }
        return
    }

    Write-Host "Sumber: $script:DotfilesRoot"

    Ensure-ExecutionPolicy
    Ensure-Scoop
    Ensure-Git
    Restore-ScoopPackages
    Install-Profile
    Install-ConfigFiles
    Show-Summary
}
catch {
    Write-Host ""
    Write-Host "[ERROR] $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "Perbaiki masalah di atas lalu jalankan ulang .\install.ps1" -ForegroundColor Red
    exit 1
}
