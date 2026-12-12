$ErrorActionPreference = "Stop"

$root = Get-Location
if (!(Test-Path ".\Cargo.toml")) {
    throw "Cargo.toml not found"
}

Write-Host "FORTRESS TESTNET BUILD" -ForegroundColor Cyan

cargo fmt --all
if ($LASTEXITCODE -ne 0) { throw "FORMAT FAILED" }

cargo test --workspace
if ($LASTEXITCODE -ne 0) { throw "TESTS FAILED" }

cargo check --workspace
if ($LASTEXITCODE -ne 0) { throw "CHECK FAILED" }

cargo build --release -p fortress-desktop-test
if ($LASTEXITCODE -ne 0) { throw "RELEASE BUILD FAILED" }

$source = ".\target\release\fortress-desktop-test.exe"
if (!(Test-Path $source)) { throw "EXE NOT FOUND" }

New-Item -ItemType Directory -Force ".\dist" | Out-Null
Copy-Item $source ".\dist\FORTRESS-Testnet-Diagnostic.exe" -Force

Write-Host "FORTRESS BUILD PASSED" -ForegroundColor Green
Write-Host "OUTPUT: .\dist\FORTRESS-Testnet-Diagnostic.exe"
