$ErrorActionPreference = 'Stop'

$root = (Get-Location).Path

if (-not (Test-Path (Join-Path $root 'Cargo.toml'))) {
    throw 'Запусти скрипт из C:\FORTRESS'
}

$manifest = Join-Path $root 'apps\desktop-test\Cargo.toml'

if (-not (Test-Path $manifest)) {
    throw 'Не найден desktop-test Cargo.toml'
}

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backup = Join-Path $root "backups\safe-build-$stamp"

New-Item -ItemType Directory -Force -Path $backup | Out-Null

$main = Join-Path $root 'apps\desktop-test\src\main.rs'

if (Test-Path $main) {
    $backupMain = Join-Path $backup 'main.rs'
    Copy-Item $main $backupMain -Force
}

Write-Host 'FORTRESS SAFE TESTNET BUILD' -ForegroundColor Cyan
Write-Host 'Исходники не переписываются.' -ForegroundColor Yellow

Write-Host '[1/4] Formatting...' -ForegroundColor Cyan
cargo fmt --all

if ($LASTEXITCODE -ne 0) {
    throw 'Formatting failed'
}

Write-Host '[2/4] Workspace tests...' -ForegroundColor Cyan
cargo test --workspace

if ($LASTEXITCODE -ne 0) {
    throw 'Tests failed'
}

Write-Host '[3/4] Workspace check...' -ForegroundColor Cyan
cargo check --workspace

if ($LASTEXITCODE -ne 0) {
    throw 'Workspace check failed'
}

Write-Host '[4/4] Release build...' -ForegroundColor Cyan
cargo build --release --manifest-path $manifest

if ($LASTEXITCODE -ne 0) {
    throw 'Release build failed'
}

$exe = Join-Path $root 'target\release\fortress-desktop-test.exe'

if (-not (Test-Path $exe)) {
    throw 'EXE was not created'
}

$dist = Join-Path $root 'dist'
New-Item -ItemType Directory -Force -Path $dist | Out-Null

$out = Join-Path $dist 'FORTRESS-Testnet-Diagnostic.exe'

Copy-Item $exe $out -Force

Write-Host ''
Write-Host 'FORTRESS BUILD PASSED' -ForegroundColor Green
Write-Host "EXE: $out"
Write-Host "BACKUP: $backup"