
$ErrorActionPreference = "Stop"
Set-Location C:\FORTRESS

$file = "crates\fortress-network\src\lib.rs"
$content = Get-Content $file -Raw

if ($content -notmatch 'pub\s+fn\s+module_name\s*\(') {
    Add-Content -Path $file -Value "`r`npub fn module_name() -> &'static str {`r`n    `"fortress-network`"`r`n}`r`n"
}

cargo fmt --all
if ($LASTEXITCODE -ne 0) { throw "Formatting failed" }

cargo test -p fortress-network
if ($LASTEXITCODE -ne 0) { throw "Network tests failed" }

cargo check --workspace
if ($LASTEXITCODE -ne 0) { throw "Workspace check failed" }

Write-Host "`nNETWORK MODULE FIXED — WORKSPACE CHECK PASSED" -ForegroundColor Green
