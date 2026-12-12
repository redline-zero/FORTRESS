$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
if (-not (Test-Path (Join-Path $root 'Cargo.toml'))) {
    throw 'Cargo.toml.'
}
$patchRoot = Join-Path $PSScriptRoot 'patch'
if (-not (Test-Path $patchRoot)) { throw 'Папка patch не найдена. Извлеки весь ZIP целиком.' }
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupRoot = Join-Path $root "backups\one-step-$stamp"
New-Item -ItemType Directory -Force -Path $backupRoot | Out-Null

function Backup-And-Copy([string]$relativePath) {
    $source = Join-Path $patchRoot $relativePath
    $destination = Join-Path $root $relativePath
    if (-not (Test-Path $source)) { throw "Файл патча не найден: $relativePath" }
    $destinationDir = Split-Path $destination -Parent
    New-Item -ItemType Directory -Force -Path $destinationDir | Out-Null
    if (Test-Path $destination) {
        $backup = Join-Path $backupRoot $relativePath
        New-Item -ItemType Directory -Force -Path (Split-Path $backup -Parent) | Out-Null
        Copy-Item $destination $backup -Force
    }
    Copy-Item $source $destination -Force
}

function Add-CargoDependency([string]$relativePath, [string]$dependencyLine) {
    $path = Join-Path $root $relativePath
    $content = [System.IO.File]::ReadAllText($path)
    $packageName = ($dependencyLine -split '\s*=')[0]
    if ($content -notmatch ('(?m)^' + [regex]::Escape($packageName) + '\s*=')) {
        if ($content -notmatch '(?m)^\[dependencies\]\s*$') { $content += "`r`n[dependencies]`r`n" }
        $content = $content.TrimEnd() + "`r`n$dependencyLine`r`n"
        [System.IO.File]::WriteAllText($path, $content, [System.Text.UTF8Encoding]::new($false))
    }
}

function Add-RustModule([string]$relativePath, [string]$moduleLine) {
    $path = Join-Path $root $relativePath
    $content = [System.IO.File]::ReadAllText($path)
    if ($content -notmatch ('(?m)^' + [regex]::Escape($moduleLine) + '\s*$')) {
        $content = $content.TrimEnd() + "`r`n`r`n$moduleLine`r`n"
        [System.IO.File]::WriteAllText($path, $content, [System.Text.UTF8Encoding]::new($false))
    }
}

Write-Host 'FORTRESS ONE-STEP: applying Solana/TRON + wallet core + vault + test transaction sandbox' -ForegroundColor Cyan
@(
 'crates/fortress-solana/Cargo.toml',
 'crates/fortress-solana/src/lib.rs',
 'crates/fortress-solana/src/rpc.rs',
 'crates/fortress-tron/Cargo.toml',
 'crates/fortress-tron/src/lib.rs',
 'crates/fortress-tron/src/rpc.rs',
 'crates/fortress-keys/src/mnemonic.rs',
 'crates/fortress-storage/src/password_vault.rs',
 'crates/fortress-core/src/wallet.rs',
 'crates/fortress-transactions/src/sandbox.rs'
) | ForEach-Object { Backup-And-Copy $_ }

Add-CargoDependency 'crates/fortress-keys/Cargo.toml' 'bip39 = { version = "2.1", features = ["rand"] }'
Add-CargoDependency 'crates/fortress-storage/Cargo.toml' 'argon2 = "0.5"'
Add-CargoDependency 'crates/fortress-storage/Cargo.toml' 'zeroize = "1"'
Add-CargoDependency 'crates/fortress-transactions/Cargo.toml' 'fortress-core = { path = "../fortress-core" }'
Add-RustModule 'crates/fortress-keys/src/lib.rs' 'pub mod mnemonic;'
Add-RustModule 'crates/fortress-storage/src/lib.rs' 'pub mod password_vault;'
Add-RustModule 'crates/fortress-core/src/lib.rs' 'pub mod wallet;'
Add-RustModule 'crates/fortress-transactions/src/lib.rs' 'pub mod sandbox;'

Write-Host 'Running rustfmt...' -ForegroundColor Cyan
cargo fmt --all
if ($LASTEXITCODE -ne 0) { throw 'cargo fmt failed' }
Write-Host 'Running workspace tests...' -ForegroundColor Cyan
cargo test --workspace
if ($LASTEXITCODE -ne 0) { throw 'cargo test --workspace failed' }
Write-Host 'Running workspace check...' -ForegroundColor Cyan
cargo check --workspace
if ($LASTEXITCODE -ne 0) { throw 'cargo check --workspace failed' }
Write-Host ''
Write-Host 'FORTRESS ONE-STEP PASSED' -ForegroundColor Green
Write-Host 'Installed: BIP-39 phrase helpers, Argon2id+AES-GCM password vault primitive, unified portfolio models, testnet-only local transaction simulator, Solana RPC, TRON RPC.'
Write-Host 'Not implemented: chain-specific address derivation for all five networks, real transaction signing/broadcast, audited production key management, full UI.'
Write-Host "Backups: $backupRoot"
