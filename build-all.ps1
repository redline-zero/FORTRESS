
$ErrorActionPreference = "Stop"
$root = "C:\FORTRESS"
Set-Location $root

Write-Host "Building FORTRESS modules..." -ForegroundColor Cyan

$modules = @(
    "fortress-core",
    "fortress-storage",
    "fortress-transactions",
    "fortress-network",
    "fortress-bitcoin",
    "fortress-ethereum",
    "fortress-ton",
    "fortress-solana",
    "fortress-tron",
    "fortress-ffi"
)

foreach ($module in $modules) {
    $dir = "$root\crates\$module\src"
    New-Item -ItemType Directory -Force $dir | Out-Null

    $manifest = @"
[package]
name = "$module"
version.workspace = true
edition.workspace = true
license.workspace = true

[dependencies]
"@

    Set-Content "$root\crates\$module\Cargo.toml" $manifest -Encoding UTF8

    $source = @"
// FORTRESS module: $module

pub fn module_name() -> &'static str {
    "$module"
}

pub fn version() -> &'static str {
    "0.1.0"
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn module_has_name() {
        assert_eq!(module_name(), "$module");
    }

    #[test]
    fn module_has_version() {
        assert_eq!(version(), "0.1.0");
    }
}
"@

    Set-Content "$dir\lib.rs" $source -Encoding UTF8
}

# Desktop test application
New-Item -ItemType Directory -Force "$root\apps\desktop-test\src" | Out-Null

$desktopManifest = @'
[package]
name = "fortress-desktop-test"
version.workspace = true
edition.workspace = true
license.workspace = true

[dependencies]
fortress-core = { path = "../../crates/fortress-core" }
fortress-crypto = { path = "../../crates/fortress-crypto" }
fortress-keys = { path = "../../crates/fortress-keys" }
fortress-storage = { path = "../../crates/fortress-storage" }
fortress-transactions = { path = "../../crates/fortress-transactions" }
fortress-network = { path = "../../crates/fortress-network" }
fortress-bitcoin = { path = "../../crates/fortress-bitcoin" }
fortress-ethereum = { path = "../../crates/fortress-ethereum" }
fortress-ton = { path = "../../crates/fortress-ton" }
fortress-solana = { path = "../../crates/fortress-solana" }
fortress-tron = { path = "../../crates/fortress-tron" }
'@

Set-Content "$root\apps\desktop-test\Cargo.toml" $desktopManifest -Encoding UTF8

$main = @'
fn main() {
    println!("==================================");
    println!("          FORTRESS WALLET");
    println!("==================================");
    println!("Version: 0.1.0");
    println!("Platform: Windows");
    println!("Mode: DEVELOPMENT ONLY");
    println!();

    println!("Core:         {}", fortress_core::module_name());
    println!("Crypto:       {}", fortress_crypto::module_name());
    println!("Keys:         {}", fortress_keys::version());
    println!("Storage:      {}", fortress_storage::module_name());
    println!("Transactions: {}", fortress_transactions::module_name());
    println!("Network:      {}", fortress_network::module_name());
    println!("Bitcoin:      {}", fortress_bitcoin::module_name());
    println!("Ethereum:     {}", fortress_ethereum::module_name());
    println!("TON:          {}", fortress_ton::module_name());
    println!("Solana:       {}", fortress_solana::module_name());
    println!("TRON:         {}", fortress_tron::module_name());

    println!();
    println!("FORTRESS foundation loaded.");
    println!("Blockchain operations are not enabled yet.");
}
'@

Set-Content "$root\apps\desktop-test\src\main.rs" $main -Encoding UTF8

Write-Host ""
Write-Host "All foundation modules created!" -ForegroundColor Green
Write-Host "Next: cargo test --workspace"
