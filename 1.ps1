
$ErrorActionPreference = "Stop"

Set-Location C:\FORTRESS

if (!(Test-Path ".\Cargo.toml")) {
    throw "FORTRESS workspace not found"
}

if (!(Test-Path ".\ios\project.yml")) {
    throw "iOS project configuration not found"
}

Write-Host "FORTRESS iOS TESTNET BUILD" -ForegroundColor Cyan

# Backup
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$backup = ".\backups\ios-build-$stamp"
New-Item -ItemType Directory -Force $backup | Out-Null

Copy-Item ".\ios" "$backup\ios" -Recurse -Force
Copy-Item ".\.github" "$backup\github" -Recurse -Force -ErrorAction SilentlyContinue

# Rust checks
cargo fmt --all
if ($LASTEXITCODE -ne 0) { throw "FORMAT FAILED" }

cargo test --workspace
if ($LASTEXITCODE -ne 0) { throw "TESTS FAILED" }

cargo check --workspace
if ($LASTEXITCODE -ne 0) { throw "WORKSPACE CHECK FAILED" }

# Verify GitHub workflow
$workflow = ".\.github\workflows\ios.yml"

if (!(Test-Path $workflow)) {
    throw "iOS GitHub Actions workflow missing"
}

Write-Host "Rust tests passed" -ForegroundColor Green
Write-Host "iOS workflow found" -ForegroundColor Green

# Git
git add .
git commit -m "Prepare FORTRESS iOS testnet build"

if ($LASTEXITCODE -ne 0) {
    Write-Host "Commit may have no changes; continuing"
}

git push origin main

if ($LASTEXITCODE -ne 0) {
    throw "Git push failed"
}

Write-Host ""
Write-Host "FORTRESS IOS SOURCE PUSHED" -ForegroundColor Green
Write-Host "Backup: $backup"
Write-Host "Open GitHub Actions to inspect the iOS build."
