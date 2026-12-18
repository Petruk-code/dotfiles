# Dotfiles (Windows)

Repositori ini menyimpan konfigurasi PowerShell + Scoop agar setup bisa dipindahkan ke laptop Windows baru dengan cepat.

## Isi

- `scoopfile.json` — daftar bucket & aplikasi Scoop (hasil `scoop export`)
- `profile.ps1` — profil PowerShell (`$PROFILE`)
- `config/` — file konfigurasi pendukung:
  - `config/starship.toml` → `~/.config/starship.toml`
  - `config/bat/config` → `~/.config/bat/config`
  - `config/bat/themes/` → `~/.config/bat/themes/`
  - `config/eza/theme.yml` → `~/.config/eza/theme.yml`
- `install.ps1` — skrip bootstrap otomatis

## Prasyarat

- Windows 10/11
- PowerShell 5.1 atau PowerShell 7+ (`pwsh`)
- Koneksi internet
- Disarankan: aktifkan **Developer Mode** (Settings → System → For developers) agar pembuatan Symbolic Link tidak butuh Admin.
  Jika Developer Mode tidak aktif, jalankan terminal sebagai Administrator atau skrip akan menyalin file sebagai fallback (tanpa sinkron otomatis).

## Cara pakai (laptop baru)

### Opsi A — Clone lalu jalankan lokal (disarankan)

```powershell
# 1. Install git dulu jika belum ada (lewati jika sudah punya git)
#    Bisa install Scoop manual: irm get.scoop.sh | iex
#    lalu: scoop install git

# 2. Clone repo
git clone https://github.com/Petruk-code/dotfiles-.git "$HOME\dotfiles"
cd "$HOME\dotfiles"

# 3. Jalankan installer
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser -Force
.\install.ps1
```

### Opsi B — Jalankan langsung dari GitHub (one-liner)

> Catatan: opsi ini mengunduh dan menjalankan `install.ps1` langsung. Bacalah isinya dulu jika ingin memastikan.

```powershell
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser -Force
irm https://raw.githubusercontent.com/Petruk-code/dotfiles-/main/install.ps1 | iex
```

> Jika branch default Anda bukan `main`, ganti `main` dengan nama branch yang sesuai (mis. `master`).

## Apa yang dilakukan `install.ps1`

1. Mengatur `ExecutionPolicy` CurrentUser ke `RemoteSigned` (jika masih Restricted).
2. Menginstal Scoop bila belum ada.
3. Memastikan `git` terinstal via Scoop.
4. Menjalankan `scoop import scoopfile.json` untuk memulihkan bucket & aplikasi.
5. Membuat Symbolic Link:
   - `profile.ps1` → `$PROFILE` (CurrentUserCurrentHost)
   - `config/starship.toml` → `~/.config/starship.toml`
   - `config/bat/config` → `~/.config/bat/config`
   - `config/bat/themes/` → `~/.config/bat/themes/`
   - `config/eza/theme.yml` → `~/.config/eza/theme.yml`
6. Membangun ulang cache `bat` (agar tema Catppuccin Mocha terdeteksi).

Skrip aman dijalankan ulang (idempotent): symlink yang sudah benar akan dilewati, dan file lama yang bentrok akan di-backup dengan suffix `.bak.<timestamp>`.

## Memperbarui snapshot

Di mesin sumber, setelah mengubah setup:

```powershell
# Perbarui daftar Scoop
scoop export > "$HOME\dotfiles\scoopfile.json"

# Salin profile terbaru
Copy-Item $PROFILE "$HOME\dotfiles\profile.ps1" -Force

# (Opsional) salin config yang berubah
Copy-Item "$HOME\.config\starship.toml" "$HOME\dotfiles\config\starship.toml" -Force
Copy-Item "$HOME\.config\bat\config"    "$HOME\dotfiles\config\bat\config" -Force
Copy-Item "$HOME\.config\eza\theme.yml" "$HOME\dotfiles\config\eza\theme.yml" -Force

# Commit & push
cd "$HOME\dotfiles"
git add -A
git commit -m "Update dotfiles"
git push
```

## Catatan

- `profile.ps1` berisi konfigurasi spesifik mesin (mis. path OpenCode, integrasi Chocolatey). Sesuaikan jika diperlukan di mesin baru.
- `scoop import` mungkin gagal untuk beberapa paket jika bucket/manifest berubah; jalankan ulang atau instal manual paket yang gagal.
- Setelah instalasi, buka terminal baru agar semua perubahan PATH dan profil termuat.
