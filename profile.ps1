# --- Konfigurasi Tema Eza Dan Bat ---
$env:BAT_CONFIG_DIR = "$HOME\.config\bat"
$env:EZA_CONFIG_DIR = "$HOME\.config\eza"

# --- Prioritaskan .NET SDK dari Scoop (Jalur Fisik Tanpa Junction) ---
$dotnetScoopCurrent = "$HOME\scoop\apps\dotnet10-sdk\current"
if (Test-Path $dotnetScoopCurrent) {
    $dotnetRealPath = (Get-Item $dotnetScoopCurrent).Target
    if (-not $dotnetRealPath) { $dotnetRealPath = $dotnetScoopCurrent }
    $env:DOTNET_ROOT = $dotnetRealPath
    $env:DOTNET_INSTALL_DIR = $dotnetRealPath
    $env:PATH = "$dotnetRealPath;$env:PATH"
}

# --- Path OpenCode ---
$env:PATH = "$HOME\.opencode\bin;$env:PATH"


# --- Prompt & Navigasi Pintar ---
Invoke-Expression (&starship init powershell)
Invoke-Expression (& { (zoxide init powershell | Out-String) })

# --- Otomatis ganti versi Node saat masuk folder proyek ---
fnm env --use-on-cd --shell powershell | Out-String | Invoke-Expression

# --- Autocomplete & History ala Bash/Zsh ---
Set-PSReadLineOption -PredictionSource History
Set-PSReadLineOption -PredictionViewStyle ListView
Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete
Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward

Set-PSReadLineOption -Colors @{
    Command            = '#89b4fa'
    Parameter          = '#f5c2e7'
    Operator           = '#94e2d5'
    Variable           = '#f38ba8'
    String             = '#a6e3a1'
    Number             = '#fab387'
    Type               = '#f9e2af'
    Comment            = '#6c7086'
    InlinePrediction   = '#585b70'
    ListPrediction     = '#cba6f7'
}


# --- Integrasi FZF (Pencarian Cepat & Preview Bat) ---
$env:FZF_DEFAULT_COMMAND = 'fd --type f --strip-cwd-prefix --hidden --follow --exclude .git'
$env:FZF_DEFAULT_OPTS = "--height 60% --layout=reverse --border --color=bg+:#313244,bg:#1e1e2e,spinner:#f5e0dc,hl:#f38ba8,fg:#cdd6f4,header:#f38ba8,info:#cba6f7,pointer:#f5e0dc,marker:#b4befe,fg+:#cdd6f4,prompt:#cba6f7,hl+:#f38ba8"

# Ctrl+R : Cari riwayat perintah (History) secara interaktif
Set-PSReadLineKeyHandler -Key Ctrl+r -ScriptBlock {
    $historyPath = (Get-PSReadLineOption).HistorySavePath
    if (Test-Path $historyPath) {
        $selected = Get-Content $historyPath -Encoding UTF8 |
            Select-Object -Unique |
            fzf --tac --no-sort --prompt="History ❯ "
        if ($selected) {
            [Microsoft.PowerShell.PSConsoleReadLine]::RevertLine()
            [Microsoft.PowerShell.PSConsoleReadLine]::Insert($selected)
        }
    }
}

# Ctrl+T : Cari file dengan preview bat & tempel ke terminal
Set-PSReadLineKeyHandler -Key Ctrl+t -ScriptBlock {
    $file = fd --type f --hidden --follow --exclude .git |
        fzf --preview "bat --color=always --style=numbers --line-range=:200 {}" --prompt="File ❯ "
    if ($file) {
        [Microsoft.PowerShell.PSConsoleReadLine]::Insert("`"$file`" ")
    }
}

# ff : Cari file lalu langsung buka di Neovim
function ff {
    $file = fd --type f --hidden --follow --exclude .git |
        fzf --preview "bat --color=always --style=numbers --line-range=:200 {}" --prompt="Nvim ❯ "
    if ($file) { nvim $file }
}

# fcd : Cari folder lalu langsung pindah direktori
function fcd {
    $dir = fd --type d --hidden --follow --exclude .git |
        fzf --preview "eza --tree --level=2 --icons --color=always {}" --prompt="Folder ❯ "
    if ($dir) { Set-Location $dir }
}


# --- Hapus Alias Bawaan PowerShell yang Bentrok ---
Remove-Item Alias:ls -Force -ErrorAction SilentlyContinue
Remove-Item Alias:cat -Force -ErrorAction SilentlyContinue

# --- Alias Perintah Linux ---
Set-Alias -Name vim -Value nvim
Set-Alias -Name cat -Value bat
Set-Alias -Name grep -Value rg
Set-Alias -Name find -Value fd
Set-Alias -Name top -Value btm

function ls { eza --icons --group-directories-first @args }
function ll { eza -la --icons --group-directories-first @args }
function la { eza -a --icons --group-directories-first @args }
function .. { Set-Location .. }
function ... { Set-Location ..\.. }
function which ($cmd) { Get-Command -Name $cmd -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Path }

# --- Helper delete (Kirim ke Recycle Bin) ---
function delete {
    param([Parameter(Mandatory, ValueFromRemainingArguments)][string[]]$Paths)
    Add-Type -AssemblyName Microsoft.VisualBasic
    foreach ($p in $Paths) {
        $item = Resolve-Path $p -ErrorAction SilentlyContinue
        if (-not $item) { Write-Warning "Tidak ditemukan: $p"; continue }
        if (Test-Path $item.Path -PathType Container) {
            [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($item.Path, 'OnlyErrorDialogs', 'SendToRecycleBin')
        } else {
            [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($item.Path, 'OnlyErrorDialogs', 'SendToRecycleBin')
        }
    }
}

# --- Helper Stack (PostgreSQL(Password : Jogja@2026) & Python) ---
$PGDATA = "$env:USERPROFILE\scoop\apps\postgresql\current\data"
function pg-start { pg_ctl -D $PGDATA start }
function pg-stop  { pg_ctl -D $PGDATA stop }
function pg-status { pg_ctl -D $PGDATA status }
function activate { .\.venv\Scripts\Activate.ps1 }

# --- Membuat Database PostgreSQL (Password : Jogja@2026) ---
function pg-createdb ($dbname) {
    if (-not $dbname) { Write-Warning "Gunakan: pg-createdb <nama_database>"; return }
    createdb -U postgres $dbname
}

# --- Helper MySQL (Tanpa Admin, mirip pg-start/pg-stop (Tanpa Password) ---
function mysql-start  { Start-Process mysqld -ArgumentList "--standalone" -WindowStyle Hidden }
function mysql-stop   { mysqladmin -u root shutdown }
function mysql-status { Get-Process mysqld -ErrorAction SilentlyContinue | Select-Object Name, Id, CPU }

# --- Membuat Database MySQL ---
function mysql-createdb ($dbname) {
    if (-not $dbname) { Write-Warning "Gunakan: mysql-createdb <nama_database>"; return }
    mysql -u root -e "CREATE DATABASE ``$dbname``;"
}


# --- Tab Completion untuk .NET CLI ---
Register-ArgumentCompleter -Native -CommandName dotnet -ScriptBlock {
    param($wordToComplete, $commandAst, $cursorPosition)
    dotnet complete --position $cursorPosition "$commandAst" | ForEach-Object {
        [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
    }
}

# --- Ganti Versi PHP dengan Cepat ---
function php-use ($ver) {
    if ($ver -eq "latest") { scoop reset php }
    else { scoop reset "php$ver" }
    php -v
}
# Import the Chocolatey Profile that contains the necessary code to enable
# tab-completions to function for `choco`.
# Be aware that if you are missing these lines from your profile, tab completion
# for `choco` will not function.
# See https://ch0.co/tab-completion for details.
$ChocolateyProfile = "$env:ChocolateyInstall\helpers\chocolateyProfile.psm1"
if (Test-Path($ChocolateyProfile)) {
  Import-Module "$ChocolateyProfile"
}
