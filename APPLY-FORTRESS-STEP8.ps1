$ErrorActionPreference = "Stop"
$root = $PSScriptRoot
$patchRoot = Join-Path $root "patch"
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$backupRoot = Join-Path $root ("backups\step8-" + $stamp)

if (-not (Test-Path (Join-Path $root "Cargo.toml"))) {
    throw "Cargo.toml not found. Extract this patch into the FORTRESS project root."
}
if (-not (Test-Path $patchRoot)) {
    throw "Patch files folder not found. Extract the complete ZIP before running."
}

$relativeFiles = @(
    "crates\fortress-solana\Cargo.toml",
    "crates\fortress-solana\src\lib.rs",
    "crates\fortress-solana\src\rpc.rs",
    "crates\fortress-tron\Cargo.toml",
    "crates\fortress-tron\src\lib.rs",
    "crates\fortress-tron\src\rpc.rs"
)

foreach ($relative in $relativeFiles) {
    $source = Join-Path $patchRoot $relative
    $target = Join-Path $root $relative
    if (-not (Test-Path $source)) { throw "Patch file missing: $relative" }

    $targetDirectory = Split-Path $target -Parent
    New-Item -ItemType Directory -Force -Path $targetDirectory | Out-Null

    if (Test-Path $target) {
        $backup = Join-Path $backupRoot $relative
        New-Item -ItemType Directory -Force -Path (Split-Path $backup -Parent) | Out-Null
        Copy-Item -LiteralPath $target -Destination $backup -Force
    }

    Copy-Item -LiteralPath $source -Destination $target -Force
    Write-Host ("Updated: " + $relative) -ForegroundColor Green
}

Push-Location $root
try {
    Write-Host "`n[1/4] cargo fmt --all" -ForegroundColor Cyan
    cargo fmt --all
    if ($LASTEXITCODE -ne 0) { throw "cargo fmt failed" }

    Write-Host "`n[2/4] Solana tests" -ForegroundColor Cyan
    cargo test -p fortress-solana
    if ($LASTEXITCODE -ne 0) { throw "Solana tests failed" }

    Write-Host "`n[3/4] TRON tests" -ForegroundColor Cyan
    cargo test -p fortress-tron
    if ($LASTEXITCODE -ne 0) { throw "TRON tests failed" }

    Write-Host "`n[4/4] Workspace check" -ForegroundColor Cyan
    cargo check --workspace
    if ($LASTEXITCODE -ne 0) { throw "Workspace check failed" }

    Write-Host "`nFORTRESS STEP 8 PASSED" -ForegroundColor Green
    Write-Host "Solana and TRON read-only account/balance RPC modules are installed."
    Write-Host "Transaction signing and sending are still disabled."
}
finally {
    Pop-Location
}
